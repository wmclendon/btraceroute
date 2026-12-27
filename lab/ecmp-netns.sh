#!/usr/bin/env bash
# Linux network-namespace ECMP diamond for btraceroute --flows.
# Topology:
#   src -- r1 -- r2a -- dst
#            \- r2b -/
# r1 hashes on L4 (fib_multipath_hash_policy=1) across two next-hops.
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
BIN=${BIN:-$ROOT/bin/btraceroute}
NS_SRC=bt-src
NS_R1=bt-r1
NS_R2A=bt-r2a
NS_R2B=bt-r2b
NS_DST=bt-dst

need_root() {
    if [[ ${EUID} -ne 0 ]]; then
        echo "lab/ecmp-netns.sh needs root: sudo $0" >&2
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
    ip netns exec "$ns" sysctl -qw net.ipv4.ip_forward=1
    ip netns exec "$ns" sysctl -qw net.ipv4.conf.all.rp_filter=0
    ip netns exec "$ns" sysctl -qw net.ipv4.conf.default.rp_filter=0
}

icmp_unlimit() {
    local ns=$1
    ip netns exec "$ns" sysctl -qw net.ipv4.icmp_ratelimit=0
    ip netns exec "$ns" sysctl -qw net.ipv4.icmp_msgs_per_sec=10000
    ip netns exec "$ns" sysctl -qw net.ipv4.icmp_msgs_burst=10000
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
    icmp_unlimit "$ns"
done

veth src0 r1src "$NS_SRC" "$NS_R1"
veth r1a r2a0 "$NS_R1" "$NS_R2A"
veth r1b r2b0 "$NS_R1" "$NS_R2B"
veth r2ad dsta "$NS_R2A" "$NS_DST"
veth r2bd dstb "$NS_R2B" "$NS_DST"

addr_up "$NS_SRC" src0 10.1.0.2/24
addr_up "$NS_R1" r1src 10.1.0.1/24
addr_up "$NS_R1" r1a 10.2.0.1/24
addr_up "$NS_R1" r1b 10.3.0.1/24
addr_up "$NS_R2A" r2a0 10.2.0.2/24
addr_up "$NS_R2A" r2ad 10.4.0.1/24
addr_up "$NS_R2B" r2b0 10.3.0.2/24
addr_up "$NS_R2B" r2bd 10.5.0.1/24
addr_up "$NS_DST" dsta 10.4.0.2/24
addr_up "$NS_DST" dstb 10.5.0.2/24
ip netns exec "$NS_DST" ip addr add 10.9.0.1/32 dev lo

forward "$NS_R1"
forward "$NS_R2A"
forward "$NS_R2B"
forward "$NS_DST"
ip netns exec "$NS_R1" sysctl -qw net.ipv4.fib_multipath_hash_policy=1

ip netns exec "$NS_SRC" ip route add default via 10.1.0.1
ip netns exec "$NS_R1" ip route add 10.9.0.1/32 nexthop via 10.2.0.2 nexthop via 10.3.0.2
ip netns exec "$NS_R1" ip route add 10.4.0.0/24 via 10.2.0.2
ip netns exec "$NS_R1" ip route add 10.5.0.0/24 via 10.3.0.2
ip netns exec "$NS_R2A" ip route add 10.9.0.1/32 via 10.4.0.2
ip netns exec "$NS_R2A" ip route add 10.1.0.0/24 via 10.2.0.1
ip netns exec "$NS_R2B" ip route add 10.9.0.1/32 via 10.5.0.2
ip netns exec "$NS_R2B" ip route add 10.1.0.0/24 via 10.3.0.1
ip netns exec "$NS_DST" ip route add 10.1.0.0/24 via 10.4.0.1
ip netns exec "$NS_DST" ip route add 10.2.0.0/24 via 10.4.0.1
ip netns exec "$NS_DST" ip route add 10.3.0.0/24 via 10.5.0.1

echo "=== r1 routes ==="
ip netns exec "$NS_R1" ip route
echo "=== ping dest from src ==="
ip netns exec "$NS_SRC" ping -c 2 -W 1 10.9.0.1
echo "=== btraceroute --flows 6 ==="
ip netns exec "$NS_SRC" "$BIN" --flows 6 --probes 3 --wait 500 --max-ttl 8 -n --plain 10.9.0.1
echo "=== btraceroute --flows 6 --json ==="
ip netns exec "$NS_SRC" "$BIN" --flows 6 --probes 3 --wait 500 --max-ttl 8 -n --json 10.9.0.1
echo "=== btraceroute --proto tcp --flows 6 ==="
ip netns exec "$NS_SRC" "$BIN" --proto tcp -p 80 --flows 6 --probes 3 --wait 500 --max-ttl 8 -n --plain 10.9.0.1
# Six flows can all hash onto one next-hop by chance. Sixteen practically never do.
echo "=== both ECMP branches are found ==="
ip netns exec "$NS_SRC" "$BIN" --flows 16 --probes 1 --wait 500 --max-ttl 8 -n --json 10.9.0.1 |
    jq -e '.reached and (.graph.branches | length > 0) and (.graph.merges | length > 0)
        and ([.graph.nodes[].hostname] | contains(["10.2.0.2", "10.3.0.2", "10.9.0.1"]))'
echo "=== live graph ==="
ip netns exec "$NS_SRC" python3 "$ROOT/lab/live-smoke.py" "$BIN" 10.9.0.1
