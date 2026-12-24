# btraceroute

Paris traceroute in Blood. Phase 2 sends multiple Paris flows so per-flow ECMP routers can fan out, builds a path DAG, and prints either a merged hop table with a paths breakdown or `--json`.

Pinned toolchain: **Blood 0.0.22**. Supported hosts: **Linux** and **macOS**.

## Build

Install Blood `0.0.22`, then from the workspace root:

```sh
blood test
blood check
blood lint
blood build btraceroute.main -o ./bin/btraceroute
./bin/btraceroute --help
./bin/btraceroute --version
```

`blood test` needs no root and no network. Live traces open raw sockets.

## Privileges

Raw IPv4 sockets need extra privilege.

Linux, either run as root or grant `CAP_NET_RAW` to the binary:

```sh
sudo setcap cap_net_raw+ep ./bin/btraceroute
./bin/btraceroute 1.1.1.1
```

macOS:

```sh
sudo ./bin/btraceroute 1.1.1.1
```

If the process cannot open a raw socket, `btraceroute` prints the platform remedy and exits with status `3`.

## Usage

```sh
./bin/btraceroute <target>
./bin/btraceroute --flows 6 --proto icmp --max-ttl 16 --probes 3 --wait 1000 1.1.1.1
./bin/btraceroute --flows 1 -n --plain 8.8.8.8
./bin/btraceroute --flows 6 --mda --json 1.1.1.1
```

| Flag | Default | Meaning |
|---|---|---|
| `--proto udp\|icmp` | `udp` | Probe protocol |
| `--first-ttl` | `1` | First TTL |
| `--max-ttl` | `30` | Last TTL |
| `--probes` | `3` | Probes per hop |
| `--wait` | `1000` | Per-probe wait in milliseconds |
| `--flows` | `6` | Paris flow count. `--flows 1` keeps single-flow behavior |
| `--mda` | off | Expand flows with the Multipath Detection Algorithm at 95% confidence |
| `-n`, `--no-dns` | off | Skip reverse DNS |
| `--text`, `--plain` | text | Write the merged hop table; `--plain` also disables color |
| `--json` | off | Write machine-readable JSON, including the path graph |
| `--no-color` | auto | Disable ANSI color |
| `--color` | auto | Force ANSI color |
| `--version` | | Print `0.1.0-alpha.2` |
| `--help` | | Print usage |

Each flow keeps a constant Paris identifier: UDP uses a distinct destination port and checksum, ICMP Echo uses a distinct identifier and checksum. Flow 0 keeps the Phase 1 ports (`33435` → `33434`) and ICMP ident `0xb100`.

`--mda` starts from `--flows` and adds flows until every hop satisfies the 95% MDA table (`n=2 → 6`, `n=3 → 11`, `n=4 → 16`, `n=5 → 21`, …), capped at 32 flows.

Color follows `std.sys.ColorMode`: `--no-color`, `--plain`, a non-empty `NO_COLOR`, or a non-TTY stdout all fall back to plain text. The Blood-motif palette is crimson, scarlet, ember, bone, and ash.

## Example output

```
btraceroute to 127.0.0.1 (127.0.0.1), UDP, 6 flows
hop  host                                      loss    min      avg      max
  1  localhost (127.0.0.1)                       0.0%  0.005ms  0.005ms  0.005ms  dest

paths
  Path 1 (flows 0, 1, 2, 3, 4, 5): src -> localhost  0.005ms  loss 0.0%
```

A hop that never answers prints `*`. When several responders appear at one TTL, each address is listed with its flow group. Reverse DNS falls back to the dotted IP on failure.

`--json` emits target, config, merged hops, per-flow traces, and the `PathGraph` (nodes, edges, branches, merges, loops, distinct paths).

## Layout

- `btrace/` — packet encode/decode, Paris checksums, multi-flow identifiers, MDA stopping rule, ICMP quote matching, platform socket constants, live and fake probe I/O, single-flow and multi-flow engines, path DAG
- `btraceroute/` — CLI, reverse DNS, text renderer, JSON renderer
- `lab/ecmp-netns.sh` — Linux network-namespace ECMP diamond used for live multipath checks

OS differences (`IP_TTL`, `IP_HDRINCL`, `NI_NAMEREQD`, Darwin host-order `ip_len`/`ip_off` under `IP_HDRINCL`) live in `btrace/sys_sock.blood` and are selected with `std.os.target()`.

## License

MIT. See `LICENSE`.
