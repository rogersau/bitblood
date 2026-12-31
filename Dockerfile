# syntax=docker/dockerfile:1.7

# ---------------------------------------------------------------------------
# Stage 1: Builder (Ubuntu 24.04 + pinned Blood v0.0.27)
# ---------------------------------------------------------------------------
FROM ubuntu:24.04 AS builder

ARG DEBIAN_FRONTEND=noninteractive
ARG BLOOD_VERSION=0.0.27

RUN apt-get update && apt-get install -y --no-install-recommends \
        busybox-static \
        ca-certificates \
        clang \
        curl \
        git \
        lld \
    && rm -rf /var/lib/apt/lists/*

# Install pinned Blood toolchain (install.sh verifies SHA-256 against SHA256SUMS.txt).
RUN curl -fsSL https://blood-lang.org/install.sh | sh -s -- --version "${BLOOD_VERSION}" \
    && /root/.blood/bin/blood --version

ENV PATH="/root/.blood/bin:${PATH}"

WORKDIR /src

COPY workspace.blood package.lock ./
COPY packages/ ./packages/

RUN mkdir -p /out \
    && blood pkg fetch \
    && blood build --frozen --release -o /out/bitblood bitblood.main

# Assemble minimal rootfs for FROM scratch (~14 MiB total: bitblood + glibc/libm/ld + CA certs + busybox-static).
RUN set -eu; \
    mkdir -p /rootfs/usr/local/bin /rootfs/bin /rootfs/etc/ssl/certs \
             /rootfs/app /rootfs/config /rootfs/data/completed \
             /rootfs/data/incomplete /rootfs/data/watch /rootfs/tmp; \
    cp /out/bitblood /rootfs/usr/local/bin/bitblood; \
    chmod 0755 /rootfs/usr/local/bin/bitblood; \
    # Copy only the exact shared libraries required by bitblood (libc, libm, dynamic linker). \
    ldd /out/bitblood | awk '{for(i=1;i<=NF;i++) if($i ~ /^\//) print $i}' | sort -u | while read -r lib; do \
        mkdir -p "/rootfs$(dirname "$lib")"; \
        cp -L "$lib" "/rootfs$lib"; \
    done; \
    # CA roots + minimal NSS & non-root user entries. \
    cp /etc/ssl/certs/ca-certificates.crt /rootfs/etc/ssl/certs/ca-certificates.crt; \
    printf 'root:x:0:0:root:/root:/bin/sh\nbitblood:x:1000:1000:bitblood:/home/bitblood:/bin/sh\n' > /rootfs/etc/passwd; \
    printf 'root:x:0:\nbitblood:x:1000:\n' > /rootfs/etc/group; \
    printf 'hosts: files dns\n' > /rootfs/etc/nsswitch.conf; \
    # Static busybox supplies df (free-space), ip (VPN bind-interface), wget (healthcheck), and sh (hooks). \
    cp /bin/busybox /rootfs/bin/busybox; \
    chmod 0755 /rootfs/bin/busybox; \
    for cmd in df ip sh wget; do ln -s /bin/busybox "/rootfs/bin/$cmd"; done; \
    chmod 1777 /rootfs/tmp; \
    chown -R 1000:1000 /rootfs/app /rootfs/config /rootfs/data

# ---------------------------------------------------------------------------
# Stage 2: Scratch Non-Root Runtime (~14 MiB total image)
# ---------------------------------------------------------------------------
FROM scratch AS runtime

COPY --from=builder /rootfs /

ENV PATH="/usr/local/bin:/bin"
ENV SSL_CERT_FILE="/etc/ssl/certs/ca-certificates.crt"

WORKDIR /app
USER 1000:1000

EXPOSE 9091/tcp
EXPOSE 33022/tcp
EXPOSE 33022/udp

HEALTHCHECK --interval=30s --timeout=5s --start-period=5s --retries=3 \
    CMD ["/bin/wget", "-qO-", "http://127.0.0.1:9091/health"]

ENTRYPOINT ["/usr/local/bin/bitblood"]
CMD ["--config-dir", "/config"]
