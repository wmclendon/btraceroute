# Changelog

## Unreleased

## 0.1.0-alpha.8 — 2026-12-27

A redrawn live graph, Blood 0.0.25, and CI with tagged releases. The image and GIF exports are gone.

- Redraw the live graph on a new layered layout engine shared by the pixel and Unicode views. Hops are ordered to cut crossings and centered; wide ECMP hops stagger over two rows or fold into a roster; silent TTL runs collapse; tall paths tighten before they scroll. The Unicode view now draws real branch and merge lines instead of a list.
- Kitty-protocol terminals show labels as real terminal text over the picture, so they are sharp on high-density displays. The picture is sent only when it changes, and the pulse moves a small sprite. A 2400x1700 frame takes about 25 ms to lay out and encode; before, every tick re-encoded the whole picture.
- Later passes replace the graph only once complete. Quitting mid-pass keeps the last complete result, and the final graph is printed into the normal screen on exit.
- Remove `--snapshot`, `--export-gif`, and `--gif-speed`, with the PNG snapshot, SVG, and GIF renderers. Left/right scrolling is gone because the layout fits the window width; Space, `b`, and Page Up/Down now move by a page.
- Windows narrower than 80 columns no longer switch to ASCII.
- Add CI for Linux x86-64 and macOS arm64, and tagged GitHub releases. Both ECMP labs now fail unless both branches are found. Packaged Linux binaries are static and run on any x86-64 CPU.
- Pin Blood `0.0.25`. No source migration was needed from `0.0.23`.
- Keep live TTY redraws intact on macOS and Linux terminals. Raw keyboard mode shares the terminal file description with stdout, so marking stdin non-blocking also made frame writes non-blocking and truncated Kitty/iTerm2 images to 1024 bytes. Live mode now polls stdin, writes full frames, paints the alternate screen immediately, and honors `q` / Ctrl+C during probe waits.
- Pin Blood `0.0.23`. Blood `0.0.23` refuses checkout pins older than `0.0.23`, so `workspace.blood` now requires that compiler. Rootless tests, lint, and the Linux binary build pass on `0.0.23`. Windows live traces remain stubbed: `std.os.Libc.socket` / `setsockopt` / `getsockname` / `poll` are still POSIX-only, and `blood build --target windows-x64 --emit ir` still succeeds.
- Stop the Phase 6 Fake ECMP test from writing a PNG to `/opt/cursor/artifacts`. That Cloud Agent path is missing on a normal macOS or Linux checkout, so `blood test` failed with `std.sys.IoError`. The test still checks the in-memory PNG header.
- Keep the TTY live graph running until `q` or Ctrl+C. After each Paris pass the display stays up, the artery pulse continues, and the next pass starts automatically. Redraws use the alternate screen and replace the previous image in place to cut flicker.

## 0.1.0-alpha.7 — 2026-12-24

MPLS label-stack decoding, NAT detection warnings, opt-in per-hop ASN lookups, and a Windows feasibility stub.

- ICMPv4 and ICMPv6 Time Exceeded / Destination Unreachable parsers read RFC 4884 multi-part extensions, including the Length field in 32-bit words and the legacy 128-byte original-datagram offset when Length is 0 and the packet is longer than 136 bytes. A version-2 extension header must pass an RFC 1071 checksum. Class 1 C-Type 1 objects decode into `{ label, exp, s, ttl }` and are stored on probe replies and `PathGraph` nodes.
- Text output prints `[MPLS: L=104200 E=0 S=1 TTL=1]` or stacked `[MPLS: L=100/200]`. JSON hop and node records include an `mpls` array. Unicode/ASCII graphs, blood-drop PNG, and SVG print a compact `MPLS 104200` badge on the hop card.
- Quoted inner packets are compared with the probe that was sent. A rewritten source IP, source port, UDP checksum, or ICMP identifier/checksum sets `nat_detected`. Probe matching still succeeds after those rewrites by using destination IP, destination port, and probe identity. Text output tags `[NAT]` and prints a path summary; JSON sets `nat_detected` on the node and the top-level document; graphs print a scarlet `NAT` tag.
- `--asn` is off by default. When set, each unique public hop IP is looked up once through Team Cymru origin TXT (`d.c.b.a.origin.asn.cymru.com` or nibble-reversed `origin6.asn.cymru.com`). Private and special-use addresses are skipped. The resolver comes from `/etc/resolv.conf` or `1.1.1.1:53`, lookups time out at 500 ms, and failures fail open. Text prints `[AS13335]`, graphs print `AS13335`, and JSON records `asn` as a `u32` (`0` means none).
- Blood `0.0.22` can name the Windows target and Winsock constants, but `std.os.Libc.socket` / `setsockopt` / `getsockname` / `poll` remain POSIX-only. Live Windows traces fail with an explicit error. `blood build --target windows-x64 --emit ir` succeeds; producing a Windows `.exe` needs `lld-link` and the MSVC SDK. Linux and macOS builds are unchanged.
- Rootless tests cover MPLS parsing (single label, multi-label stack, legacy offset, bad checksum, non-MPLS objects, IPv4 and IPv6), NAT detection, ASN query names, DNS TXT encode/decode with compressed names, Team Cymru parsing, cache hits, fail-open lookups, and a Fake ECMP topology that renders MPLS, NAT, and `--asn` across text, JSON, Unicode, PNG, and SVG.

## 0.1.0-alpha.6 — 2026-12-24

SVG snapshots, animated GIF export, and a live artery pulse.

- Blood-drop arteries carry a glowing crimson/scarlet pulse bead with a bone tip and a short trailing glow. `--pulse` is on by default in live mode; `--no-pulse` hides the bead. The completed frame renders cleanly.
- Live Kitty/iTerm2 redraws and the Unicode fallback advance `pulse_phase` on each hop and during sliced probe waits so pulses keep moving while a trace is in flight.
- `--snapshot FILE` writes PNG by default and a standalone Blood-motif SVG when `FILE` ends in `.svg` (case-insensitive), including `--text` and `--json` runs. SVG uses the same DAG layout, teardrop `<clipPath>` fills of `1 - loss`, curved arteries, hop cards, header, and legend, with XML escaping.
- `--export-gif FILE.gif` records hop snapshots and writes a pure-Blood looping GIF89a with a shared 256-color Blood palette, NETSCAPE2.0 loop, and LZW frames. `--gif-speed` scales delays (`2.0` is twice as fast). Frames share the final canvas size, pulse unless `--no-pulse`, and hold the completed graph before looping.
- Rootless tests cover pulse motion, SVG clip fills and escaping, GIF89a structure and delay scaling, and Fake `--text` SVG/GIF export.

## 0.1.0-alpha.5 — 2026-12-24

Dual-stack Paris TCP SYN probes (`--proto tcp`).

- 20-byte TCP SYN codec for IPv4 and IPv6 with RFC 1071 checksums over the TCP pseudo-header (protocol 6).
- Paris TCP flows keep a constant 5-tuple: destination port stays `--port` / `-p` (default 80) and each flow uses a distinct source port. Probe identity is packed into the TCP sequence number with a magic tag because ICMP quotes only the first 8 TCP bytes.
- Live traces open raw TCP receive sockets beside the existing ICMP/ICMPv6 sockets. Intermediate hops match Time Exceeded quotes; the destination matches SYN-ACK, RST/RST-ACK, or ICMP unreachable.
- Because the raw SYN bypasses the kernel TCP state machine, a SYN-ACK to an unbound ephemeral port makes the host kernel emit an RST. That tears down the half-open connection on the target. The receive loop ignores outbound SYNs, those kernel RSTs, and unrelated TCP traffic.
- Text, JSON, Unicode/ASCII graphs, and blood-drop PNG headers show `TCP`, the destination port, and IPv4/IPv6. JSON records `proto: "tcp"` and `port`.
- UDP keeps the default destination port 33434. `--proto tcp` defaults to port 80.
- Rootless tests cover TCP checksum vectors, 5-tuple constancy, ICMP quote matching, SYN-ACK/RST matching, and Fake IPv4/IPv6 TCP ECMP diamonds.

## 0.1.0-alpha.4 — 2026-12-24

Inline blood-drop visualization for Ghostty, Kitty, WezTerm, and iTerm2, with a rich Unicode fallback.

- Pure-Blood RGBA renderer draws anti-aliased teardrop nodes whose fill height is `1 - loss`, curved latency/loss arteries, hop cards, and a dark Blood-motif palette.
- `--graphics auto|kitty|iterm2|unicode|ascii` selects the live transport. Auto mode uses Kitty graphics on Ghostty, Kitty, and WezTerm, iTerm2 inline images on `iTerm.app`, and Unicode elsewhere. `tmux` stays on Unicode unless `--graphics kitty` is passed.
- Live Kitty redraws save the cursor, delete image id 1, and transmit the updated PNG in 4096-byte base64 chunks so Ghostty can refresh in place.
- `--snapshot FILE.png` writes the rendered graph from any mode, including non-TTY runs.
- Unicode fallback adds fill-level gauges (`● ◕ ◑ ◔ ○`), rounded connectors, and explicit latency and loss on edges. `--ascii` and terminals narrower than 80 columns stay readable.
- `--text` / `--plain` keep the classic hop table. Non-TTY stdout still falls back to text unless `--json` is passed.
- Rootless tests cover drop fill levels, PNG headers, Kitty/iTerm2 framing, terminal auto-detection, and Unicode snapshots for IPv4 and IPv6 ECMP.

## 0.1.0-alpha.3 — 2026-12-24

Phase 3 dual-stack IPv6 support and the live-updating Blood-motif terminal graph.

- Dual-stack `Ip` model with RFC 5952 IPv6 parse and canonical text across packets, ICMP, the engine, the path graph, reverse DNS, text, JSON, and the live graph.
- `-4` / `--ipv4` and `-6` / `--ipv6`. With neither flag, a literal address selects its family and a hostname uses DNS resolution.
- Paris UDP and ICMPv6 Echo probes over IPv6, including the IPv6 pseudo-header checksum and constant per-flow checksums.
- ICMPv6 Time Exceeded, Destination Unreachable, and Echo Reply parsing. Linux and macOS raw `AF_INET6` sockets deliver the ICMPv6 header without an outer IPv6 header.
- Linux and macOS `AF_INET6`, `IPPROTO_ICMPV6`, `IPV6_UNICAST_HOPS`, and `sockaddr_in6` constants, plus `getnameinfo` for IPv6 reverse DNS.
- On a TTY, the default view is a live-updating layered path graph with Blood-motif color, ECMP branch/merge callouts, silent hops, and routing loops. `--text` / `--plain` keep the hop table. Non-TTY stdout falls back to text unless `--json` is passed.
- `--ascii` and automatic narrow-terminal fallback below 80 columns.
- Rootless tests cover IPv6 parse/format, IPv6 Paris checksum invariance, ICMPv6 quote matching, an IPv6 Fake ECMP diamond, and graph snapshots for Unicode, ASCII, color, narrow, silent, and loop layouts.
- `lab/ecmp-netns-v6.sh` builds a Linux IPv6 ECMP diamond. `scripts/package.sh` writes a host tarball and SHA-256 sidecar.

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
