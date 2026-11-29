#!/usr/bin/env bash
# Hyprland's Lua (config/hypr): the actions with something to lose, run by plain Lua against a stand-in for Hyprland
# (hypr.lua), in a home of their own: the screens' settings and their trials, the input's, the default apps, and the
# overview's placing of windows, on a small model of the scrolling layout. Skipped without lua.

set -uo pipefail

dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repo="$(cd "$dir/../.." && pwd)"

if ! command -v lua >/dev/null; then
    echo "  skipped: no lua"
    exit 0
fi

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

status=0
while IFS= read -r -d '' file; do
    luac -p "$file" || status=1
done < <(find "$repo/config/hypr" -name '*.lua' -print0)

env -i HOME="$work" PATH="$PATH" XDG_DATA_DIRS="$work/share" lua "$dir/hypr.lua" "$repo/config/hypr" || status=1
exit $status
