#!/usr/bin/env bash
# Decodes WSQ files with JNBIS (Java port of NIST NBIS) into reference .raw files.
# Usage: scripts/jnbis-reference.sh OUT_DIR FILE.wsq...
set -euo pipefail

JNBIS_VERSION=2.1.2
JAR="${JNBIS_JAR:-$HOME/.m2/repository/com/github/mhshams/jnbis/$JNBIS_VERSION/jnbis-$JNBIS_VERSION.jar}"

if [[ $# -lt 2 ]]; then
    echo "usage: $0 OUT_DIR FILE.wsq..." >&2
    exit 2
fi
if [[ ! -f "$JAR" ]]; then
    echo "JNBIS jar not found: $JAR" >&2
    echo "Fetch it with: mvn dependency:get -Dartifact=com.github.mhshams:jnbis:$JNBIS_VERSION, or set JNBIS_JAR" >&2
    exit 1
fi

src_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/jnbis" && pwd)"
out_dir="$1"
shift
mkdir -p "$out_dir"

build_dir="$(mktemp -d)"
trap 'rm -rf "$build_dir"' EXIT
javac -d "$build_dir" -cp "$JAR" "$src_dir/Ref.java"
java -cp "$JAR:$build_dir" Ref "$out_dir" "$@"
