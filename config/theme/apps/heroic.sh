#!/usr/bin/env bash
# Heroic: the palette as a custom theme of its own, system-palette.css in its themes folder (the one set in
# Heroic, or ~/.config/heroic/themes), picked in its settings. Heroic reads its theme as its page loads, so if
# it's open the page is reloaded, through its tray icon's menu: no restart, a game or a download goes on.
# Without a tray icon (a setting of Heroic's), it shows the next time it opens.

set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/../lib.sh"

theme_load

config="$HOME/.config/heroic/config.json"         # its settings, which it keeps in memory while open
store="$HOME/.config/heroic/store/config.json"    # the theme picked, which it reads from the file each time
name=system-palette.css

[[ -f $config && -f $store ]] || exit 0           # not installed, or never opened

# ---------- the theme ----------

# Heroic's colours are CSS variables, some derived from others on :root: those are set again here, where the
# palette is. One that Heroic already derives from another set here is left out. The class is the file's
# name, put on the body by Heroic
heroic() {
    theme_header "/*"
    theme_render heroic.css.tmpl
}

running() {
    pgrep -x heroic >/dev/null
}

# a JSON file of Heroic's with a jq filter applied, in one step
edit() {
    local path=$1 tmp="$1.tmp"
    shift
    if jq --tab "$@" "$path" >"$tmp" && [[ -s $tmp ]]; then
        chmod --reference="$path" "$tmp"
        mv -f "$tmp" "$path"
    else
        rm -f "$tmp"
        return 1
    fi
}

# the themes folder: Heroic's own setting, or one set for it, only while it's closed (it would save over it)
themes=$(jq -r '.defaultSettings.customThemesPath // empty' "$config" 2>/dev/null)
if [[ -z $themes ]]; then
    themes="$HOME/.config/heroic/themes"
    if ! running; then
        edit "$config" --arg p "$themes" '.defaultSettings.customThemesPath = $p' || status=1
    fi
fi

state() {
    cat "$themes/$name" 2>/dev/null | md5sum
    jq -r '.theme // empty' "$store" 2>/dev/null
}
before=$(state)

theme_write "$themes/$name" heroic || exit 1

# picked, once Heroic knows the folder
if [[ $(jq -r '.defaultSettings.customThemesPath // empty' "$config" 2>/dev/null) == "$themes" &&
    $(jq -r '.theme // empty' "$store" 2>/dev/null) != "$name" ]]; then
    edit "$store" --arg n "$name" '.theme = $n' || status=1
fi

# ---------- reload ----------

# its tray icon's menu (dbusmenu), where Reload is found by its shortcut, the same in every language
reload() {
    local item bus path id menu entry
    while read -r item; do
        bus=${item%%/*} path=/${item#*/}
        id=$(busctl --user --json=short get-property "$bus" "$path" org.kde.StatusNotifierItem Id 2>/dev/null | jq -r '.data')
        [[ $id == heroic_status_icon* ]] || continue
        menu=$(busctl --user --json=short get-property "$bus" "$path" org.kde.StatusNotifierItem Menu 2>/dev/null | jq -r '.data')
        entry=$(busctl --user --json=short call "$bus" "$menu" com.canonical.dbusmenu GetLayout iias -- 0 -1 0 2>/dev/null |
            jq -r 'first(.. | arrays | select((.[1] | type) == "object" and .[1].shortcut.data == [["Control", "r"]]) | .[0])')
        [[ -n $entry ]] || continue
        busctl --user call "$bus" "$menu" com.canonical.dbusmenu Event isvu -- "$entry" clicked s "" 0 >/dev/null 2>&1
        return
    done < <(busctl --user --json=short get-property org.kde.StatusNotifierWatcher /StatusNotifierWatcher \
        org.kde.StatusNotifierWatcher RegisteredStatusNotifierItems 2>/dev/null | jq -r '.data[]')
}

if running && [[ $(state) != "$before" ]]; then
    reload
fi

exit $status
