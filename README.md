<div align="center">

# 🩸 BitBlood

**Native BitTorrent daemon, WireGuard VPN sidecar & desktop client written in pure [Blood](https://blood-lang.org).**

[**bitblood.maybalco.com**](https://bitblood.maybalco.com) · [Watch Launch Film](https://bitblood.maybalco.com/#launch-video) · [Download v0.1.2](https://github.com/rogersau/bitblood/releases/latest)

[![Release](https://img.shields.io/github/v/release/rogersau/bitblood?style=flat-square&color=dc1f3a)](https://github.com/rogersau/bitblood/releases/latest)
[![Tests](https://img.shields.io/badge/Tests-237%2F237%20Passing-dc1f3a?style=flat-square)](#development)
[![Idle RAM](https://img.shields.io/badge/Idle%20RAM-1.79%20MiB-141414?style=flat-square)](#benchmarks)
[![Docker](https://img.shields.io/badge/Docker-11.4%20%7C%2015.4%20%7C%2022.1%20MB%20(scratch)-141414?style=flat-square)](#quick-start)
[![Desktop](https://img.shields.io/badge/Desktop-5.6%20MiB%20Blood%20ui.kit-dc1f3a?style=flat-square)](#native-desktop)
[![License: MIT](https://img.shields.io/badge/License-MIT-343230?style=flat-square)](LICENSE)

</div>

---

## Benchmarks

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/benchmarks-dark.png">
  <source media="(prefers-color-scheme: light)" srcset="docs/benchmarks-light.png">
  <img alt="BitBlood vs qBittorrent 4.6.3 vs Transmission 4.0.5 Docker benchmarks" src="docs/benchmarks-dark.png" width="100%">
</picture>

*Same host: **311.6 MiB/s (2.61 Gbps)** HTTP Range `/stream/:id/:file` · **380.8 MiB/s** hybrid v1+v2 `.torrent` creation · **6,213 req/s** live `/events` · **2.70 / 3.33 GiB/s** BloodVPN SOCKS5 / HTTP `CONNECT` proxies (`1.04 MiB` idle RAM).*

---

## Embedded Web UI

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/webui-dark.png">
  <source media="(prefers-color-scheme: light)" srcset="docs/webui-light.png">
  <img alt="BitBlood embedded Web UI v2.5" src="docs/webui-dark.png" width="100%">
</picture>

*Single-file, zero-CDN Blood-aligned UI at `/` — dark/light/system themes, in-place SSE/ETag updates, inline expanding 4-tab inspector, media streaming, Torznab/Newznab search, RSS auto-downloader & `.torrent` creator.*

### Native Desktop

A standalone native GPU client (`desktop/`, **5.6 MiB**, **51/51** desktop tests) built on Blood's official `ui`, `ui.kit`, `ui.app`, `ui.desktop`, and `ui.tokens` stack with full Web UI parity — cleanly isolated from the root workspace and Docker builds:

```bash
cd desktop
blood pkg fetch
blood check && blood test && blood lint
blood build --frozen --release -o ../out/bitblood-desktop bitblood_desktop.main
../out/bitblood-desktop --url http://127.0.0.1:9091
```

> No system `clang`? Point `BLOOD_CC` at Blood's bundled LLVM 18 driver (e.g. `BLOOD_CC="$HOME/.blood/bin/clang"`) or install `clang-18 lld-18`.

---

## Quick Start

| Variant | Docker (`FROM scratch`) | Native Binary | Idle RAM | Includes |
|---|---|---|---:|---|
| **BitBlood** *(default)* | `ghcr.io/rogersau/bitblood:latest` (**15.4 MB**) | `bitblood` (**11.3 MiB**) | **1.79 MiB** | Non-root (`1000:1000`) BT daemon + Web UI (`:9091`), zero `NET_ADMIN`, AWS-LC TLS |
| **BloodVPN** | `ghcr.io/rogersau/bitblood:vpn` (**11.4 MB**) | `bloodvpn` (**4.3 MiB**) | **1.04 MiB** | WireGuard + `nftables` kill-switch + SOCKS5 (`:1080`) + HTTP (`:8888`) + UI (`:8000`) |
| **All-in-One** | `ghcr.io/rogersau/bitblood:all` (**22.1 MB**) | `bloodvpn --exec bitblood` | **2.87 MiB** | Kill-switch & `wg0` up first, secret scrubbing, auto port-sync & clean `SIGTERM` |
| **Desktop** | — *(isolated `desktop/` pkg)* | `bitblood-desktop` (**5.6 MiB**) | Native GPU | Blood `ui.kit` GUI client (Metal/D3D12/wgpu), full v2.5 parity, native file pickers |

### Docker

```bash
# BitTorrent only (Web UI on http://127.0.0.1:9091/)
docker run -d --name bitblood -p 9091:9091 -p 33022:33022 -p 33022:33022/udp \
  -v ./config:/config -v ./data:/data ghcr.io/rogersau/bitblood:latest

# All-in-One: WireGuard (native PIA, AirVPN or Proton) + kill-switch + proxies + BitBlood
docker compose -f docker-compose.all.yml up -d
```

> Non-root BitBlood (`1000:1000`) needs writable bind mounts: run `mkdir -p config data && chown -R 1000:1000 config data` before first start. Compose stacks bind Web UI, proxy & control ports to `127.0.0.1` by default.

> Compose stacks: [All-in-One](docker-compose.all.yml) · [2-Container Sidecar](docker-compose.vpn.yml) · [Shadow Test (`:9092`)](docker-compose.shadow.yml)

### Native Linux Binaries (No Docker)

Download from [GitHub Releases](https://github.com/rogersau/bitblood/releases/latest) (`libc` + `libm` only):

```bash
curl -fsSL https://github.com/rogersau/bitblood/releases/latest/download/bitblood-linux-x86_64 -o bitblood
chmod +x bitblood && ./bitblood --config-dir ./cfg --download-dir ./data/completed

# Bare-metal All-in-One (BloodVPN supervises BitBlood behind wg0 + nftables kill-switch)
sudo VPN_PROVIDER=pia PIA_USER=... PIA_PASS=... PIA_REGION=aus VPN_PORT_FORWARDING=pia \
  ./bloodvpn --exec ./bitblood -- --config-dir ./cfg
```

---

## Drop-in Compatibility

| Ecosystem | Endpoint | Protocol |
|---|---|---|
| **Sonarr / Radarr / Prowlarr** | `/transmission/rpc` · `/api/v2/*` | Transmission v17/v18 & qBittorrent Web API v2 |
| **VueTorrent / qui / `cross-seed`** | `/api/v2/*` | qBittorrent Web API v2 (`2.9.3`, `SID` cookie, `sync/maindata`) |
| **Flood / Shift / Combustion / TrguiNG** | `TRANSMISSION_WEB_HOME=/path/to/ui` | Pluggable static UI + `/transmission/rpc` |
| **VLC / mpv / Browser Video** | `/stream/<id>/<fileIdx>` | RFC 7233 `206 Partial Content` + sequential piece boost |
| **Prometheus / Gluetun Clients** | `/metrics` · `:8000/v1/*` | Prometheus text format `0.0.4` & Gluetun Control API |

---

<details>
<summary><strong>Full features &amp; protocol support</strong></summary>

- **BitTorrent (`bitblood_proto`, `caps: []` zero-I/O):** v1, v2 & Hybrid (**BEP 52** SHA-256 Merkle), Magnets (`btih`/`btmh`/`x.pe`/`ws=`/BEP 53 `so=`), Fast (**BEP 6**), IPv4/IPv6 PEX (**BEP 11**), live **BEP 8 MSE/PE** RC4-1024, **BEP 29 uTP/LEDBAT**, dual-stack **BEP 5/32 DHT**, **BEP 14 LPD**, NAT-PMP/UPnP-IGD, HTTP/UDP trackers & **BEP 19 WebSeeds**.
- **Engine & Storage:** Parallel verify + coalesced `write_at` pool, bounded `FdCache`, `O_NOFOLLOW` path confinement, single-file `bsqlite` (WAL) fast-resume, selective file priorities, sequential/first-last piece mode, queues, seed ratio/idle caps & turtle schedules.
- **Privacy & Auth:** Fail-closed `bind-interface` kill-switch, outbound SOCKS5, P2P/CIDR blocklists + HTTP subscriptions, multi-user RBAC (`Admin`/`User`/`ReadOnly`), `X-Api-Key`/`Bearer`/`Basic`/trusted-proxy SSO, DNS-rebinding `Host` guard, CSRF tokens, and AWS-LC TLS/crypto (`tls.awslc` + `crypto.awslc`).
- **BloodVPN (`bloodvpn_proto`, `caps: []` zero-I/O):** Kernel WireGuard + atomic fail-closed `nftables` kill-switch, native **PIA WireGuard + 60-day PF** (`VPN_PROVIDER=pia`), static (AirVPN) & **NAT-PMP** (Proton) port sync to BitBlood/Transmission/qBit, epoll SOCKS5 (`:1080`) & HTTP `CONNECT` (`:8888`) with constant-time auth & VPN IP binding, plus `--exec` child supervision.

</details>

<details>
<summary><strong>Configuration (<code>settings.json</code> &amp; <code>BITBLOOD_*</code> env overrides)</strong></summary>

| `settings.json` Key | Env Override | Default | Purpose |
|---|---|---|---|
| `rpc-authentication-required` | `BITBLOOD_RPC_AUTH_REQUIRED` | `false` | Require auth on RPC & Web UI |
| `rpc-username` / `rpc-password` | `BITBLOOD_RPC_USERNAME` / `_PASSWORD` | `""` | Plaintext or Transmission `{sha1}` hash |
| `rpc-url` | `BITBLOOD_RPC_URL` | `"/transmission/"` | Base path for Transmission RPC, Web UI & qBit API v2 |
| `rpc-host-whitelist` | `BITBLOOD_RPC_HOST_WHITELIST` | `""` | Extra allowed `Host` headers (DNS-rebinding guard) |
| `rpc-host-whitelist-enabled` | `BITBLOOD_RPC_HOST_WHITELIST_ENABLED` | `true` | Enable the `Host` header DNS-rebinding guard |
| `web-home` | `BITBLOOD_WEB_HOME` / `TRANSMISSION_WEB_HOME` | `""` | External Web UI static asset directory |
| `encryption` | `BITBLOOD_ENCRYPTION` | `"preferred"` | BEP 8 MSE/PE: `tolerated` · `preferred` · `required` |
| `bind-interface` | `BITBLOOD_BIND_INTERFACE` | `""` | Fail-closed VPN kill-switch interface (`wg0`, `tun0`) |
| `socks5-enabled` / `socks5-host` / `socks5-port` | `BITBLOOD_SOCKS5_*` | `false` / `""` / `1080` | Outbound peer RFC 1928/1929 SOCKS5 proxy (`socks5-host` default `""`) |
| `blocklist-enabled` / `blocklist-url` | `BITBLOOD_BLOCKLIST_*` | `false` / `""` | P2P/CIDR IP blocklist & HTTP subscription |
| `lpd-enabled` / `port-forwarding-enabled` | `BITBLOOD_LPD_ENABLED` / `_PORT_FORWARDING_ENABLED` | `false` | BEP 14 LPD & NAT-PMP / UPnP-IGD port mapping |
| `streaming-enabled` / `qbit-api-enabled` | `BITBLOOD_STREAMING_ENABLED` / `_QBIT_API_ENABLED` | `true` | Toggle `/stream/:id/:file` and `/api/v2/*` |
| `alt-speed-enabled` / `alt-speed-time-*` | `BITBLOOD_ALT_SPEED_*` | `false` | Turtle speed limits & day/time scheduler |
| `script-torrent-done-*` / `webhook-url` | `BITBLOOD_SCRIPT_TORRENT_DONE_*` / `_WEBHOOK_URL` | `false` / `""` | Post-completion script & JSON webhook |
| `multi-user-enabled` / `trusted-proxy-auth-enabled` | `BITBLOOD_MULTI_USER_ENABLED` / `_TRUSTED_PROXY_*` | `false` | Multi-user RBAC (`users.json`) & SSO header |
| `allow-private-http` | `BITBLOOD_ALLOW_PRIVATE_HTTP` | `false` | Opt-in LAN/Docker HTTP trackers, WebSeeds & webhooks |
| — *(BloodVPN)* | `FIREWALL_TEARDOWN_ON_EXIT` | `true` | Tear down the `nftables` kill-switch on clean BloodVPN exit |

</details>

<details id="development">
<summary><strong>Architecture &amp; build from source</strong></summary>

```mermaid
flowchart LR
    Proto["bitblood_proto & bloodvpn_proto (caps: [] Zero I/O)"]
    Daemon["bitblood & bloodvpn Daemons"]
    API["Web UI v2.5 · Transmission RPC · qBit API v2 · SOCKS5/HTTP · /stream · /metrics"]
    Proto --> Daemon --> API
```

Requires **Blood 0.0.30** with Clang 18+ (`clang-18 lld-18`, or `BLOOD_CC` pointing at Blood's bundled LLVM). Production TLS/crypto use **AWS-LC** (`tls.awslc` + `crypto.awslc`). Test suite: **237/237** passing (**186** workspace + **51** desktop).

```bash
export PATH="$HOME/.blood/bin:$PATH"
blood pkg fetch && blood check && blood test && blood lint
blood build --frozen --release -o out/bitblood bitblood.main
blood build --frozen --release --opt s -o out/bloodvpn bloodvpn.main
```

</details>

---

[MIT License](LICENSE) · Copyright (c) 2026 BitBlood Contributors.
