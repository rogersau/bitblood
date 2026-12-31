<div align="center">

# 🩸 BitBlood

**Single-binary BitTorrent daemon written in pure [Blood](https://blood-lang.org).**

*Speaks **Transmission RPC (v17 & v18 JSON-RPC 2.0)** and **qBittorrent Web API v2** out of the box · Embedded **Web UI v2.5** · **BitTorrent v2 / Hybrid (BEP 52)** · **HTTP Range streaming** · **1.79 MiB idle RAM** · **9.3 MiB binary (`libc` + `libm` only)**.*

[![Blood](https://img.shields.io/badge/Blood-v0.0.27-dc2626?style=flat-square)](https://blood-lang.org)
[![License: MIT](https://img.shields.io/badge/License-MIT-2563eb?style=flat-square)](LICENSE)
[![Tests](https://img.shields.io/badge/Tests-152%2F152%20Passing-16a34a?style=flat-square)](#development)
[![Idle RAM](https://img.shields.io/badge/Idle%20RAM-1.79%20MiB-7c3aed?style=flat-square)](#benchmarks)
[![Docker Images](https://img.shields.io/badge/Docker-11.4%20%7C%2015.4%20%7C%2022.1%20MB%20(scratch)-0f766e?style=flat-square)](#quick-start)

[Benchmarks](#benchmarks) · [Quick Start](#quick-start) · [Compatibility](#compatibility) · [Features](#features) · [Configuration](#configuration)

</div>

---

## Benchmarks

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/benchmarks-dark.png">
  <source media="(prefers-color-scheme: light)" srcset="docs/benchmarks-light.png">
  <img alt="BitBlood vs qBittorrent 4.6.3 vs Transmission 4.0.5 Docker benchmarks" src="docs/benchmarks-dark.png" width="100%">
</picture>

*Also measured on the same host: **311.6 MiB/s (2.61 Gbps)** `/stream/:id/:file` HTTP Range playback (`1.52 ms` p50/chunk), **380.8 MiB/s** 128 MiB hybrid v1+v2 `.torrent` creation, **6,213 req/s** `/transmission/events` (`304`), and **5,405 req/s** Prometheus `/metrics` (`0` errors across all runs). On 450-torrent loopback benchmarks: **1.56 GiB/s** end-to-end (**1.92 GiB/s** wire), **41.5 ms** boot, and **0.00%** idle CPU.*

---

## Quick Start

### 3 Variants (Docker `FROM scratch` & Native Binaries)

| Variant | Docker Target / GHCR Tag | Image Size | Idle RAM | What's Inside |
|---|---|---:|---:|---|
| **BitBlood** *(BT-only, default)* | `bitblood` / `ghcr.io/rogersau/bitblood:latest` | **15.4 MB** | **1.79 MiB** | Non-root (`1000:1000`) BitTorrent daemon + Web UI v2.5 (`:9091`), zero `NET_ADMIN` |
| **BloodVPN** *(VPN + Proxy)* | `bloodvpn` / `ghcr.io/rogersau/bitblood:vpn` | **11.4 MB** | **1.04 MiB** | WireGuard + `nftables` kill-switch + SOCKS5 (`:1080`) + HTTP `CONNECT` (`:8888`) + Control UI (`:8000`) |
| **All-in-One** *(BT + VPN + Proxy)* | `all` / `ghcr.io/rogersau/bitblood:all` | **22.1 MB** | **2.87 MiB** | BloodVPN supervising BitBlood (kill-switch & `wg0` up first, secret scrubbing, auto port-sync, clean `SIGTERM`) |

### Docker Compose

**Option 1 — BitTorrent only (`docker build .`):**

```yaml
services:
  bitblood:
    build: . # or image: ghcr.io/rogersau/bitblood:latest
    container_name: bitblood
    restart: unless-stopped
    ports:
      - "9091:9091/tcp"   # Web UI v2.5, Transmission RPC, qBit API v2, /stream, /metrics
      - "33022:33022/tcp" # BitTorrent peers
      - "33022:33022/udp" # Mainline DHT & UDP trackers
    environment:
      BITBLOOD_RPC_HOST_WHITELIST: "localhost,127.0.0.1,bitblood.local"
      # BITBLOOD_RPC_AUTH_REQUIRED: "true"
      # BITBLOOD_RPC_USERNAME: "admin"
      # BITBLOOD_RPC_PASSWORD: "change-me"
    volumes:
      - ./config:/config
      - ./data:/data      # Single mount -> atomic incomplete -> completed rename(2)
```

> - **All-in-One** (1 single `22.1 MB` container with PIA/AirVPN/Proton WireGuard + kill-switch + proxies + BitBlood): `docker compose -f docker-compose.all.yml up -d --build`
> - **2-Container Sidecar** (isolated `bloodvpn` + non-root `bitblood`): `docker compose -f docker-compose.vpn.yml up -d --build`
> - **Side-by-side with Transmission** (`:9092` / `:33023`): `docker compose -f docker-compose.shadow.yml up -d --build`

### Native Linux Binaries (No Docker)

Both `bitblood` (`9.3 MiB`) and `bloodvpn` (`3.5 MiB`) are standalone Linux `x86_64` executables linking only `libc` + `libm`. Prebuilt binaries (`bitblood-linux-x86_64`, `bloodvpn-linux-x86_64`, tarballs + `SHA256SUMS.txt`) are published on [GitHub Releases](https://github.com/rogersau/bitblood/releases), or build from source:

```bash
export PATH="$HOME/.blood/bin:$PATH"
blood build --frozen --release -o out/bitblood bitblood.main
blood build --frozen --release --opt s -o out/bloodvpn bloodvpn.main

# 1. BitBlood daemon (Web UI on http://127.0.0.1:9091/)
./out/bitblood --config-dir ./cfg --download-dir ./data/completed \
  --incomplete-dir ./data/incomplete --watch-dir ./data/watch

# 2. BloodVPN standalone (requires kernel wireguard, nftables & iproute2)
sudo VPN_PROVIDER=pia PIA_USER=... PIA_PASS=... PIA_REGION=aus VPN_PORT_FORWARDING=pia ./out/bloodvpn

# 3. Bare-metal All-in-One (BloodVPN brings up kill-switch + wg0, then supervises BitBlood)
sudo VPN_PROVIDER=pia PIA_USER=... PIA_PASS=... PIA_REGION=aus VPN_PORT_FORWARDING=pia \
  ./out/bloodvpn --exec ./out/bitblood -- --config-dir ./cfg

# Create a v1, v2, or Hybrid (v1+v2) .torrent
./out/bitblood create ./ubuntu.iso -o ./ubuntu.torrent --format hybrid \
  --tracker udp://tracker.example.org:6969/announce
```

---

## Compatibility

| Ecosystem | Endpoint | Protocol |
|---|---|---|
| **Sonarr / Radarr / Prowlarr** | `/transmission/rpc` or `/api/v2/*` | Transmission v17/v18 & qBittorrent Web API v2 |
| **VueTorrent / qui / `cross-seed`** | `/api/v2/*` | qBittorrent Web API v2 (`2.9.3`, `SID` cookie, `sync/maindata`) |
| **Flood / Shift / Combustion / TrguiNG** | `TRANSMISSION_WEB_HOME=/path/to/ui` | Pluggable static UI + `/transmission/rpc` |
| **VLC / mpv / Browser Video** | `/stream/<id>/<fileIdx>` | RFC 7233 `206 Partial Content` + sequential piece boost |
| **Prometheus / Grafana** | `/metrics` | OpenMetrics / Prometheus text `0.0.4` |

---

## Features

- **Protocol (`bitblood_proto`, `caps: []` zero-I/O isolation):** BitTorrent v1, v2 & Hybrid (**BEP 52** SHA-256 Merkle trees), Magnets (`urn:btih` + `urn:btmh` + `x.pe` + `ws=` + BEP 53 `so=`), Fast Extension (**BEP 6**), IPv4/IPv6 PEX (**BEP 11**), live **BEP 8 MSE/PE** RC4-1024 encryption, **BEP 29 uTP/LEDBAT** codec, dual-stack **BEP 5/32 DHT** with persistence, **BEP 14 LPD**, **NAT-PMP / UPnP-IGD**, HTTP/UDP trackers, and **BEP 19 WebSeeds**.
- **Engine & Storage:** In-RAM piece assembly with parallel verify & coalesced `write_at` pool, bounded `FdCache`, `O_NOFOLLOW` + canonical path confinement, single-file `bsqlite` (WAL) fast-resume, selective file download & priorities, sequential + first/last piece mode, download queues, seed ratio/idle auto-stop, and turtle alt-speed schedules.
- **Privacy & Auth:** Fail-closed **VPN interface kill-switch** (`bind-interface: "wg0"`), **RFC 1928/1929 SOCKS5** proxy, **IP blocklists** (P2P/CIDR + HTTP subscriptions), **multi-user RBAC** (`Admin`/`User`/`ReadOnly`), `X-Api-Key`/`Bearer`/`Basic`/trusted-proxy SSO, DNS-rebinding `Host` checks, and CSRF tokens.
- **BloodVPN (`packages/bloodvpn` + `packages/bloodvpn_proto` `caps: []`):** Pure-Blood WireGuard VPN sidecar (`--target bloodvpn` **`11.4 MB`** / `--target all` **`22.1 MB` `FROM scratch`**, **`1.04 MiB` idle RAM / `0.03%` CPU / 6 PIDs**) with fail-closed atomic `nftables` kill-switch, native **PIA WireGuard + 60-day Port Forwarding** (`VPN_PROVIDER=pia`, zero `.conf` needed), static (AirVPN) & RFC 6886 **NAT-PMP** (Proton VPN) port forwarding with automatic BitBlood/Transmission/qBittorrent RPC sync, `--exec` all-in-one child supervision with secret scrubbing & clean `SIGTERM` forwarding, epoll-driven **SOCKS5 (`:1080`, `2.70 GiB/s` / `0.64 ms` p50)** & **HTTP/HTTPS `CONNECT` (`:8888`, `3.33 GiB/s` / `0.57 ms` p50)** proxies with constant-time auth & VPN source-IP binding, and Gluetun-compatible Control API + Status UI (`:8000`).
- **Web UI v2.5 & Automation:** Zero-CDN single-file UI with dark/light/system themes, 4-tab Inspector + inline HTML5 media player, `.torrent` creator modal, **Torznab/Newznab** multi-indexer search, **RSS 2.0/Atom** auto-downloader, `script-torrent-done` (`TR_TORRENT_*`) & JSON completion webhooks, and `ETag`/`304` live `/transmission/events`.

---

## Configuration

BitBlood reads and atomically persists Transmission-compatible `settings.json` in `--config-dir` with `BITBLOOD_*` env overrides.

<details>
<summary><strong>All settings &amp; environment overrides</strong></summary>

| `settings.json` Key | Env Override | Default | Purpose |
|---|---|---|---|
| `rpc-authentication-required` | `BITBLOOD_RPC_AUTH_REQUIRED` | `false` | Require auth on RPC & Web UI |
| `rpc-username` / `rpc-password` | `BITBLOOD_RPC_USERNAME` / `_PASSWORD` | `""` | Plaintext or Transmission `{sha1}` hash |
| `rpc-host-whitelist` | `BITBLOOD_RPC_HOST_WHITELIST` | `""` | Allowed `Host` headers (DNS-rebinding guard) |
| `web-home` | `BITBLOOD_WEB_HOME` / `TRANSMISSION_WEB_HOME` | `""` | External Web UI static asset directory |
| `encryption` | `BITBLOOD_ENCRYPTION` | `"preferred"` | BEP 8 MSE/PE: `tolerated` · `preferred` · `required` |
| `bind-interface` | `BITBLOOD_BIND_INTERFACE` | `""` | Fail-closed VPN kill-switch interface (`wg0`, `tun0`) |
| `socks5-enabled` / `socks5-host` / `socks5-port` | `BITBLOOD_SOCKS5_*` | `false` / `1080` | Outbound peer RFC 1928/1929 SOCKS5 proxy |
| `blocklist-enabled` / `blocklist-url` | `BITBLOOD_BLOCKLIST_*` | `false` / `""` | P2P/CIDR IP blocklist & HTTP subscription |
| `lpd-enabled` / `port-forwarding-enabled` | `BITBLOOD_LPD_ENABLED` / `_PORT_FORWARDING_ENABLED` | `false` | BEP 14 LPD & NAT-PMP / UPnP-IGD port mapping |
| `streaming-enabled` / `qbit-api-enabled` | `BITBLOOD_STREAMING_ENABLED` / `_QBIT_API_ENABLED` | `true` | Toggle `/stream/:id/:file` and `/api/v2/*` |
| `alt-speed-enabled` / `alt-speed-time-*` | `BITBLOOD_ALT_SPEED_*` | `false` | Turtle speed limits & day/time scheduler |
| `script-torrent-done-*` / `webhook-url` | `BITBLOOD_SCRIPT_TORRENT_DONE_*` / `_WEBHOOK_URL` | `false` / `""` | Post-completion script & JSON webhook |
| `multi-user-enabled` / `trusted-proxy-auth-enabled` | `BITBLOOD_MULTI_USER_ENABLED` / `_TRUSTED_PROXY_*` | `false` | Multi-user RBAC (`users.json`) & SSO header |
| `allow-private-http` | `BITBLOOD_ALLOW_PRIVATE_HTTP` | `false` | Opt-in LAN/Docker HTTP trackers, WebSeeds & webhooks |

</details>

<details>
<summary><strong>Architecture &amp; repository layout</strong></summary>

```mermaid
flowchart LR
    Proto["bitblood_proto (caps: [] Zero I/O)<br/>bencode · metainfo · merkle · magnet · picker · wire · mse · utp · dht · lpd"]
    Daemon["bitblood Daemon<br/>engine · peer/mse_stream · storage/FdCache · bsqlite · rss · search · hooks · auth"]
    HTTP["io_uring HTTP<br/>Web UI v2.5 · Transmission v17/v18 · qBit API v2 · /stream · /metrics · /events"]
    Proto --> Daemon --> HTTP
```

- `packages/bitblood_proto/src/` — pure zero-capability BitTorrent codecs, crypto, Merkle trees, picker & choker
- `packages/bitblood/src/` — native BitTorrent daemon, storage, SQLite state, networking, APIs & embedded Web UI v2.5
- `packages/bloodvpn_proto/src/` — pure zero-capability WireGuard `.conf`/X25519, SOCKS5, HTTP proxy, NAT-PMP & `nftables` rule compiler
- `packages/bloodvpn/src/` — pure-Blood WireGuard sidecar, fail-closed kill-switch, SOCKS5/HTTP proxies & Gluetun-compatible Control API

</details>

---

## Development

```bash
export PATH="$HOME/.blood/bin:$PATH"
blood check && blood test && blood lint   # 152 unit, property & loopback E2E tests
```

- **TLS note:** Blood `v0.0.27`'s C-FFI sandbox currently blocks linking `tls.openssl`; BitBlood stays FFI-free using `tls.Unaudited` + `std.sys.TlsRoots.Live` X.509 verification.

## License

[MIT](LICENSE) — Copyright (c) 2026 BitBlood Contributors.
