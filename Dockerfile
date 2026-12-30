# syntax=docker/dockerfile:1.7

# ---------------------------------------------------------------------------
# Stage 1: Builder (Ubuntu 24.04 + pinned Blood v0.0.27)
# ---------------------------------------------------------------------------
FROM ubuntu:24.04 AS builder

ARG DEBIAN_FRONTEND=noninteractive
ARG BLOOD_VERSION=0.0.27

RUN apt-get update && apt-get install -y --no-install-recommends \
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

# ---------------------------------------------------------------------------
# Stage 2: Minimal Non-Root Runtime
# ---------------------------------------------------------------------------
FROM ubuntu:24.04 AS runtime

ARG DEBIAN_FRONTEND=noninteractive

RUN apt-get update && apt-get install -y --no-install-recommends \
        ca-certificates \
        curl \
    && rm -rf /var/lib/apt/lists/* \
    && useradd --system --uid 1000 --gid 1000 --create-home --home-dir /home/bitblood --shell /usr/sbin/nologin bitblood \
       || true

WORKDIR /app

COPY --from=builder /out/bitblood /usr/local/bin/bitblood
RUN chmod 0755 /usr/local/bin/bitblood \
    && mkdir -p /config /data/completed /data/incomplete /data/watch \
    && chown -R 1000:1000 /config /data

USER 1000:1000

EXPOSE 9091/tcp
EXPOSE 33022/tcp
EXPOSE 33022/udp

HEALTHCHECK --interval=30s --timeout=5s --start-period=5s --retries=3 \
    CMD ["curl", "-sf", "http://127.0.0.1:9091/health"]

ENTRYPOINT ["/usr/local/bin/bitblood"]
CMD ["--config-dir", "/config"]
