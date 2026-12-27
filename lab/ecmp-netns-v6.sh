#!/usr/bin/env bash
# Linux network-namespace IPv6 ECMP diamond for btraceroute --flows -6.
# Topology:
#   src -- r1 -- r2a -- dst
#            \- r2b -/
# r1 hashes on L4 (fib_multipath_hash_policy=1) across two next-hops.
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
BIN=${BIN:-$ROOT/bin/btraceroute}
NS_SRC=bt6-src
NS_R1=bt6-r1
NS_R2A=bt6-r2a
NS_R2B=bt6-r2b
NS_DST=bt6-dst

need_root() {
    if [[ ${EUID} -ne 0 ]]; then
        echo "lab/ecmp-netns-v6.sh needs root: sudo $0" >&2
        exit 1
    fi
}

cleanup() {
    ip netns del "$NS_SRC" 2>/dev/null || true
    ip netns del "$NS_R1" 2>/dev/null || true
    ip netns del "$NS_R2A" 2>/dev/null || true
    ip netns del "$NS_R2B" 2>/dev/null || true
    ip netns del "$NS_DST" 2>/dev/null || true
}

veth() {
    local a=$1 b=$2 nsa=$3 nsb=$4
    ip link add "$a" type veth peer name "$b"
    ip link set "$a" netns "$nsa"
    ip link set "$b" netns "$nsb"
}

addr_up() {
    local ns=$1 dev=$2 cidr=$3
    ip netns exec "$ns" ip addr add "$cidr" dev "$dev"
    ip netns exec "$ns" ip link set "$dev" up
}

forward() {
    local ns=$1
    ip netns exec "$ns" sysctl -qw net.ipv6.conf.all.forwarding=1
    ip netns exec "$ns" sysctl -qw net.ipv6.conf.all.accept_ra=0
}

need_root
if [[ ! -x $BIN ]]; then
    echo "missing $BIN; run blood build btraceroute.main -o ./bin/btraceroute" >&2
    exit 1
fi

trap cleanup EXIT
cleanup

ip netns add "$NS_SRC"
ip netns add "$NS_R1"
ip netns add "$NS_R2A"
ip netns add "$NS_R2B"
ip netns add "$NS_DST"

for ns in "$NS_SRC" "$NS_R1" "$NS_R2A" "$NS_R2B" "$NS_DST"; do
    ip netns exec "$ns" ip link set lo up
    ip netns exec "$ns" sysctl -qw net.ipv6.conf.all.disable_ipv6=0
    ip netns exec "$ns" sysctl -qw net.ipv6.conf.all.accept_dad=0
    ip netns exec "$ns" sysctl -qw net.ipv6.conf.default.accept_dad=0
done

veth src0 r1src "$NS_SRC" "$NS_R1"
veth r1a r2a0 "$NS_R1" "$NS_R2A"
veth r1b r2b0 "$NS_R1" "$NS_R2B"
veth r2ad dsta "$NS_R2A" "$NS_DST"
veth r2bd dstb "$NS_R2B" "$NS_DST"

addr_up "$NS_SRC" src0 fd00:1::2/64
addr_up "$NS_R1" r1src fd00:1::1/64
addr_up "$NS_R1" r1a fd00:2::1/64
addr_up "$NS_R1" r1b fd00:3::1/64
addr_up "$NS_R2A" r2a0 fd00:2::2/64
addr_up "$NS_R2A" r2ad fd00:4::1/64
addr_up "$NS_R2B" r2b0 fd00:3::2/64
addr_up "$NS_R2B" r2bd fd00:5::1/64
addr_up "$NS_DST" dsta fd00:4::2/64
addr_up "$NS_DST" dstb fd00:5::2/64
ip netns exec "$NS_DST" ip addr add fd00:9::1/128 dev lo

forward "$NS_R1"
forward "$NS_R2A"
forward "$NS_R2B"
forward "$NS_DST"
ip netns exec "$NS_R1" sysctl -qw net.ipv6.fib_multipath_hash_policy=1
ip netns exec "$NS_R1" sysctl -qw net.ipv4.fib_multipath_hash_policy=1 || true

ip netns exec "$NS_SRC" ip -6 route add default via fd00:1::1
ip netns exec "$NS_R1" ip -6 route add fd00:9::1/128 nexthop via fd00:2::2 nexthop via fd00:3::2
ip netns exec "$NS_R1" ip -6 route add fd00:4::/64 via fd00:2::2
ip netns exec "$NS_R1" ip -6 route add fd00:5::/64 via fd00:3::2
ip netns exec "$NS_R2A" ip -6 route add fd00:9::1/128 via fd00:4::2
ip netns exec "$NS_R2A" ip -6 route add fd00:1::/64 via fd00:2::1
ip netns exec "$NS_R2B" ip -6 route add fd00:9::1/128 via fd00:5::2
ip netns exec "$NS_R2B" ip -6 route add fd00:1::/64 via fd00:3::1
ip netns exec "$NS_DST" ip -6 route add fd00:1::/64 via fd00:4::1
ip netns exec "$NS_DST" ip -6 route add fd00:2::/64 via fd00:4::1
ip netns exec "$NS_DST" ip -6 route add fd00:3::/64 via fd00:5::1
sleep 2

echo "=== r1 routes ==="
ip netns exec "$NS_R1" ip -6 route
echo "=== ping dest from src ==="
ip netns exec "$NS_SRC" ping -6 -c 2 -W 1 fd00:9::1
echo "=== btraceroute -6 --flows 6 ==="
ip netns exec "$NS_SRC" "$BIN" -6 --flows 6 --probes 3 --wait 500 --max-ttl 8 -n --plain fd00:9::1
echo "=== btraceroute -6 --flows 6 --json ==="
ip netns exec "$NS_SRC" "$BIN" -6 --flows 6 --probes 3 --wait 500 --max-ttl 8 -n --json fd00:9::1
echo "=== btraceroute -6 --proto tcp --flows 6 ==="
ip netns exec "$NS_SRC" "$BIN" -6 --proto tcp -p 80 --flows 6 --probes 3 --wait 500 --max-ttl 8 -n --plain fd00:9::1
# Six flows can all hash onto one next-hop by chance. Sixteen practically never do.
echo "=== both ECMP branches are found ==="
ip netns exec "$NS_SRC" "$BIN" -6 --flows 16 --probes 1 --wait 500 --max-ttl 8 -n --json fd00:9::1 |
    jq -e '.reached and (.graph.branches | length > 0) and (.graph.merges | length > 0)
        and ([.graph.nodes[].hostname] | contains(["fd00:2::2", "fd00:3::2", "fd00:9::1"]))'
echo "=== live graph ==="
ip netns exec "$NS_SRC" python3 "$ROOT/lab/live-smoke.py" "$BIN" fd00:9::1
