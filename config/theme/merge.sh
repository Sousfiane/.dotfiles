#!/usr/bin/env bash
# The theme as every app reads it: ~/.local/state/theme/current.json, theme.json with the fonts picked over
# its own and the current palette on top (its colors, name, dark, gtk...), "palette" being that palette's
# file name. The one place that works out which palette is current; the apps only read the result.
#
# apply.sh runs this first on every theme change (the `theme` command runs apply.sh), and an app that finds
# no current.json yet runs it itself.
# Also written as Lua, current.lua, which Hyprland loads (Lua has no JSON of its own).
# Also creates the state files when missing, so they can be watched: the palette's name (theme.json's
# default) and the fonts picked (none).
#
# The file is written only when it changes, in one step (a new file renamed over the old), so an app
# watching it never sees half a file or a change that isn't one. When a file doesn't parse (a typo while
# editing), the last good current.json stays and this fails (exit 1). Exit 3: nothing changed.

set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

out="$THEME_STATE/current.json"
mkdir -p "$THEME_STATE"
[[ -s $THEME_STATE/palette ]] || jq -r '.palette // "rose-pine"' "$THEME_DIR/theme.json" >"$THEME_STATE/palette"
[[ -s $THEME_STATE/fonts.json ]] || echo '{}' >"$THEME_STATE/fonts.json"

# the fonts picked; a file that doesn't parse is ignored
fonts=$(jq -ce 'select(type == "object")' "$THEME_STATE/fonts.json" 2>/dev/null) || fonts='{}'

name=$(theme_palette_name)
merged=$(jq -s --arg name "$name" --argjson fonts "$fonts" '.[0] as $t | .[1] as $p
    | ($t | .font += $fonts) + $p + {palette: $name}' \
    "$THEME_DIR/theme.json" "$THEME_DIR/palettes/$name.json") || {
    echo "merge.sh: theme.json or palettes/$name.json doesn't parse: current.json left as it was" >&2
    exit 1
}

lua="$THEME_STATE/current.lua"
changed=true
[[ -f $out && $(<"$out") == "$merged" ]] && changed=false
$changed || [[ ! -f $lua ]] || exit 3

# the Lua first, so it's there once current.json says the theme changed
jq -r 'def lua:
        if type == "object" then "{" + (to_entries | map("[\(.key | tojson)]=\(.value | lua)") | join(",")) + "}"
        elif type == "array" then "{" + (map(lua) | join(",")) + "}"
        elif . == null then "nil"
        else tojson end;
    "return " + lua' <<<"$merged" >"$lua.tmp"
mv -f "$lua.tmp" "$lua"
$changed || exit 3
printf '%s\n' "$merged" >"$out.tmp"
mv -f "$out.tmp" "$out"
