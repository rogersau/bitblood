<div align="center">

# 🩸 BitBlood

**A high-performance, single-binary BitTorrent daemon written in pure [Blood](https://blood-lang.org).**

*Drop-in **Transmission RPC (v17 & v18 JSON-RPC 2.0)** and **qBittorrent Web API v2** compatibility, embedded **Web UI v2.5**, **BitTorrent v2 / Hybrid (BEP 52)**, **HTTP Range media streaming**, **VPN kill-switch**, and **1.68 MiB idle RAM** — in one 8.8 MiB native executable with zero external runtime dependencies.*

[![Blood](https://img.shields.io/badge/Blood-v0.0.27-dc2626?style=flat-square)](https://blood-lang.org)
[![License: MIT](https://img.shields.io/badge/License-MIT-2563eb?style=flat-square)](LICENSE)
[![Tests](https://img.shields.io/badge/Tests-132%2F132%20Passing-16a34a?style=flat-square)](#development--testing)
[![Idle RAM](https://img.shields.io/badge/Idle%20RAM-1.68%20MiB-7c3aed?style=flat-square)](#benchmarks)
[![Binary Size](https://img.shields.io/badge/Binary-8.8%20MiB%20(libc%20only)-0f766e?style=flat-square)](#quick-start)

[Features](#-features) · [Benchmarks](#-benchmarks) · [Quick Start](#-quick-start) · [Ecosystem & APIs](#-ecosystem--api-compatibility) · [CLI](#-cli--torrent-creator) · [Configuration](#-configuration) · [Architecture](#-architecture)

</div>

---

## Why BitBlood?

Most BitTorrent daemons force a tradeoff: C/C++ engines with decades of memory-safety surface area, or heavy runtime stacks that idle at 50–150 MiB of RAM. **BitBlood** is built from scratch in [Blood](https://blood-lang.org) with a **zero-capability (`caps: []`) protocol core**, **linear resource management**, and **native Linux `io_uring` HTTP serving**:

- **🪶 Featherweight native binary:** `8.8 MiB` release executable linking only `libc` and `libm`, idling at **1.68 MiB RAM** inside Docker.
- **🔌 Dual-ecosystem drop-in:** Speaks **Transmission RPC v17**, **Transmission 4.1 JSON-RPC 2.0 (v18)**, AND **qBittorrent Web API v2** (`/api/v2/*`) simultaneously — works out of the box with **Sonarr**, **Radarr**, **Prowlarr**, **VueTorrent**, **qui**, **Flood**, and **`cross-seed`**.
- **🎬 Built-in Web UI v2.5 + Media Streaming:** Zero-CDN single-binary UI with dark/light/system themes, 4-tab torrent inspector, Torznab search, RSS auto-downloader, `.torrent` creator, and **300+ MiB/s HTTP Range media streaming** (`/stream/:id/:file`) for browsers, VLC, and mpv.
- **🔒 Hardened by default:** Capability-isolated protocol parsers (`caps: []`), `O_NOFOLLOW` + canonical path confinement, HTTP Basic/API-key/Bearer/RBAC/SSO auth, DNS-rebinding `Host` protection, CSRF tokens, fail-closed VPN interface kill-switch, SOCKS5 proxy, IP blocklists, and live BEP 8 MSE/PE stream encryption.

---

## ✨ Features

### Core BitTorrent Protocol (`bitblood_proto`, `caps: []`)
| Capability | Details |
|---|---|
| **BitTorrent v1, v2 & Hybrid** | BEP 3 bencode (raw `info`-span preservation) + **BEP 52** SHA-256 16 KiB Merkle trees, `file tree`, `piece layers`, audit-path proofs, BEP 47 padding alignment |
| **Magnets & Metadata** | BEP 9 `ut_metadata` (16 MiB OOM cap, pre-metadata bitfield buffering), `urn:btih:` (hex & Base32), `urn:btmh:1220...` (v2/hybrid), `x.pe`, `ws=`, BEP 53 `so=` |
| **Peer Wire Extensions** | BEP 3/10 core + extended wire, **BEP 6 Fast Extension** (`HaveAll`/`HaveNone`/`SuggestPiece`/`RejectRequest`/`AllowedFast`), **BEP 11** inbound & outbound PEX (IPv4 + IPv6) |
| **Encryption & Transports** | **BEP 8 MSE/PE** (768-bit DH + SHA-1 + RC4-1024 live TCP stream transport; `tolerated`/`preferred`/`required`), **BEP 29 uTP** header/SACK/LEDBAT codec foundation |
| **Discovery & NAT** | **BEP 5 / BEP 32** dual-stack IPv4/IPv6 Mainline DHT (IP-bound rotating tokens, `implied_port`, TTL-capped store, atomic `dht_nodes.bencode` persistence, 15m bucket refresh), **BEP 14** Local Peer Discovery (LPD), **NAT-PMP (RFC 6886)** & **UPnP-IGD** port mapping |
| **Trackers & WebSeeds** | HTTP/HTTPS & BEP 15 UDP trackers (strict `interval`/`min_interval`, `started`/`completed`/`stopped` events, source-IP validation, `peers6`), **BEP 19** GetRight HTTP Range WebSeeds |
| **Smart Piece Selection** | Rarest-first, endgame (`Cancel` + request timeouts), selective file download, per-file priorities (`low`/`normal`/`high`), sequential mode + first/last piece priority, tit-for-tat + optimistic unchoke |

### Daemon, Storage & Privacy
- **Crash-safe positional storage:** Bounded LRU open-FD cache (`FdCache`), `.part` staging, `AtomicFile` (`SyncMode.Ordered` `fsync` + atomic rename) finalization, `O_NOFOLLOW` symlink rejection, canonical root confinement, and empty-directory cleanup.
- **Single-file SQLite fast-resume:** Powered by `bsqlite` with incremental piece progress flushes, explicit `finalized` state, cumulative transfer stats, and idempotent schema migrations.
- **Queues, limits & scheduling:** Enforced download queue with `queue-move-*` reordering, sliding-window speeds & ETA, `ratelimit` bandwidth caps, alternate-speed ("turtle") day/time schedules (including overnight wrap-around), and seed-ratio / seed-idle auto-stop.
- **Privacy networking:** Fail-closed **VPN interface binding / kill-switch** (`bind-interface: "wg0"` refuses `0.0.0.0` fallback), **RFC 1928/1929 SOCKS5** outbound peer proxy, and **IP blocklists** (P2P/PeerGuardian + CIDR, merged-interval `O(log N)` lookup, 16 MiB HTTP subscriptions).

### Web UI v2.5, APIs & Automation
- **Embedded Web UI v2.5:** Responsive single-file UI (zero CDN deps) featuring live global/per-torrent speeds & ETA, search (`/`), status/label filters, sorting, bulk actions, drag-and-drop `.torrent` upload, **4-tab Inspector** (Files w/ wanted & priority + inline `<video>`/`<audio>` streamer, Peers, Trackers, Info & Controls), **Create `.torrent` modal**, **Torznab Search & RSS modal**, **Settings modal**, Turtle toggle, and Dark/Light/System themes.
- **Pluggable Web UI:** Set `BITBLOOD_WEB_HOME` or `TRANSMISSION_WEB_HOME` to serve external UIs (**Flood**, **Shift**, **Combustion**, **TrguiNG**) safely from disk.
- **HTTP Range Media Streaming:** `GET`/`HEAD /stream/:id/:file` with RFC 7233 `206 Partial Content`, `Accept-Ranges: bytes`, and automatic sequential + first/last piece boost when seeking ahead (`503` + `Retry-After: 1`).
- **Automation & Observability:** RSS 2.0 / Atom auto-downloader (glob + `|` OR include/exclude rules, 10k FIFO seen-GUID store), Torznab/Newznab multi-indexer search, `script-torrent-done` (`TR_TORRENT_*` env, direct exec, no shell) + JSON completion webhooks, **Prometheus `GET /metrics`**, and `ETag`/`304` live `GET /transmission/events`.
- **Multi-user Auth & RBAC:** `Admin` / `User` / `ReadOnly` roles, `X-Api-Key` / `Bearer` / `Basic` (constant-time SHA-256 & Transmission `{sha1}`), gated trusted-proxy SSO/OIDC headers, `rpc-host-whitelist`, and `X-Transmission-Session-Id` CSRF protection.

---

## 📊 Benchmarks

Measured sequentially (one stack up at a time, zero contention) on a 4-thread Linux x86_64 host (`nux`, Intel Core i5-7260U, 15 GiB RAM, Ubuntu 24.04, Docker 29.3.0) with identical `ubuntu:24.04` containers, single `/data` mounts (atomic `rename(2)`), the same local BEP 15 UDP tracker, TCP transport, and deterministic payloads (all SHA-256 verified):

### Head-to-Head: BitBlood vs. Transmission 4.0.5 vs. qBittorrent 4.6.3 (`libtorrent 2.0.10`)

| Benchmark | **BitBlood 0.1.0** (`--release`) | **Transmission 4.0.5** (Incumbent) | **qBittorrent 4.6.3** (`libtorrent 2.0.10`) |
|---|---:|---:|---:|
| **Idle RAM (per daemon)** | **1.68 MiB** | 2.73 MiB | 17.68 MiB *(10.5× higher)* |
| **`.torrent` Creation (256 MiB v1)** | **1,197.3 MiB/s** (`0.21 s`) | 339.8 MiB/s (`0.75 s`) | N/A (no CLI creator) |
| **`.torrent` Creation (128 MiB hybrid v1+v2)** | **383.6 MiB/s** (`0.33 s`) | N/A (v1-only CLI) | N/A (no CLI creator) |
| **1-to-1 P2P End-to-End (256 MiB)** | **232.2 MiB/s** (`1.10 s`) | 5.7 MiB/s (`44.67 s`) | 135.7 MiB/s (`1.89 s`) |
| **1-to-1 P2P Wire Phase (256 MiB)** | **261.8 MiB/s** (`2.20 Gbps`) | 7.7 MiB/s (`65 Mbps`) | 228.1 MiB/s (`1.91 Gbps`) |
| **1-to-1 Time to First Byte (TTFB)** | **0.125 s** | 11.279 s | 0.764 s |
| **1-to-2 Multi-File Hybrid Swarm (256 MiB)** | **199.6 MiB/s** (`1.28 s`) | 8.9 MiB/s (`28.86 s`) | 169.5 MiB/s (`1.51 s`) |
| **Encrypted End-to-End (`required`, 64 MiB)** | **228.9 MiB/s** (`0.28 s`) | 3.1 MiB/s (`20.51 s`) | 59.1 MiB/s (`1.08 s`) |
| **Encrypted Wire (`required`, 64 MiB)** | **376.3 MiB/s** (`0.17 s`) | 7.1 MiB/s (`9.04 s`) | 90.0 MiB/s (`0.71 s`) |
| **HTTP Range Media Streaming (`/stream`)** | **305.8 MiB/s** (`2.57 Gbps`) | N/A | N/A |
| **`POST /transmission/rpc` (`torrent-get`, seq)** | **3,944 req/s** (`0.25 ms` p50) | 3,109 req/s (`0.32 ms` p50) | N/A |
| **`GET /api/v2/torrents/info` (seq / c=16)** | **4,872 / 4,575 req/s** (`0.20 ms`) | N/A | 1,059 / 2,063 req/s (`0.81 ms`) |
| **`GET /api/v2/sync/maindata` (seq / c=16)** | **4,465 / 4,609 req/s** (`0.21 ms`) | N/A | 1,144 / 1,661 req/s (`0.83 ms`) |
| **`GET /metrics` (Prometheus, seq / c=16)** | **5,278 / 4,687 req/s** (`0.18 ms`) | N/A | N/A |
| **`GET /transmission/events` (`304`, seq)** | **5,265 req/s** (`0.19 ms` p50) | N/A | N/A |

**Highlights:**
- **Outperforms both qBittorrent 4.6.3 (`libtorrent 2.0.10`) and Transmission 4.0.5** across every tested P2P, swarm, MSE-encrypted, `.torrent` creation, and API throughput benchmark — **1.71× faster** end-to-end than qBittorrent on 256 MiB TCP, **3.87× faster** e2e (**4.18×** wire) on MSE-encrypted transfers, and **40× faster** than Transmission 4.0.5.
- **Ultra-low latency & API speed:** Event-driven coordinator wakeups cut time-to-first-byte to **125 ms** (**6.1× faster** than qBittorrent, **90× faster** than Transmission), while beating Transmission on `/transmission/rpc` and beating qBittorrent **4.6×** on `/api/v2/torrents/info` and **3.9×** on `/api/v2/sync/maindata`.
- **Single-volume tip for Docker:** Mount one `/data` volume (containing `completed/`, `incomplete/`, and `watch/`) so `incomplete → completed` finalization uses sub-millisecond atomic `rename(2)` (`0.000 s` move wait) instead of cross-mount `EXDEV` copy+delete.

---

## 🚀 Quick Start

### Docker Compose (Recommended)

```yaml
services:
  bitblood:
    build: .
    container_name: bitblood
    restart: unless-stopped
    ports:
      - "9091:9091/tcp"   # Web UI v2.5, Transmission RPC, qBit API v2, /stream, /metrics
      - "33022:33022/tcp" # BitTorrent peer listener
      - "33022:33022/udp" # Mainline DHT & UDP trackers
    environment:
      # Allow LAN / reverse-proxy Host headers (DNS-rebinding protection is on by default)
      BITBLOOD_RPC_HOST_WHITELIST: "localhost,127.0.0.1,bitblood.local"
      # Optional: enable RPC / Web UI authentication
      # BITBLOOD_RPC_AUTH_REQUIRED: "true"
      # BITBLOOD_RPC_USERNAME: "admin"
      # BITBLOOD_RPC_PASSWORD: "change-me"
    volumes:
      - ./config:/config
      - ./data:/data      # Single volume -> atomic incomplete -> completed rename(2)
```

Or run the included side-by-side shadow stack (`:9092` Web UI, `:33023` peer/DHT):

```bash
docker compose -f docker-compose.shadow.yml up -d --build
curl -fsS http://127.0.0.1:9092/health
```

### Build from Source

Requires [Blood](https://blood-lang.org) `v0.0.27`:

```bash
export PATH="$HOME/.blood/bin:$PATH"

# Build release binary (~8.7 MiB, links only libc + libm)
blood build --release -o out/bitblood bitblood.main

# Run daemon
./out/bitblood \
  --config-dir ./dev-cfg \
  --download-dir ./dev-data/completed \
  --incomplete-dir ./dev-data/incomplete \
  --watch-dir ./dev-data/watch \
  --rpc-port 9091 \
  --peer-port 33022
```

Open **`http://127.0.0.1:9091/`** in your browser for Web UI v2.5.

---

## 🔌 Ecosystem & API Compatibility

| Client / Tool | Endpoint | Protocol |
|---|---|---|
| **Sonarr / Radarr / Prowlarr** (Transmission) | `http://<host>:9091/transmission/rpc` | Transmission RPC v17 & v18 (JSON-RPC 2.0) |
| **Sonarr / Radarr / Prowlarr** (qBittorrent) | `http://<host>:9091/api/v2/*` | qBittorrent Web API v2 (`2.9.3`) |
| **VueTorrent / qui / `cross-seed`** | `http://<host>:9091/api/v2/*` | qBittorrent Web API v2 (`SID` cookie, `sync/maindata`) |
| **Flood / Shift / Combustion / TrguiNG** | `TRANSMISSION_WEB_HOME=/path/to/ui` | Pluggable static UI + `/transmission/rpc` |
| **VLC / mpv / Browser HTML5 Video** | `http://<host>:9091/stream/<id>/<fileIdx>` | RFC 7233 `206 Partial Content` HTTP Range |
| **Prometheus / Grafana** | `http://<host>:9091/metrics` | OpenMetrics / Prometheus text `0.0.4` |
| **Live Updates / Custom Dashboards** | `http://<host>:9091/transmission/events` | SSE snapshot + `ETag` / `304 Not Modified` |
| **Search, RSS & Torrent Creator** | `/api/search`, `/api/indexers`, `/api/rss`, `/api/torrent/create` | JSON REST (CSRF / API-key protected) |

---

## 🛠️ CLI & `.torrent` Creator

```bash
# Run daemon (supports --bind-interface for VPN kill-switch and --web-home for custom UIs)
bitblood daemon --config-dir /config --bind-interface wg0 --web-home /opt/vuetorrent

# Create a BitTorrent v1, v2, or Hybrid (v1+v2) .torrent file
bitblood create ./ubuntu.iso -o ./ubuntu.torrent \
  --format hybrid \
  --tracker udp://tracker.example.org:6969/announce \
  --webseed https://mirror.example.org/isos/ \
  --comment "Built with BitBlood"
```

---

## ⚙️ Configuration

BitBlood reads and atomically persists Transmission-compatible `settings.json` in `--config-dir`, with `BITBLOOD_*` environment variable overrides:

| Setting (`settings.json`) | Env Override | Default | Purpose |
|---|---|---|---|
| `rpc-authentication-required` | `BITBLOOD_RPC_AUTH_REQUIRED` | `false` | Require Basic / API-key auth on RPC & Web UI |
| `rpc-username` / `rpc-password` | `BITBLOOD_RPC_USERNAME` / `_PASSWORD` | `""` | Supports plaintext or Transmission `{sha1}` hashes |
| `rpc-host-whitelist` | `BITBLOOD_RPC_HOST_WHITELIST` | `""` | Allowed `Host` headers (localhost always allowed when enabled) |
| `web-home` | `BITBLOOD_WEB_HOME` / `TRANSMISSION_WEB_HOME` | `""` | Serve an external Web UI directory instead of embedded UI |
| `encryption` | `BITBLOOD_ENCRYPTION` | `"preferred"` | BEP 8 MSE/PE policy: `tolerated`, `preferred`, `required` |
| `bind-interface` | `BITBLOOD_BIND_INTERFACE` | `""` | Fail-closed VPN kill-switch interface (e.g. `wg0`, `tun0`) |
| `socks5-enabled` / `socks5-host` / `socks5-port` | `BITBLOOD_SOCKS5_*` | `false` / `1080` | Route outbound peer connections through RFC 1928/1929 SOCKS5 |
| `blocklist-enabled` / `blocklist-url` | `BITBLOOD_BLOCKLIST_*` | `false` / `""` | P2P/CIDR IP blocklist enforcement & HTTP subscription |
| `lpd-enabled` / `port-forwarding-enabled` | `BITBLOOD_LPD_ENABLED` / `_PORT_FORWARDING_ENABLED` | `false` | BEP 14 multicast LPD & NAT-PMP / UPnP-IGD port mapping |
| `streaming-enabled` / `qbit-api-enabled` | `BITBLOOD_STREAMING_ENABLED` / `_QBIT_API_ENABLED` | `true` | Toggle `/stream/:id/:file` and `/api/v2/*` endpoints |
| `alt-speed-enabled` / `alt-speed-time-*` | `BITBLOOD_ALT_SPEED_*` | `false` | Turtle speed limits & day/time scheduler |
| `script-torrent-done-*` / `webhook-url` | `BITBLOOD_SCRIPT_TORRENT_DONE_*` / `_WEBHOOK_URL` | `false` / `""` | Post-completion script (`TR_TORRENT_*`) & HTTP JSON webhook |
| `multi-user-enabled` / `trusted-proxy-auth-enabled` | `BITBLOOD_MULTI_USER_ENABLED` / `_TRUSTED_PROXY_*` | `false` | Multi-user RBAC (`users.json`) & reverse-proxy SSO header |
| `allow-private-http` | `BITBLOOD_ALLOW_PRIVATE_HTTP` | `false` | Opt-in private/LAN/Docker HTTP trackers, WebSeeds & webhooks |

---

## 🏗️ Architecture

```mermaid
flowchart LR
    subgraph Proto["bitblood_proto (caps: [] — Zero I/O)"]
        B[bencode / metainfo / merkle]
        M[magnet / bitfield / picker / choker]
        W[wire BEP 3/6/9/10/11 / mse BEP 8 / utp BEP 29]
        D[tracker_proto / dht_proto BEP 5+32 / lpd_proto]
    end

    subgraph Daemon["bitblood (Native Executable)"]
        ENG[engine & daemon coordinator]
        NET[peer / mse_stream / socks5 / netbind / blocklist / dht / lpd / nat / tracker / webseed]
        STO[storage + FdCache / state bsqlite / creator]
        AUTO[rss / hooks / search / auth]
        HTTP[http.serve_on io_uring]
    end

    subgraph Surface["External Interfaces"]
        UI[Web UI v2.5 / Pluggable Web UI]
        TR[Transmission RPC v17 & v18]
        QB[qBittorrent Web API v2]
        ST["/stream/:id/:file (206 Range)"]
        OB["/metrics & /transmission/events"]
    end

    Proto --> ENG
    ENG --> NET
    ENG --> STO
    ENG --> AUTO
    ENG --> HTTP
    HTTP --> UI
    HTTP --> TR
    HTTP --> QB
    HTTP --> ST
    HTTP --> OB
```

### Repository Layout (~49.5k LOC Pure Blood)

```text
bitblood/
├── workspace.blood                 # Pinned Blood v0.0.27 toolchain + explicit capability grants
├── packages/
│   ├── bitblood_proto/src/         # caps: [] — pure protocol codecs, crypto & algorithms
│   │   ├── bencode.blood           # BEP 3 canonical bencode + raw info-span scanner
│   │   ├── metainfo.blood          # v1, v2 & Hybrid .torrent parser (BEP 3/19/47/52)
│   │   ├── merkle.blood            # BEP 52 SHA-256 16 KiB Merkle trees & audit proofs
│   │   ├── magnet.blood            # urn:btih / urn:btmh / ws / x.pe / BEP 53 so=
│   │   ├── bitfield.blood          # BEP 3 MSB-first bitfield
│   │   ├── picker.blood            # Rarest-first, selective, priority, sequential, endgame
│   │   ├── choker.blood            # Tit-for-tat + optimistic unchoke selector
│   │   ├── wire.blood              # BEP 3/6/9/10/11 peer wire, Fast ext, IPv4/IPv6 PEX
│   │   ├── mse.blood               # BEP 8 768-bit DH + SHA-1 + RC4-1024 cipher
│   │   ├── utp_proto.blood         # BEP 29 uTP framing, SACK & LEDBAT controller
│   │   ├── tracker_proto.blood     # BEP 3 HTTP + BEP 15 UDP + peers6 codecs
│   │   ├── dht_proto.blood         # BEP 5/32 KRPC, IPv4/IPv6 routing tables & snapshots
│   │   └── lpd_proto.blood         # BEP 14 BT-SEARCH multicast codec
│   └── bitblood/src/               # Native daemon, storage, APIs & embedded Web UI
│       ├── config.blood            # Transmission settings.json + env overrides + atomic save
│       ├── storage.blood           # Positional I/O, O_NOFOLLOW confinement, AtomicFile, FdCache
│       ├── state.blood             # bsqlite fast-resume, migrations & cumulative stats
│       ├── engine.blood            # Multi-torrent coordinator, queues, ratio/idle, alt-speed
│       ├── peer.blood              # Concurrent TCP peer sessions (Fast, PEX, MSE, SOCKS5)
│       ├── daemon.blood            # Structured concurrency, discovery, RSS, hooks, NAT, LPD
│       ├── dht.blood / tracker.blood / webseed.blood / lpd.blood / nat.blood
│       ├── blocklist.blood / socks5.blood / netbind.blood / mse_stream.blood
│       ├── creator.blood / stream.blood / search.blood / rss.blood / hooks.blood / auth.blood
│       ├── rpc.blood / jsonrpc2.blood / qbit_api.blood / webui.blood
│       └── main.blood              # CLI (daemon + create) & root capability wiring
├── Dockerfile                      # Multi-stage Blood release build -> minimal runtime
└── docker-compose.shadow.yml       # Side-by-side shadow deployment compose
```

---

## 🧪 Development & Testing

```bash
export PATH="$HOME/.blood/bin:$PATH"

blood check   # Type-check & verify zero-capability isolation on bitblood_proto
blood test    # Run all 132 unit, property (pkg/verify), and live loopback E2E tests
blood lint    # Static lint checks
```

### Toolchain & Security Notes
- **HTTPS Tracker TLS:** Blood `v0.0.27`'s C-FFI header sandbox currently prevents linking `tls.openssl`; BitBlood therefore keeps zero FFI and uses `tls.Unaudited` paired with `std.sys.TlsRoots.Live` X.509 verification until upstream Blood opens OpenSSL linking.
- **Private/LAN HTTP Trackers:** Blood's HTTP client blocks private RFC 1918 IPs by default (SSRF protection). For self-hosted Docker/LAN HTTP trackers, WebSeeds, or local webhooks, either use BEP 15 UDP (`udp://...`) or explicitly set `allow-private-http: true` (`BITBLOOD_ALLOW_PRIVATE_HTTP=true`).

---

## 📄 License

[MIT](LICENSE) — Copyright (c) 2026 BitBlood Contributors.
