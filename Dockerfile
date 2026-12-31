# syntax=docker/dockerfile:1.7

# Unified multi-target Dockerfile for BitBlood & BloodVPN (all FROM scratch):
#   docker build .                       -> bitblood  (BT-only, non-root 1000:1000, ~15 MB) [default]
#   docker build --target bitblood .     -> bitblood  (BT-only, non-root 1000:1000, ~15 MB)
#   docker build --target bloodvpn .     -> bloodvpn  (WireGuard + kill-switch + SOCKS5/HTTP proxy, ~11 MB)
#   docker build --target all .          -> all       (All-in-One: BloodVPN supervising BitBlood, ~20 MB)

# ---------------------------------------------------------------------------
# Stage 1: Shared Builder Toolchain (Ubuntu 24.04 + pinned Blood v0.0.27)
# ---------------------------------------------------------------------------
FROM ubuntu:24.04 AS toolchain

ARG DEBIAN_FRONTEND=noninteractive
ARG BLOOD_VERSION=0.0.27

RUN apt-get update && apt-get install -y --no-install-recommends \
        busybox-static \
        ca-certificates \
        clang \
        curl \
        git \
        iproute2 \
        lld \
        nftables \
        wireguard-tools \
    && rm -rf /var/lib/apt/lists/*

# Install pinned Blood toolchain (install.sh verifies SHA-256 against SHA256SUMS.txt).
RUN curl -fsSL https://blood-lang.org/install.sh | sh -s -- --version "${BLOOD_VERSION}" \
    && /root/.blood/bin/blood --version

ENV PATH="/root/.blood/bin:${PATH}"

WORKDIR /src

COPY workspace.blood package.lock ./
COPY packages/ ./packages/

RUN mkdir -p /out && blood pkg fetch

# ---------------------------------------------------------------------------
# Stage 2a: Build BitBlood (BT-only) + minimal non-root rootfs
# ---------------------------------------------------------------------------
FROM toolchain AS build-bitblood

RUN blood build --frozen --release -o /out/bitblood bitblood.main

RUN set -eu; \
    mkdir -p /rootfs/usr/local/bin /rootfs/bin /rootfs/etc/ssl/certs \
             /rootfs/app /rootfs/config /rootfs/data/completed \
             /rootfs/data/incomplete /rootfs/data/watch /rootfs/tmp; \
    cp /out/bitblood /rootfs/usr/local/bin/bitblood; \
    chmod 0755 /rootfs/usr/local/bin/bitblood; \
    ldd /out/bitblood | awk '{for(i=1;i<=NF;i++) if($i ~ /^\//) print $i}' | sort -u | while read -r lib; do \
        mkdir -p "/rootfs$(dirname "$lib")"; \
        cp -L "$lib" "/rootfs$lib"; \
    done; \
    cp /etc/ssl/certs/ca-certificates.crt /rootfs/etc/ssl/certs/ca-certificates.crt; \
    printf 'root:x:0:0:root:/root:/bin/sh\nbitblood:x:1000:1000:bitblood:/home/bitblood:/bin/sh\n' > /rootfs/etc/passwd; \
    printf 'root:x:0:\nbitblood:x:1000:\n' > /rootfs/etc/group; \
    printf 'hosts: files dns\n' > /rootfs/etc/nsswitch.conf; \
    cp /bin/busybox /rootfs/bin/busybox; \
    chmod 0755 /rootfs/bin/busybox; \
    for cmd in df ip sh wget; do ln -s /bin/busybox "/rootfs/bin/$cmd"; done; \
    chmod 1777 /rootfs/tmp; \
    chown -R 1000:1000 /rootfs/app /rootfs/config /rootfs/data

# ---------------------------------------------------------------------------
# Stage 2b: Build BloodVPN (VPN + SOCKS5/HTTP Proxy sidecar) + minimal rootfs
# ---------------------------------------------------------------------------
FROM toolchain AS build-bloodvpn

RUN blood build --frozen --release --opt s -o /out/bloodvpn bloodvpn.main

# Fetch official PIA public CA root cert so native PIA WireGuard (:1337) & PF (:19999) verify TLS cleanly.
RUN curl -fsSL https://raw.githubusercontent.com/pia-foss/manual-connections/master/ca.rsa.4096.crt \
    -o /tmp/pia-ca.crt

RUN set -eu; \
    mkdir -p /rootfs/usr/local/bin /rootfs/usr/sbin /rootfs/bin /rootfs/etc/ssl/certs \
             /rootfs/config /rootfs/tmp/bloodvpn; \
    cp /out/bloodvpn /rootfs/usr/local/bin/bloodvpn; \
    chmod 0755 /rootfs/usr/local/bin/bloodvpn; \
    for tool in /usr/bin/wg /usr/bin/curl /usr/sbin/ip /usr/sbin/nft; do \
        cp -L "$tool" "/rootfs/usr/sbin/$(basename "$tool")"; \
        chmod 0755 "/rootfs/usr/sbin/$(basename "$tool")"; \
    done; \
    { \
        ldd /out/bloodvpn; \
        ldd /usr/bin/wg; \
        ldd /usr/bin/curl; \
        ldd /usr/sbin/ip; \
        ldd /usr/sbin/nft; \
    } | awk '{for(i=1;i<=NF;i++) if($i ~ /^\//) print $i}' | sort -u | while read -r lib; do \
        mkdir -p "/rootfs$(dirname "$lib")"; \
        cp -L "$lib" "/rootfs$lib"; \
    done; \
    cp /tmp/pia-ca.crt /rootfs/etc/ssl/certs/pia-ca.crt; \
    cat /etc/ssl/certs/ca-certificates.crt /tmp/pia-ca.crt > /rootfs/etc/ssl/certs/ca-certificates.crt; \
    printf 'root:x:0:0:root:/root:/bin/sh\n' > /rootfs/etc/passwd; \
    printf 'root:x:0:\n' > /rootfs/etc/group; \
    printf 'hosts: files dns\n' > /rootfs/etc/nsswitch.conf; \
    cp /bin/busybox /rootfs/bin/busybox; \
    chmod 0755 /rootfs/bin/busybox; \
    for cmd in sh wget; do ln -s /bin/busybox "/rootfs/bin/$cmd"; done; \
    chmod 1777 /rootfs/tmp /rootfs/tmp/bloodvpn

# ---------------------------------------------------------------------------
# Stage 2c: Assemble All-in-One rootfs (BloodVPN supervising BitBlood)
# ---------------------------------------------------------------------------
FROM toolchain AS build-all

COPY --from=build-bitblood /out/bitblood /out/bitblood
COPY --from=build-bloodvpn /out/bloodvpn /out/bloodvpn
COPY --from=build-bloodvpn /tmp/pia-ca.crt /tmp/pia-ca.crt

RUN set -eu; \
    mkdir -p /rootfs/usr/local/bin /rootfs/usr/sbin /rootfs/bin /rootfs/etc/ssl/certs \
             /rootfs/app /rootfs/config /rootfs/vpn /rootfs/data/completed \
             /rootfs/data/incomplete /rootfs/data/watch /rootfs/tmp/bloodvpn; \
    cp /out/bitblood /rootfs/usr/local/bin/bitblood; \
    cp /out/bloodvpn /rootfs/usr/local/bin/bloodvpn; \
    chmod 0755 /rootfs/usr/local/bin/bitblood /rootfs/usr/local/bin/bloodvpn; \
    for tool in /usr/bin/wg /usr/bin/curl /usr/sbin/ip /usr/sbin/nft; do \
        cp -L "$tool" "/rootfs/usr/sbin/$(basename "$tool")"; \
        chmod 0755 "/rootfs/usr/sbin/$(basename "$tool")"; \
    done; \
    { \
        ldd /out/bitblood; \
        ldd /out/bloodvpn; \
        ldd /usr/bin/wg; \
        ldd /usr/bin/curl; \
        ldd /usr/sbin/ip; \
        ldd /usr/sbin/nft; \
    } | awk '{for(i=1;i<=NF;i++) if($i ~ /^\//) print $i}' | sort -u | while read -r lib; do \
        mkdir -p "/rootfs$(dirname "$lib")"; \
        cp -L "$lib" "/rootfs$lib"; \
    done; \
    cp /tmp/pia-ca.crt /rootfs/etc/ssl/certs/pia-ca.crt; \
    cat /etc/ssl/certs/ca-certificates.crt /tmp/pia-ca.crt > /rootfs/etc/ssl/certs/ca-certificates.crt; \
    printf 'root:x:0:0:root:/root:/bin/sh\nbitblood:x:1000:1000:bitblood:/home/bitblood:/bin/sh\n' > /rootfs/etc/passwd; \
    printf 'root:x:0:\nbitblood:x:1000:\n' > /rootfs/etc/group; \
    printf 'hosts: files dns\n' > /rootfs/etc/nsswitch.conf; \
    cp /bin/busybox /rootfs/bin/busybox; \
    chmod 0755 /rootfs/bin/busybox; \
    for cmd in df sh wget; do ln -s /bin/busybox "/rootfs/bin/$cmd"; done; \
    chmod 1777 /rootfs/tmp /rootfs/tmp/bloodvpn

# ---------------------------------------------------------------------------
# Target 1: bloodvpn (VPN + Kill-Switch + SOCKS5/HTTP Proxy sidecar, ~11 MB)
# ---------------------------------------------------------------------------
FROM scratch AS bloodvpn

COPY --from=build-bloodvpn /rootfs /

ENV PATH="/usr/local/bin:/usr/sbin:/bin"
ENV SSL_CERT_FILE="/etc/ssl/certs/ca-certificates.crt"

WORKDIR /config

EXPOSE 1080/tcp
EXPOSE 8888/tcp
EXPOSE 8000/tcp

HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
    CMD ["/bin/wget", "-qO-", "http://127.0.0.1:8000/health"]

ENTRYPOINT ["/usr/local/bin/bloodvpn"]

# ---------------------------------------------------------------------------
# Target 2: all (All-in-One: BloodVPN + Kill-Switch supervising BitBlood, ~20 MB)
# ---------------------------------------------------------------------------
FROM scratch AS all

COPY --from=build-all /rootfs /

ENV PATH="/usr/local/bin:/usr/sbin:/bin"
ENV SSL_CERT_FILE="/etc/ssl/certs/ca-certificates.crt"

WORKDIR /app

EXPOSE 9091/tcp
EXPOSE 1080/tcp
EXPOSE 8888/tcp
EXPOSE 8000/tcp

HEALTHCHECK --interval=30s --timeout=5s --start-period=15s --retries=3 \
    CMD ["/bin/sh", "-c", "wget -qO- http://127.0.0.1:8000/health >/dev/null && wget -qO- http://127.0.0.1:9091/health >/dev/null"]

ENTRYPOINT ["/usr/local/bin/bloodvpn", "--exec", "/usr/local/bin/bitblood", "--"]
CMD ["--config-dir", "/config"]

# ---------------------------------------------------------------------------
# Target 3 (default): bitblood (BT-only, non-root 1000:1000, ~15 MB)
# ---------------------------------------------------------------------------
FROM scratch AS bitblood

COPY --from=build-bitblood /rootfs /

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
