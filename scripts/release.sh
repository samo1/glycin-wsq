#!/usr/bin/env bash
# Prepares release VERSION: bumps Cargo.toml, Cargo.lock and the spec (with a %changelog
# entry listing the commits since the last tag), runs the tests, commits, tags vVERSION and
# creates the vendored crates tarball. With --push, also pushes main and the tag and
# publishes the GitHub release, which makes Packit build it in COPR.
# Used by .github/workflows/release.yml; works locally too (needs gh for --push).
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
NAME=glycin-wsq
SPEC="$ROOT/$NAME.spec"

usage() { echo "Usage: $0 VERSION [--push]   (VERSION like 0.2.0, without the v)"; }

version=
push=false
while [[ $# -gt 0 ]]; do
    case "$1" in
        --push) push=true ;;
        -h | --help) usage; exit 0 ;;
        -*) usage >&2; exit 2 ;;
        *) [[ -z $version ]] || { usage >&2; exit 2; }; version="$1" ;;
    esac
    shift
done
[[ -n $version ]] || { usage >&2; exit 2; }

die() { echo "Error: $*" >&2; exit 1; }

cd "$ROOT"

# Checks before changing anything.
[[ $version =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || die "version must look like 1.2.3, got '$version'"
[[ $(git branch --show-current) == main ]] || die "releases are made from main"
[[ -z $(git status --porcelain) ]] || die "the working tree has uncommitted changes"
tag="v$version"
git rev-parse -q --verify "refs/tags/$tag" >/dev/null && die "tag $tag already exists"
if $push; then
    git fetch -q origin main --tags
    [[ $(git rev-parse HEAD) == $(git rev-parse origin/main) ]] || die "main is not the same as origin/main"
    git ls-remote --exit-code --tags origin "refs/tags/$tag" >/dev/null && die "tag $tag already exists on origin"
fi
current="$(sed -n 's/^Version: *//p' "$SPEC")"
[[ $(printf '%s\n%s\n' "$current" "$version" | sort -V | tail -n1) == "$version" && $current != "$version" ]] ||
    die "new version $version must be higher than the current $current"

# Packager line in %changelog: RELEASE_PACKAGER, else the git identity.
packager="${RELEASE_PACKAGER:-$(git config user.name) <$(git config user.email)>}"

# Changelog entry: commit subjects since the last tag, without merges and release commits.
last_tag="$(git describe --tags --abbrev=0 --match 'v*' 2>/dev/null || true)"
changes="$(mktemp)"
trap 'rm -f "$changes"' EXIT
git log --no-merges --format='- %s' ${last_tag:+"$last_tag..HEAD"} | grep -v '^- Release [0-9]' >"$changes" || true
[[ -s $changes ]] || echo "- Release $version" >"$changes"

echo "Releasing $version (previous: ${last_tag:-none}). Changelog:"
cat "$changes"

# Version bump. Only the glycin-wsq entry in Cargo.lock may change.
sed -i "0,/^version = \".*\"/s//version = \"$version\"/" Cargo.toml
cargo update --quiet --offline -p "$NAME" 2>/dev/null || cargo update --quiet -p "$NAME"
[[ $(git diff --numstat Cargo.lock) == $'1\t1\tCargo.lock' ]] ||
    die "Cargo.lock changed more than the glycin-wsq version; check 'git diff Cargo.lock'"
rpmdev-bumpspec -n "$version" -f "$changes" -u "$packager" "$SPEC"

cargo test --quiet --locked

git commit --quiet -am "Release $version"
git tag -a "$tag" -m "$NAME $version"
"$ROOT/scripts/make-vendor-tarball.sh"
tarball="$ROOT/target/rpm-sources/$NAME-$version-vendor.tar.xz"

if ! $push; then
    echo "Created commit and tag $tag locally. To publish:"
    echo "  git push origin main $tag"
    echo "  gh release create $tag $tarball --title '$NAME $version' --notes-file <notes>"
    exit 0
fi

git push --quiet --atomic origin main "$tag"
{
    echo "Changes:"
    echo
    cat "$changes"
    echo
    echo "Fedora: \`sudo dnf copr enable samo64/glycin-wsq && sudo dnf install glycin-wsq\`"
    echo "(COPR builds start automatically and take a few minutes.)"
    echo
    echo "\`$NAME-$version-vendor.tar.xz\` contains the vendored Rust crates for offline RPM builds (Source1 in \`$NAME.spec\`)."
} >"$changes.notes"
gh release create "$tag" "$tarball" --title "$NAME $version" --notes-file "$changes.notes"
rm -f "$changes.notes"
