#!/usr/bin/env bash
# Creates glycin-wsq-<version>-vendor.tar.xz with all crates from Cargo.lock, for offline
# RPM builds (Source1 in glycin-wsq.spec). With --srpm-sources, also creates the
# source tarball (Source0) from the working tree (tracked and untracked files that git
# doesn't ignore), for local test builds before committing.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
NAME=glycin-wsq
OUT="$ROOT/target/rpm-sources"
srpm_sources=false

while [[ $# -gt 0 ]]; do
    case "$1" in
        --srpm-sources) srpm_sources=true ;;
        --out) OUT="${2:?--out needs a directory}"; shift ;;
        -h | --help) echo "Usage: $0 [--srpm-sources] [--out DIR]"; exit 0 ;;
        *) echo "Usage: $0 [--srpm-sources] [--out DIR]" >&2; exit 2 ;;
    esac
    shift
done

version="$(sed -n 's/^Version: *//p' "$ROOT/$NAME.spec")"
cargo_version="$(cargo metadata --format-version 1 --no-deps --manifest-path "$ROOT/Cargo.toml" |
    python3 -c 'import json, sys; print(json.load(sys.stdin)["packages"][0]["version"])')"
if [[ $version != "$cargo_version" ]]; then
    echo "Error: spec Version ($version) differs from Cargo.toml version ($cargo_version)" >&2
    exit 1
fi

mkdir -p "$OUT"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

# The tarball unpacks to vendor/ inside the source tree (%autosetup -a1).
cargo vendor --quiet --locked --versioned-dirs --manifest-path "$ROOT/Cargo.toml" "$work/vendor" >/dev/null
tar -C "$work" --sort=name --owner=0 --group=0 --numeric-owner --mtime=@0 \
    -cJf "$OUT/$NAME-$version-vendor.tar.xz" vendor
echo "Created $OUT/$NAME-$version-vendor.tar.xz"

if $srpm_sources; then
    git -C "$ROOT" ls-files -z --cached --others --exclude-standard |
        tar -C "$ROOT" --null -T - --transform "s|^|$NAME-$version/|" \
            --sort=name --owner=0 --group=0 --numeric-owner -czf "$OUT/$NAME-$version.tar.gz"
    echo "Created $OUT/$NAME-$version.tar.gz (from the working tree)"
fi
