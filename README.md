# btraceroute

Paris traceroute in Blood. Dual-stack IPv4 and IPv6, multi-flow ECMP discovery, UDP, ICMP Echo, and TCP SYN probes, a path DAG, and a live Blood-motif visualization. Ghostty, Kitty, and WezTerm get inline PNG blood-drop graphs with a moving artery pulse; older terminals fall back to a rich Unicode graph. `--text` / `--plain` keep the merged hop table, and `--json` writes the same document for both families. `--snapshot` writes PNG or SVG, and `--export-gif` writes a looping blood-drop animation.

Pinned toolchain: **Blood 0.0.22**. Supported hosts: **Linux** and **macOS**.

## Build

Install Blood `0.0.22`, then from the workspace root:

```sh
blood test --all-reaching
blood check
blood lint
blood build btraceroute.main -o ./bin/btraceroute
./bin/btraceroute --help
./bin/btraceroute --version
```

`blood test` needs no root and no network. Live traces open raw sockets.

Package a host tarball and SHA-256 sidecar:

```sh
scripts/package.sh
```

## Privileges

Raw IPv4 and IPv6 sockets need extra privilege.

Linux, either run as root or grant `CAP_NET_RAW` to the binary:

```sh
sudo setcap cap_net_raw+ep ./bin/btraceroute
./bin/btraceroute 1.1.1.1
./bin/btraceroute -6 ::1
```

macOS:

```sh
sudo ./bin/btraceroute 1.1.1.1
sudo ./bin/btraceroute -6 ::1
```

If the process cannot open a raw socket, `btraceroute` prints the platform remedy and exits with status `3`.

## Usage

```sh
./bin/btraceroute <target>
./bin/btraceroute -6 ::1
./bin/btraceroute --flows 6 --proto icmp --max-ttl 16 --probes 3 --wait 1000 1.1.1.1
./bin/btraceroute --proto tcp -p 80 --text -n 127.0.0.1
./bin/btraceroute --proto tcp -6 -p 80 --text -n ::1
./bin/btraceroute --flows 1 -n --plain 8.8.8.8
./bin/btraceroute --flows 6 --mda --json 1.1.1.1
./bin/btraceroute --ascii --flows 6 2001:db8::1
./bin/btraceroute --graphics kitty 1.1.1.1
./bin/btraceroute --snapshot trace.png -n 1.1.1.1
./bin/btraceroute --snapshot trace.svg --text -n 1.1.1.1
./bin/btraceroute --export-gif trace.gif --gif-speed 1.0 --text -n 1.1.1.1
```

| Flag | Default | Meaning |
|---|---|---|
| `--proto udp\|icmp\|tcp` | `udp` | Probe protocol |
| `-p`, `--port` | `33434` UDP, `80` TCP | Destination port. Ignored for ICMP Echo |
| `--first-ttl` | `1` | First TTL |
| `--max-ttl` | `30` | Last TTL |
| `--probes` | `3` | Probes per hop |
| `--wait` | `1000` | Per-probe wait in milliseconds |
| `--flows` | `6` | Paris flow count. `--flows 1` keeps single-flow behavior |
| `--mda` | off | Expand flows with the Multipath Detection Algorithm at 95% confidence |
| `-4`, `--ipv4` | auto | Force IPv4 |
| `-6`, `--ipv6` | auto | Force IPv6 |
| `-n`, `--no-dns` | off | Skip reverse DNS |
| `--text` | off | Write the per-hop text table |
| `--plain` | off | Write the unstyled text table |
| `--json` | off | Write machine-readable JSON, including the path graph |
| `--ascii` | off | Draw the live graph with ASCII `+`, `-`, and `\|` |
| `--graphics` | `auto` | Inline graphics: `auto`, `kitty`, `iterm2`, `unicode`, or `ascii` |
| `--snapshot` | off | Write the blood-drop graph to `FILE` (`.svg` selects SVG, otherwise PNG) |
| `--export-gif` | off | Write a looping animated blood-drop GIF to `FILE.gif` |
| `--gif-speed` | `1.0` | GIF playback speed. `2.0` is twice as fast; must be `> 0` |
| `--no-pulse` | off | Hide the moving artery pulse in live redraws and GIF frames |
| `--no-color` | auto | Disable ANSI color |
| `--color` | auto | Force ANSI color |
| `--version` | | Print `0.1.0-alpha.6` |
| `--help` | | Print usage |

When neither `-4` nor `-6` is passed, a literal address selects its family and a hostname uses the first matching `std.sys.Dns.resolve` result.

Each flow keeps a constant Paris identifier: UDP uses a distinct destination port and checksum, ICMP Echo uses a distinct identifier and checksum, and TCP SYN uses a distinct source port with a constant destination port. Flow 0 keeps the Phase 1 ports (`33435` → `33434`) and ICMP ident `0xb100`. TCP flow 0 uses `33435` → `80` unless `-p` / `--port` is set. IPv6 Paris probes adjust payload bytes so the UDP or ICMPv6 checksum stays constant across TTL. TCP checksums are recomputed per probe because the sequence number carries `(flow, ttl, probe)`.

TCP intermediate hops still answer with ICMP or ICMPv6 Time Exceeded quoting the first 8 TCP bytes. The destination answers with SYN-ACK (open port) or RST / RST-ACK (closed port). ICMP Destination Unreachable remains a terminal reply. The raw SYN bypasses the host TCP state machine, so a SYN-ACK to the unbound source port makes the kernel emit an RST and clears the half-open connection on the target. `btraceroute` ignores its own outbound SYNs, those kernel RSTs, and unrelated TCP traffic.

`--mda` starts from `--flows` and adds flows until every hop satisfies the 95% MDA table (`n=2 → 6`, `n=3 → 11`, `n=4 → 16`, `n=5 → 21`, …), capped at 32 flows.

On a TTY, the default view is the live-updating path graph. `--graphics auto` uses the Kitty graphics protocol when `TERM_PROGRAM` is `ghostty` or `WezTerm`, when `GHOSTTY_RESOURCES_DIR` or `KITTY_WINDOW_ID` is set, or when `TERM` contains `kitty` or `ghostty`. Inside `tmux`, auto mode stays on the Unicode fallback unless `--graphics kitty` is passed. `TERM_PROGRAM=iTerm.app` selects the iTerm2 inline image protocol. Terminal.app, plain SSH, and other terminals use the rich Unicode graph: fill-level gauges `● ◕ ◑ ◔ ○` and rounded connectors with latency and loss. `--text` and `--plain` write the hop table. Piped or redirected stdout falls back to the text table unless `--json` is passed. Terminals narrower than 80 columns switch the live graph to ASCII and clip long host labels.

`--snapshot FILE` writes the anti-aliased blood-drop graph in any mode, including non-TTY runs. A `.svg` suffix writes a standalone SVG; any other suffix writes PNG. Each node is a teardrop whose crimson fill is `1 - loss`: 0% loss is a full drop, 50% is half-filled, and 100% or a silent `*` hop is an empty outline. Edges are curved arteries labeled with latency and loss.

In live mode, each active artery carries a glowing pulse bead that slides from parent to child while probes are in flight. `--no-pulse` turns the bead off. The completed frame is drawn without the bead. `--export-gif FILE.gif` records the same blood-drop canvas as hops appear, including off-screen `--text` / `--json` runs, and writes a looping GIF89a. `--gif-speed` scales frame delays.

Color follows `std.sys.ColorMode`: `--no-color`, `--plain`, a non-empty `NO_COLOR`, `TERM=dumb`, or a non-TTY stdout all fall back to plain output. `--color` forces the Blood-motif palette: crimson, scarlet, ember, bone, and ash.

## Example output

Inline blood-drop graph for an IPv4 ECMP diamond, including a 50%-loss hop and a 100%-loss silent hop:

![IPv4 ECMP diamond with a 100%-loss silent hop](docs/images/ecmp-ipv4-blood-drops.png)

The same layout on IPv6, with reverse DNS hostnames beside the addresses:

![IPv6 ECMP diamond with reverse DNS](docs/images/ecmp-ipv6-blood-drops.png)

Text table (`--text` or non-TTY):

```
btraceroute to ::1 (::1), UDP, 1 flow
hop  host                                      loss    min      avg      max
  1  ::1                                                 0.0%  0.003ms  0.003ms  0.003ms  dest

paths
  Path 1 (flows 0): src -> ::1  0.003ms  loss 0.0%
```

Live Unicode graph for an IPv4 ECMP diamond:

```
btraceroute diamond.test
  │ ● src                                                       0.0%  healthy
   │  1.000ms · 0.0%
 1 │ ● 10.0.0.1                                          1.000ms  0.0%  healthy  [f 0,1]
    branch [f 0] [f 1]
   ┬───┬  1.000ms · 0.0%
 2 │ ● 10.0.1.1                                          2.000ms  0.0%  healthy  [f 0]
   ├
 2 │ ● 10.0.2.1                                          2.000ms  0.0%  healthy  [f 1]
   ┴──
 3 │ ● 10.0.3.1                                          1.000ms  0.0%  healthy  [f 0,1]
   │
 4 │ ● 10.0.4.1                                          1.000ms  0.0%  dest
merge 10.0.3.1
legend: ● 0%  ◕ 1-25%  ◑ 26-60%  ◔ 61-99%  ○ 100%  healthy  degraded  lossy  silent *  loop  dest
```

The same diamond on IPv6 keeps the long addresses aligned:

```
btraceroute v6.diamond
  │ src                                                       0.0%  healthy
   │
 1 │ 2001:db8:1::1                                     1.000ms  0.0%  healthy  [f 0,1]
    branch [f 0] [f 1]
   ┬───┬
 2 │ 2001:db8:2::1                                     2.000ms  0.0%  healthy  [f 0]
   ├
 2 │ 2001:db8:3::1                                     2.000ms  0.0%  healthy  [f 1]
   ┴──
 3 │ 2001:db8:9::1                                     1.000ms  0.0%  dest
merge 2001:db8:9::1
legend: healthy  degraded  lossy  silent *  loop  dest
```

`--ascii` / plain fallback:

```
btraceroute ascii.test
  | src                                           0.0%  healthy
   |
 1 | 10.0.0.1                              1.000ms  0.0%  healthy  [f 0]
   |
 2 | 10.0.4.1                              1.000ms  0.0%  dest
legend: healthy  degraded  lossy  silent *  loop  dest  ascii
```

A hop that never answers prints `*`. When several responders appear at one TTL, each address is listed with its flow group. Reverse DNS falls back to the canonical IP text on failure. IPv6 addresses use RFC 5952 formatting.

`--json` emits target, config, merged hops, per-flow traces, and the `PathGraph` (nodes, edges, branches, merges, loops, distinct paths). Address fields in hop and graph objects are tagged `V4` / `V6` values; `target`, `target_ip`, and `src` stay canonical text.

## Layout

- `btrace/` — dual-stack packet encode/decode, Paris checksums, multi-flow identifiers, MDA stopping rule, ICMP/ICMPv6 quote matching, TCP SYN encode and reply matching, platform socket constants, live and fake probe I/O, single-flow and multi-flow engines, path DAG
- `btraceroute/` — CLI, reverse DNS, text renderer, JSON renderer, Unicode graph renderer, pixel blood-drop renderer, SVG snapshot renderer, animated GIF encoder, Kitty/iTerm2 transport, live TTY redraw
- `lab/ecmp-netns.sh` — Linux network-namespace IPv4 ECMP diamond
- `lab/ecmp-netns-v6.sh` — Linux network-namespace IPv6 ECMP diamond
- `scripts/package.sh` — host tarball and SHA-256 sidecar
- `docs/images/` — rendered ECMP blood-drop examples

OS differences (`IP_TTL` / `IPV6_UNICAST_HOPS`, `IP_HDRINCL`, `AF_INET6`, `sockaddr_in6`, Darwin host-order `ip_len`/`ip_off` under `IP_HDRINCL`) live in `btrace/sys_sock.blood` and are selected with `std.os.target()`.

## License

MIT. See `LICENSE`.
