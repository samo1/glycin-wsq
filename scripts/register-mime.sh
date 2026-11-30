#!/usr/bin/env bash
# Registers the image/x-wsq MIME type unless another package already defines it. See README, step 5.
set -euo pipefail

MIME_TYPE=image/x-wsq
PACKAGE_NAME=glycin-wsq.xml
DESKTOP_FILE=org.gnome.Loupe.desktop
SOURCE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/data/image-x-wsq.xml"

usage() {
    cat <<EOF
Usage: $0 [--system | --prefix DIR] [--set-default] [--uninstall]

  (default)      install for the current user into \${XDG_DATA_HOME:-~/.local/share}/mime
  --system       install system-wide into /usr/local/share/mime (needs root)
  --prefix DIR   install into DIR/share/mime
  --set-default  make Loupe the default application for $MIME_TYPE (per user only)
  --uninstall    remove what this script installed
EOF
}

mode=do_install
scope=user
prefix=
set_default=false
while [[ $# -gt 0 ]]; do
    case "$1" in
        --system) scope=system; prefix=/usr/local ;;
        --prefix) scope=system; prefix="${2:?--prefix needs a directory}"; shift ;;
        --set-default) set_default=true ;;
        --uninstall) mode=do_uninstall ;;
        -h | --help) usage; exit 0 ;;
        *) usage >&2; exit 2 ;;
    esac
    shift
done

if [[ $scope == user ]]; then
    mime_dir="${XDG_DATA_HOME:-$HOME/.local/share}/mime"
else
    mime_dir="$prefix/share/mime"
fi
target="$mime_dir/packages/$PACKAGE_NAME"

# All MIME directories in lookup order, as shared-mime-info defines them.
mime_dirs() {
    local dir
    echo "${XDG_DATA_HOME:-$HOME/.local/share}/mime"
    IFS=: read -ra dirs <<<"${XDG_DATA_DIRS:-/usr/local/share:/usr/share}"
    for dir in "${dirs[@]}"; do
        [[ -n $dir ]] && echo "${dir%/}/mime"
    done
}

# Package files other than ours that define the type or an alias for it.
other_definitions() {
    local dir file
    while read -r dir; do
        for file in "$dir"/packages/*.xml; do
            [[ -f $file ]] || continue
            [[ $(basename "$file") == "$PACKAGE_NAME" ]] && continue
            grep -qE "type=\"$MIME_TYPE\"" "$file" && echo "$file"
        done
    done < <(mime_dirs)
    return 0
}

# Copies of our own package file outside the target directory.
other_copies() {
    local dir
    while read -r dir; do
        [[ $dir/packages/$PACKAGE_NAME -ef $target ]] && continue
        [[ -f $dir/packages/$PACKAGE_NAME ]] && echo "$dir/packages/$PACKAGE_NAME"
    done < <(mime_dirs)
    return 0
}

check_writable() {
    local dir="$mime_dir"
    while [[ ! -e $dir ]]; do dir="$(dirname "$dir")"; done
    if [[ ! -w $dir ]]; then
        echo "Error: $dir is not writable; run as root (sudo $0 ...)" >&2
        exit 1
    fi
}

update_database() {
    update-mime-database "$mime_dir"
}

detected_type() {
    local sample
    sample="$(mktemp --suffix=.wsq)"
    printf '\xff\xa0\xff\xa8' >"$sample"
    gio info -a standard::content-type "$sample" | sed -n 's/^ *standard::content-type: //p'
    rm -f "$sample"
}

mimeapps_list() {
    echo "${XDG_CONFIG_HOME:-$HOME/.config}/mimeapps.list"
}

set_default_app() {
    if [[ $scope != user ]]; then
        echo "--set-default only applies to per-user installs, skipping" >&2
        return
    fi
    mkdir -p "$(dirname "$(mimeapps_list)")"
    xdg-mime default "$DESKTOP_FILE" "$MIME_TYPE"
    local current
    current="$(xdg-mime query default "$MIME_TYPE")"
    if [[ $current != "$DESKTOP_FILE" ]]; then
        echo "Error: default application for $MIME_TYPE is '$current', expected $DESKTOP_FILE" >&2
        exit 1
    fi
    echo "Default application for $MIME_TYPE: $current"
}

unset_default_app() {
    local list
    list="$(mimeapps_list)"
    [[ $scope == user && -f $list ]] || return 0
    if grep -qxE "$MIME_TYPE=$DESKTOP_FILE;?" "$list"; then
        sed -i -E "\\|^$MIME_TYPE=$DESKTOP_FILE;?\$|d" "$list"
        echo "Removed default application for $MIME_TYPE from $list"
    fi
}

do_install() {
    local others copies
    others="$(other_definitions)"
    copies="$(other_copies)"
    if [[ -n $others ]]; then
        echo "$MIME_TYPE is already defined by:"
        sed 's/^/  /' <<<"$others"
        if [[ -f $target ]]; then
            echo "Our definition is no longer needed; remove it with: $0 --uninstall${prefix:+ --prefix $prefix}"
        else
            echo "Nothing to do."
        fi
    elif [[ -f $target ]] && cmp -s "$SOURCE" "$target"; then
        echo "$MIME_TYPE is already registered by $target"
    elif [[ -n $copies ]]; then
        echo "$MIME_TYPE is already registered by:"
        sed 's/^/  /' <<<"$copies"
        echo "Nothing to do."
    else
        check_writable
        mkdir -p "$mime_dir/packages"
        cp "$SOURCE" "$target"
        update_database
        echo "Registered $MIME_TYPE in $target"
    fi

    $set_default && set_default_app

    if [[ $scope == user ]]; then
        local detected
        detected="$(detected_type)"
        if [[ $detected != "$MIME_TYPE" ]]; then
            echo "Error: a WSQ file is detected as '$detected', expected $MIME_TYPE" >&2
            exit 1
        fi
        echo "Verified: WSQ files are detected as $MIME_TYPE"
    fi
}

do_uninstall() {
    unset_default_app
    if [[ -f $target ]]; then
        check_writable
        rm "$target"
        update_database
        echo "Removed $target"
    else
        echo "$MIME_TYPE is not registered by this script in $mime_dir"
    fi
}

"$mode"
