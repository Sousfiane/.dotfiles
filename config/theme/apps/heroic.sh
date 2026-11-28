#!/usr/bin/env bash
# Heroic: the palette as a custom theme of its own, system-palette.css in its themes folder (the one set in
# Heroic, or ~/.config/heroic/themes), picked in its settings. Heroic reads its theme as its page loads, so if
# it's open the page is reloaded, through its tray icon's menu: no restart, a game or a download goes on.
# Without a tray icon (a setting of Heroic's), it shows the next time it opens.

set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/../lib.sh"

file=$(theme_current)            # the merged theme: theme.json, the fonts picked and the palette
theme=$(<"$file")
status=0

config="$HOME/.config/heroic/config.json"         # its settings, which it keeps in memory while open
store="$HOME/.config/heroic/store/config.json"    # the theme picked, which it reads from the file each time
name=system-palette.css

[[ -f $config && -f $store ]] || exit 0           # not installed, or never opened

# ---------- the theme ----------

# Heroic's colours are CSS variables, some derived from others on :root: those are set again here, where the
# palette is. The class is the file's name, put on the body by Heroic
heroic() {
    theme_header "/*" | sed 's|.\+|& */|'
    jq -r '.colors as $c | "body.system-palette {
    color-scheme: \(if .dark then "dark" else "light" end);

    /* backgrounds */
    --background: \($c.base);
    --background-darker: \($c.base);
    --background-darker-80: \($c.base)cc;
    --background-lighter: \($c.overlay);
    --background-secondary: \($c.overlay);
    --body-background: \($c.base);
    --current-background: \($c.base);
    --gradient-body-background: \($c.base);
    --navbar-background: \($c.surface);
    --navbar-active-background: \($c.overlay);
    --input-background: \($c.overlay);
    --search-bar-background: \($c.surface);
    --search-bar-border: \($c.highlightMed);
    --modal-background: \($c.surface);
    --modal-border: \($c.highlightMed);
    --modal-backdrop: \($c.base)cc;
    --icons-background: \($c.overlay);
    --osk-background: \($c.surface);
    --osk-button-background: \($c.overlay);
    --osk-button-border: \($c.highlightMed);
    --controller-hints-background: transparent;
    --gamecard-title-color: \($c.base)e6;
    --gradient-gamecard: linear-gradient(180deg, transparent 1.8%, \($c.base)e6 45%);
    --titlebar-color: \($c.base);
    --titlebar-symbol-color: \($c.text);
    --divider: \($c.highlightMed);

    /* text */
    --text-default: \($c.text);
    --text-title: \($c.text);
    --text-gametitle: \($c.text);
    --text-secondary: \($c.subtle);
    --text-tertiary: \($c.base);
    --text-quartenary: \($c.muted);
    --text-hover: \($c.rose);
    --text-danger: \($c.love);
    --text-warning: \($c.gold);
    --text-log: \($c.subtle);
    --link-highlight: \($c.iris);
    --navbar-accent: \($c.text);
    --navbar-active: \($c.rose);
    --navbar-inactive: \($c.subtle);

    /* accents */
    --accent: \($c.iris);
    --accent-02: \($c.iris)40;
    --accent-overlay: \($c.rose);
    --primary: \($c.iris);
    --primary-hover: \($c.rose);
    --primary-active: \($c.rose);
    --secondary: \($c.foam);
    --secondary-hover: \($c.rose);
    --brand-primary: \($c.iris);
    --brand-primary-hover: \($c.rose);
    --brand-secondary: \($c.foam);
    --brand-secondary-hover: \($c.rose);
    --brand-text-01: \($c.text);
    --brand-text-02: \($c.subtle);
    --brand-text-03: \($c.foam);
    --brand-text-04: \($c.iris);
    --brand-text-05: \($c.iris);
    --neutral-01: \($c.base);
    --neutral-02: \($c.surface);
    --neutral-03: \($c.overlay);
    --neutral-04: \($c.highlightMed);
    --neutral-05: \($c.muted);
    --neutral-06: \($c.subtle);
    --neutral-07: \($c.text);
    --neutral-08: \($c.text);

    /* buttons and icons */
    --primary-button: \($c.iris);
    --primary-button-hover: \($c.rose);
    --secondary-button: \($c.iris);
    --secondary-button-overlay: \($c.rose);
    --tertiary-button: \($c.gold);
    --tertiary-button-overlay: \($c.rose);
    --success-button: \($c.foam);
    --play-button: \($c.foam);
    --install-button: \($c.iris);
    --install-button-hover: \($c.rose);
    --download-button: \($c.iris);
    --download-button-overlay: \($c.rose);
    --cancel-button: \($c.love);
    --cancel-button-hover: \($c.rose);
    --cancel-button-overlay: \($c.love);
    --stop-button: \($c.love);
    --disabled-button: \($c.highlightMed);
    --disabled-button-overlay: \($c.highlightHigh);
    --button-stroke: \($c.rose);
    --action-icon: \($c.text);
    --action-icon-hover: \($c.rose);
    --action-icon-active: \($c.iris);
    --icon-disabled: \($c.muted);

    /* statuses */
    --success: \($c.foam);
    --success-hover: \($c.pine);
    --warning: \($c.gold);
    --warning-hover: \($c.rose);
    --danger: \($c.love);
    --danger-hover: \($c.rose);
    --error: \($c.love);
    --status-default: \($c.subtle);
    --status-default-hover: \($c.text);
    --status-success: \($c.foam);
    --status-success-hover: \($c.pine);
    --status-warning: \($c.gold);
    --status-warning-hover: \($c.rose);
    --status-danger: \($c.love);
    --status-danger-hover: \($c.rose);
    --status-denied: \($c.love);
    --status-info: \($c.iris);
    --status-info-hover: \($c.rose);
    --anticheat-denied: \($c.love);
    --anticheat-broken: \($c.gold);
    --anticheat-running: \($c.subtle);
    --anticheat-supported: \($c.foam);
    --anticheat-planned: \($c.iris);

    /* the first-start tour, and the letters beside the library */
    --tour-popup-background: \($c.surface);
    --tour-popup-title: \($c.text);
    --tour-popup-skip-color: \($c.subtle);
    --tour-popup-skip-color-hover: \($c.text);
    --tour-bullet-active: \($c.iris);
    --tour-bullet-inactive: \($c.highlightHigh);
    --alphabet-filter-accent-color: \($c.iris);
    --alphabet-filter-accent-hover: \($c.rose);
}

/* a game name over its cover: solid, as the cover showing through leaves little contrast in Dawn */
body.system-palette .gameCard .gameTitle {
    color: \($c.text);
    background: \($c.base);
}"' <<<"$theme"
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
