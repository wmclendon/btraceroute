#!/usr/bin/env bash
# Build a host tarball of btraceroute plus a SHA-256 sidecar.
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
VERSION=${VERSION:-0.1.0-alpha.7}
OUT=${OUT:-$ROOT/dist}

platform=$(uname -sm)
case "$platform" in
    "Darwin arm64") host=macos-arm64 ;;
    "Linux x86_64") host=linux-x86_64 ;;
    "Linux aarch64") host=linux-arm64 ;;
    *)
        echo "no package target for $platform" >&2
        exit 1
        ;;
esac

if ! command -v blood >/dev/null 2>&1; then
    echo "blood is required on PATH" >&2
    exit 1
fi

mkdir -p "$OUT" "$ROOT/bin"
blood build btraceroute.main -o "$ROOT/bin/btraceroute"

stage=$(mktemp -d "$OUT/stage.XXXXXX")
trap 'rm -rf "$stage"' EXIT
name="btraceroute-$VERSION-$host"
mkdir -p "$stage/$name"
cp "$ROOT/bin/btraceroute" "$stage/$name/btraceroute"
cp "$ROOT/README.md" "$ROOT/CHANGELOG.md" "$ROOT/LICENSE" "$stage/$name/"
chmod 755 "$stage/$name/btraceroute"

archive="$OUT/$name.tar.gz"
tar -C "$stage" -czf "$archive" "$name"
(
    cd "$OUT"
    if command -v sha256sum >/dev/null 2>&1; then
        sha256sum "$name.tar.gz" > "$name.tar.gz.sha256"
    else
        shasum -a 256 "$name.tar.gz" > "$name.tar.gz.sha256"
    fi
)

echo "wrote $archive"
echo "wrote $archive.sha256"
