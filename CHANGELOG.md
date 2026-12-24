# Changelog

## 0.1.0-alpha.1 — 2026-12-24

Phase 0 feasibility spike and Phase 1 core engine.

- Confirmed Blood 0.0.22 can bind libc `socket`, `setsockopt`, `sendto`, `recvfrom`, `poll`, `close`, and `getnameinfo` from a user package with no C shim. `getnameinfo` needs `@ptr mut [u8]` buffers.
- `IP_TTL`, `IP_HDRINCL`, `std.sys.Clock.now()`, `std.sys.ColorMode`, and `std.sys.Tty.winsize` compile and run from a user package.
- Single-flow Paris UDP and ICMP Echo traceroute with RFC 1071 checksums and constant per-flow checksums.
- Reverse DNS via `getnameinfo`, on by default, cached per IP, disabled with `-n` / `--no-dns`.
- Per-hop text table with hostname/IP, loss %, min/avg/max RTT, and Blood-motif color with a plain fallback.
- Privilege failures print the Linux `CAP_NET_RAW` or macOS `sudo` remedy and exit `3`.
- Rootless unit tests cover checksums, Paris invariance, packet parse/match, Fake traces, stats, CLI parsing, rendering, and privilege text.
