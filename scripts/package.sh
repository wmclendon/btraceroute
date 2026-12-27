#!/usr/bin/env bash
# Build a host tarball of btraceroute plus a SHA-256 sidecar, then run the packaged program.
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
cd "$ROOT"
OUT=${OUT:-$ROOT/dist}
VERSION=$(awk -F'"' '/^pub const VERSION/ { print $2; exit }' btrace/lib.blood)
if [[ -z $VERSION ]]; then
    echo "cannot read VERSION from btrace/lib.blood" >&2
    exit 1
fi

build=(blood build btraceroute.main -o "$ROOT/bin/btraceroute")
platform=$(uname -sm)
case "$platform" in
    "Darwin arm64") host=macos-arm64 ;;
    "Linux x86_64")
        host=linux-x86_64
        # Static, and for any x86-64 CPU. The defaults need this machine's glibc or newer, and AVX2.
        build+=(--target x86_64-unknown-linux-musl)
        export BLOOD_CPU=generic
        ;;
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
"${build[@]}"
# Not on macOS: strip breaks the code signature, and the system then kills the program.
if [[ $host == linux-* ]]; then
    strip --strip-unneeded "$ROOT/bin/btraceroute"
fi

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

mkdir "$stage/verify"
tar -C "$stage/verify" -xzf "$archive"
bin="$stage/verify/$name/btraceroute"
got=$("$bin" --version)
if [[ $got != "$VERSION" ]]; then
    echo "packaged program reports version $got, but btrace/lib.blood says $VERSION" >&2
    exit 1
fi
"$bin" --help >/dev/null

echo "wrote $archive"
echo "wrote $archive.sha256"
