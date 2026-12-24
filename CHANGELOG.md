# Changelog

## 0.1.0-alpha.2 — 2026-12-24

Phase 2 multi-flow ECMP discovery, path DAG, and JSON output.

- `--flows N` (default 6) sends distinct Paris flows. `--flows 1` keeps Phase 1 single-flow behavior.
- UDP flows use distinct destination ports with a constant per-flow checksum. ICMP Echo flows use distinct identifiers with a constant per-flow checksum.
- Each flow stops independently at the destination. Results include per-flow traces and merged per-hop statistics.
- Optional `--mda` expands flows with the Multipath Detection Algorithm at 95% confidence (`n=2 → 6`, `n=3 → 11`, `n=4 → 16`, `n=5 → 21`, …).
- `PathGraph` records source, routers, silent placeholders keyed by TTL and predecessor, destination, edges, branch points, merge points, routing loops, and distinct end-to-end paths.
- Text output adds a merged hop table with ECMP flow grouping and a paths breakdown.
- `--json` writes target, config, hops, flows, and the path graph.
- Rootless Fake tests cover a diamond ECMP topology, a routing loop, a silent hop on one branch, MDA expansion, text snapshots, and JSON round-trip.
- `lab/ecmp-netns.sh` builds a Linux network-namespace ECMP diamond for live multipath checks.

## 0.1.0-alpha.1 — 2026-12-24

Phase 0 feasibility spike and Phase 1 core engine.

- Confirmed Blood 0.0.22 can bind libc `socket`, `setsockopt`, `sendto`, `recvfrom`, `poll`, `close`, and `getnameinfo` from a user package with no C shim. `getnameinfo` needs `@ptr mut [u8]` buffers.
- `IP_TTL`, `IP_HDRINCL`, `std.sys.Clock.now()`, `std.sys.ColorMode`, and `std.sys.Tty.winsize` compile and run from a user package.
- Single-flow Paris UDP and ICMP Echo traceroute with RFC 1071 checksums and constant per-flow checksums.
- Reverse DNS via `getnameinfo`, on by default, cached per IP, disabled with `-n` / `--no-dns`.
- Per-hop text table with hostname/IP, loss %, min/avg/max RTT, and Blood-motif color with a plain fallback.
- Privilege failures print the Linux `CAP_NET_RAW` or macOS `sudo` remedy and exit `3`.
- Rootless unit tests cover checksums, Paris invariance, packet parse/match, Fake traces, stats, CLI parsing, rendering, and privilege text.
