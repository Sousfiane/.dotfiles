#!/usr/bin/env bash
# session-guard (local/bin), on a private D-Bus with a fake logind (guard.py): the delay before sleep, pausing, locking, the
# idle inhibitors. Nothing sleeps or locks: lock.sh, hyprctl and qs are stand-ins that note the call.

set -uo pipefail

dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repo="$(cd "$dir/../.." && pwd)"

if ! command -v dbus-run-session >/dev/null || ! python3 -c 'import dbus, gi' 2>/dev/null; then
    echo "  skipped: no dbus-run-session, python-dbus or python-gobject"
    exit 0
fi

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/bin" "$work/run" "$work/home/.config/quickshell/scripts"

cat >"$work/bin/hyprctl" <<SH
#!/bin/sh
if [ "\$1" = locked ]; then
    [ -e "$work/locked" ] && echo true || echo false
else
    echo "hyprctl \$*" >>"$work/calls"
fi
SH
printf '#!/bin/sh\necho lock.sh >>"%s/calls"\n' "$work" >"$work/home/.config/quickshell/scripts/lock.sh"
cat >"$work/bin/qs" <<SH
#!/bin/sh
if [ "\$*" = "ipc call lock isShown" ]; then
    [ -e "$work/drawn" ] && echo true || echo false
else
    echo "qs \$*" >>"$work/calls"
fi
SH
chmod +x "$work/bin/hyprctl" "$work/bin/qs" "$work/home/.config/quickshell/scripts/lock.sh"

# its system bus is the private one too
# shellcheck disable=SC2016    # expanded by the inner shell
env -i HOME="$work/home" PATH="$work/bin:/usr/bin" LANG=C.UTF-8 XDG_RUNTIME_DIR="$work/run" PYTHONDONTWRITEBYTECODE=1 \
    timeout 60 dbus-run-session -- sh -c 'DBUS_SYSTEM_BUS_ADDRESS=$DBUS_SESSION_BUS_ADDRESS exec "$@"' sh \
    python3 "$dir/guard.py" "$repo/local/bin/session-guard" "$work"
