#!/usr/bin/env bash
# Removes what install.sh installed; takes the same --system / --prefix options.
exec "$(dirname "${BASH_SOURCE[0]}")/install.sh" --uninstall "$@"
