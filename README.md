# btraceroute

Paris traceroute in Blood. Phase 1 traces a single UDP or ICMP Echo flow, keeps the Paris checksum invariants so per-flow ECMP routers hash every probe of a flow the same way, resolves reverse DNS by default, and prints a per-hop text table.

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
./bin/btraceroute --proto icmp --max-ttl 16 --probes 3 --wait 1000 1.1.1.1
./bin/btraceroute -n --plain 8.8.8.8
```

| Flag | Default | Meaning |
|---|---|---|
| `--proto udp\|icmp` | `udp` | Probe protocol |
| `--first-ttl` | `1` | First TTL |
| `--max-ttl` | `30` | Last TTL |
| `--probes` | `3` | Probes per hop |
| `--wait` | `1000` | Per-probe wait in milliseconds |
| `-n`, `--no-dns` | off | Skip reverse DNS |
| `--text`, `--plain` | text | Phase 1 always writes the text table; `--plain` also disables color |
| `--no-color` | auto | Disable ANSI color |
| `--color` | auto | Force ANSI color |
| `--version` | | Print `0.1.0-alpha.1` |
| `--help` | | Print usage |

Color follows `std.sys.ColorMode`: `--no-color`, `--plain`, a non-empty `NO_COLOR`, or a non-TTY stdout all fall back to plain text. The Blood-motif palette is crimson, scarlet, ember, bone, and ash.

## Example output

```
btraceroute to 127.0.0.1 (127.0.0.1), UDP
hop  host                                      loss    min      avg      max
  1  localhost (127.0.0.1)                       0.0%  0.005ms  0.005ms  0.005ms  dest
```

A hop that never answers prints `*`. Reverse DNS falls back to the dotted IP on failure.

## Layout

- `btrace/` — packet encode/decode, Paris checksums, ICMP quote matching, platform socket constants, live and fake probe I/O, single-flow engine
- `btraceroute/` — CLI, reverse DNS, text renderer

OS differences (`IP_TTL`, `IP_HDRINCL`, `NI_NAMEREQD`, Darwin host-order `ip_len`/`ip_off` under `IP_HDRINCL`) live in `btrace/sys_sock.blood` and are selected with `std.os.target()`.

## License

MIT. See `LICENSE`.
