#!/bin/bash
# Run a command in the VMPal macOS VM, inside a mirror of this checkout synced just before it.
# The VM's one-time setup is in docs/vm.md.
set -euo pipefail

VM="${TINYCAST_VM:-macOS VM 1}"
MIRROR="Developer/tinycast-host"

if [ $# -eq 0 ]; then
    echo "Usage: ./Scripts/vm-run.sh <command> [<arg>...]" >&2
    exit 2
fi

# Excluding build/ also keeps --delete away from the VM's own DerivedData.
vmpal exec "$VM" -- /usr/bin/rsync -a --delete --exclude /.git/ --exclude /build/ \
    "/Volumes/My Shared Files/tinycast-host/" "$MIRROR/"
exec vmpal exec "$VM" --cwd "$MIRROR" -- /bin/zsh -lc 'exec "$@"' zsh "$@"
