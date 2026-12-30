# BitBlood

A first-party BitTorrent daemon written in [Blood](https://blood-lang.org) (`v0.0.27`) — built both as a drop-in Transmission replacement (with Transmission JSON-RPC v17 for Sonarr/Radarr + a minimal built-in Web UI) and as an open-source reference architecture for real-world network daemons in Blood.

## Features

- **Pure, zero-capability protocol library (`bitblood_proto`, `caps: []`):**
  - **BEP 3 Bencode & Metainfo:** canonical encoder, prefix decoder, raw `info`-span extraction (preserves non-canonical `.torrent` hashes), multi-file path traversal validation, and `verify` property-tested roundtrips.
  - **BEP 9 Magnet URIs & `ut_metadata`:** hex + Base32 `urn:btih:` parsing and 16 KiB metadata piece assembly + SHA-1 verification.
  - **BEP 3 / 10 / 11 Peer Wire:** 68-byte handshake, streaming length-prefixed framing with DoS cap, extension handshake, and compact IPv4 PEX.
  - **BEP 3 / 15 Trackers & BEP 5 Mainline DHT:** HTTP/HTTPS & UDP tracker codecs, Kademlia 160-bucket XOR routing table, and KRPC packet codec.
  - **Piece Picker & Choker:** MSB-first `Bitfield` (spare-bit checked), rarest-first + partial-priority + endgame `PiecePicker` (property-tested), and tit-for-tat + optimistic unchoke selector.
- **Native Daemon (`bitblood`):**
  - **Positional Disk Storage:** multi-file `std.sys.Fs.read_at`/`write_at`, `.part` suffix in `incomplete-dir`, SHA-1 piece verification (`std.crypto.Sha1`), and atomic `incomplete` → `completed` finalization.
  - **SQLite Fast-Resume:** single-file `bitblood.db` via Blood's first-party `bsqlite` (no scattered `.resume` or orphaned `.tmp` files).
  - **Transmission `settings.json` Compatible:** reads existing Transmission `settings.json` keys out of `--config-dir`.
  - **Transmission JSON-RPC v17 (`/transmission/rpc`):** `409` `X-Transmission-Session-Id` CSRF handshake, `session-get/set/stats`, `free-space`, `port-test`, `torrent-get/add/start/stop/remove/verify/set/set-location` (tested against Sonarr & Radarr flows).
  - **Minimal Built-In Web UI:** zero-dependency dark UI served at `/` and `/transmission/web/`.
  - **Watch Directory:** auto-imports `.torrent` files from `--watch-dir`.

## Architecture & Blood Idioms Demonstrated

```text
bitblood/
├── workspace.blood                 # Pinned toolchain + explicit capability grants
├── packages/
│   ├── bitblood_proto/             # caps: [] — pure protocol codecs & algorithms
│   │   └── src/
│   │       ├── bencode.blood       # BEP 3 canonical bencode + raw info-span scanner
│   │       ├── metainfo.blood      # .torrent parser + single/multi-file validation
│   │       ├── magnet.blood        # Hex & Base32 magnet:? URI parser
│   │       ├── bitfield.blood      # BEP 3 MSB-first bitfield
│   │       ├── picker.blood        # Rarest-first, partial-priority, endgame picker
│   │       ├── choker.blood        # Tit-for-tat + optimistic unchoking
│   │       ├── wire.blood          # BEP 3/9/10/11 peer wire, ut_metadata, PEX
│   │       ├── tracker_proto.blood # BEP 3 HTTP + BEP 15 UDP tracker codecs
│   │       └── dht_proto.blood     # BEP 5 KRPC + 160-bucket Kademlia routing table
│   └── bitblood/                   # Native executable + live I/O daemon
│       └── src/
│           ├── config.blood        # Transmission settings.json loader
│           ├── storage.blood       # Positional read_at/write_at + SHA-1 + finalize
│           ├── state.blood         # bsqlite persistence (linear Database handle)
│           ├── tracker.blood       # Live HTTP/HTTPS (http.Client) + UDP trackers
│           ├── dht.blood           # Live BEP 5 UDP Mainline DHT node
│           ├── peer.blood          # TCP peer session worker (BEP 3/9/10/11)
│           ├── engine.blood        # Multi-torrent coordinator & watch-dir scanner
│           ├── rpc.blood           # Transmission JSON-RPC v17 over http.App
│           ├── webui.blood         # Embedded single-file Web UI
│           ├── daemon.blood        # Structured concurrency + Channel worker pool
│           └── main.blood          # CLI & root `provide` wiring
├── Dockerfile                      # Multi-stage Blood release build -> slim runtime
└── docker-compose.shadow.yml       # Side-by-side shadow test compose file
```

### Blood Patterns Highlighted
1. **Least-privilege capability split:** `bitblood_proto` declares `caps: []`, making it statically impossible for protocol parsing or piece-picking code to perform I/O.
2. **Explicit effects & linear resources:** `bsqlite.Database`, `std.os.Fd`, `DhtNode`, `std.sync.Shared`, and `std.sync.Channel` are linear resources cleaned up deterministically via `defer` and `std.mem.replace`.
3. **Structured concurrency with bounded memory:** `daemon.blood` runs `http.serve_on` (with Linux `io_uring`), an inbound TCP accept loop, a discovery coordinator, and a fixed worker pool reading from a bounded `std.sync.Channel<(i64, PeerAddr)>` inside a single `scope`.
4. **Property testing (`pkg/verify`) + live loopback integration tests:** Pure protocol invariants are property-tested, and real loopback TCP seeding/downloading, two-node DHT `get_peers`, `bsqlite` fast-resume, and live HTTP Transmission RPC `409` CSRF handshakes run on every `blood test`.

## Quick Start

```bash
export PATH="$HOME/.blood/bin:$PATH"

# Check, lint, and run all unit + property + loopback E2E tests
blood check
blood test
blood lint

# Build release binary
blood build --release -o out/bitblood bitblood.main

# Run locally
./out/bitblood --config-dir ./dev-cfg --download-dir ./dev-data/completed \
  --incomplete-dir ./dev-data/incomplete --watch-dir ./dev-data/watch \
  --rpc-port 9091 --peer-port 33022
```

## Docker

```bash
# Shadow test alongside existing Transmission (Web UI on http://localhost:9092/)
docker compose -f docker-compose.shadow.yml up -d --build

# Health check
curl -fsS http://127.0.0.1:9092/health
```

### Replacing Transmission in Docker Compose
Mount your existing `/config` (containing `settings.json`) and `/data` volumes, and expose `9091/tcp`, `33022/tcp`, and `33022/udp`. Sonarr and Radarr connect to `http://<host>:9091/transmission/rpc` with zero configuration changes.

## License

MIT
