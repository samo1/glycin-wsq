#!/usr/bin/env bash
# Builds and installs the glycin WSQ loader, its config and the MIME type. See README, step 7.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
NAME=glycin-wsq
LOADER_DIR="glycin-loaders/2+"
MIME_TYPE=image/x-wsq

usage() {
    cat <<EOF
Usage: $0 [--system | --prefix DIR] [--set-default] [--no-build] [--uninstall]

  (default)      install for the current user (~/.local)
  --system       install system-wide into /usr/local (run with sudo)
  --prefix DIR   install into DIR (libexec/ and share/ below it)
  --set-default  make Loupe the default application for $MIME_TYPE (per user only)
  --no-build     use the existing target/release/$NAME
  --uninstall    remove everything this script installed
EOF
}

mode=do_install
scope=user
prefix=
build=true
mime_args=()
while [[ $# -gt 0 ]]; do
    case "$1" in
        --system) scope=system; prefix=/usr/local ;;
        --prefix) scope=system; prefix="${2:?--prefix needs a directory}"; shift ;;
        --set-default) mime_args+=(--set-default) ;;
        --no-build) build=false ;;
        --uninstall) mode=do_uninstall ;;
        -h | --help) usage; exit 0 ;;
        *) usage >&2; exit 2 ;;
    esac
    shift
done

if [[ $scope == user ]]; then
    bin_dir="$HOME/.local/libexec/$LOADER_DIR"
    conf_dir="${XDG_DATA_HOME:-$HOME/.local/share}/$LOADER_DIR/conf.d"
    apps_dir="${XDG_DATA_HOME:-$HOME/.local/share}/applications"
else
    bin_dir="$prefix/libexec/$LOADER_DIR"
    conf_dir="$prefix/share/$LOADER_DIR/conf.d"
    apps_dir="$prefix/share/applications"
    mime_args+=(--prefix "$prefix")
fi
binary="$bin_dir/$NAME"
conf="$conf_dir/$NAME.conf"
desktop="$apps_dir/$NAME-loupe.desktop"
built="$ROOT/target/release/$NAME"

check_writable() {
    local dir
    for dir in "$@"; do
        while [[ ! -e $dir ]]; do dir="$(dirname "$dir")"; done
        if [[ ! -w $dir ]]; then
            echo "Error: $dir is not writable; run with sudo" >&2
            exit 1
        fi
    done
}

build_loader() {
    local cargo=(cargo build --release --locked --manifest-path "$ROOT/Cargo.toml")
    if [[ $EUID -ne 0 ]]; then
        "${cargo[@]}"
    elif [[ -n ${SUDO_USER:-} ]]; then
        sudo -u "$SUDO_USER" -H "${cargo[@]}"
    elif [[ ! -x $built ]]; then
        echo "Error: running as root without SUDO_USER; build first as a normal user (cargo build --release) and pass --no-build" >&2
        exit 1
    fi
}

# Refreshes the desktop file MIME cache, but only where one already exists:
# GLib reads desktop files directly, and a new cache would have to be kept current.
update_desktop_cache() {
    if [[ -f $apps_dir/mimeinfo.cache ]] && command -v update-desktop-database >/dev/null; then
        update-desktop-database "$apps_dir" || true
    fi
}

# Other glycin configs that also register a loader for the type; the first one found wins.
other_loaders() {
    local dirs dir file
    IFS=: read -ra dirs <<<"${XDG_DATA_HOME:-$HOME/.local/share}:${XDG_DATA_DIRS:-/usr/local/share:/usr/share}"
    for dir in "${dirs[@]}"; do
        for file in "${dir%/}/$LOADER_DIR"/conf.d/*.conf; do
            [[ -f $file && ! $file -ef $conf ]] || continue
            grep -qF "[loader:$MIME_TYPE]" "$file" && echo "$file"
        done
    done
    return 0
}

do_install() {
    check_writable "$bin_dir" "$conf_dir" "$apps_dir"
    $build && build_loader
    if [[ ! -x $built ]]; then
        echo "Error: $built not found; run without --no-build" >&2
        exit 1
    fi

    install -Dm755 "$built" "$binary"
    mkdir -p "$conf_dir"
    sed "s|@EXEC@|$binary|" "$ROOT/data/$NAME.conf.in" >"$conf.tmp"
    chmod 644 "$conf.tmp"
    mv "$conf.tmp" "$conf"
    echo "Installed $binary"
    echo "Installed $conf"

    # Lets file managers open WSQ files with Loupe (its own desktop file lacks image/x-wsq).
    install -Dm644 "$ROOT/data/$NAME-loupe.desktop" "$desktop"
    update_desktop_cache
    echo "Installed $desktop"

    local others
    others="$(other_loaders)"
    if [[ -n $others ]]; then
        echo "Warning: other glycin configs also register a loader for $MIME_TYPE (the first in lookup order wins):"
        sed 's/^/  /' <<<"$others"
    fi

    "$ROOT/scripts/register-mime.sh" "${mime_args[@]}"
    echo "Done. Restart Loupe (and other glycin apps) to pick up the loader."
}

do_uninstall() {
    check_writable "$bin_dir" "$conf_dir" "$apps_dir"
    local file
    for file in "$binary" "$conf" "$desktop"; do
        if [[ -e $file ]]; then
            rm "$file"
            echo "Removed $file"
        fi
    done
    local dir
    for dir in "$bin_dir" "$(dirname "$bin_dir")" "$conf_dir" "$(dirname "$conf_dir")" "$(dirname "$(dirname "$conf_dir")")"; do
        [[ -d $dir ]] && rmdir --ignore-fail-on-non-empty "$dir"
    done
    update_desktop_cache
    "$ROOT/scripts/register-mime.sh" "${mime_args[@]}" --uninstall
}

"$mode"
