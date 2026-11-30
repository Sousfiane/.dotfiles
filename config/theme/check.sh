#!/usr/bin/env bash
# What the theme relies on in the apps, and an update can take away without any app failing: a theme, an icon set or
# a colour scheme renamed, a CSS variable no longer read, our script in Zen out of date. `theme check` runs it.
# It changes nothing. An app that isn't installed is skipped.
#
# Exit 1 when something is gone, 0 otherwise.

set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

work=$(mktemp -d) || exit 1
trap 'rm -rf "$work"' EXIT
status=0

part() { printf '\033[1m%s\033[0m\n' "$1"; }
ok() { printf '  ok    %s\n' "$1"; }
skip() { printf '  --    %s\n' "$1"; }
gone() {
    printf '  \033[31mGONE\033[0m  %s\n' "$1"
    status=1
}
# exists <what> <path...>: one of the paths is there
exists() {
    local what=$1 path
    shift
    for path in "$@"; do
        [[ -e $path ]] && { ok "$what"; return; }
    done
    gone "$what: not in ${1%/*}"
}
# the CSS variables a template sets
variables() {
    grep -oE '^[[:space:]]+--[A-Za-z0-9-]+' "$THEME_DIR/apps/templates/$1" | tr -d ' ' | sort -u
}

palettes=("$THEME_DIR"/palettes/*.json)
file=$(theme_current)

part Palettes
for palette in "${palettes[@]}"; do
    name=$(basename "$palette" .json)
    # merged apart, as switching to it would
    mkdir -p "$work/state"
    rm -f "$work/state"/current.*
    echo "$name" >"$work/state/palette"
    if problem=$(THEME_STATE="$work/state" "$THEME_DIR/merge.sh" 2>&1); then
        ok "$name"
    else
        gone "$name: $problem"
    fi
done

part Fonts
families=$(fc-list : family | tr ',' '\n')
for key in ui mono app; do
    font=$(jq -r --arg k "$key" '.font[$k]' "$file")
    if grep -qxF -- "$font" <<<"$families"; then ok "$key: $font"; else gone "$key: $font isn't installed"; fi
done

part GTK
for palette in "${palettes[@]}"; do
    gtk=$(jq -r .gtk "$palette")
    exists "$gtk" "/usr/share/themes/$gtk/gtk-4.0/gtk.css"
done
icons=$(jq -r .icons "$file")
exists "$icons" "/usr/share/icons/$icons" "$HOME/.local/share/icons/$icons"
exists "Nautilus's extension" "$HOME/.local/share/nautilus-python/extensions/live_theme.py"

part Qt
exists "qt6ct" /usr/lib/qt6/plugins/platformthemes/libqt6ct.so
exists "Darkly" /usr/lib/qt6/plugins/styles/darkly6.so /usr/lib/qt6/plugins/styles/*arkly*

part Shell
if command -v vivid >/dev/null; then
    known=$(vivid themes)
    while read -r name; do
        if grep -qxF -- "$name" <<<"$known"; then ok "vivid: $name"; else gone "vivid: no theme $name"; fi
    done < <(jq -r '.vivid // empty' "${palettes[@]}")
else
    skip "vivid isn't installed"
fi

part Spotify
if command -v spicetify >/dev/null; then
    ini="$HOME/.config/spicetify/Themes/Ziro/color.ini"
    while read -r name; do
        if grep -qF -- "[$name]" "$ini" 2>/dev/null; then ok "scheme $name"; else gone "Ziro has no scheme $name"; fi
    done < <(jq -r '.spicetify // empty' "${palettes[@]}")
    exists "its extension" "$HOME/.config/spicetify/Extensions/live-theme.js"
else
    skip "spicetify isn't installed"
fi

part Discord
discord=https://discord.com
if [[ ! -d $HOME/.config/vesktop ]]; then
    skip "Vesktop isn't installed"
else
    # every style sheet its page names: the variables are set in a few of them, under names that change
    mkdir -p "$work/discord"
    curl -sfL --max-time 15 "$discord/app" 2>/dev/null | grep -oE '/assets/[A-Za-z0-9._-]+\.css' | sort -u >"$work/discord.list"
    if [[ ! -s $work/discord.list ]]; then
        skip "Discord's page couldn't be fetched, or names no style sheet (offline?)"
    elif ! sed "s|.*|url = \"$discord&\"|" "$work/discord.list" |
        curl -sfZ --parallel-max 12 --max-time 60 --remote-name-all --output-dir "$work/discord" -K - 2>/dev/null; then
        skip "Discord's style sheets couldn't all be fetched (offline?)"
    else
        # set, not read: some are only read from its scripts
        cat "$work/discord"/*.css | grep -oE -e '--[A-Za-z0-9-]+:' | tr -d : | sort -u >"$work/set"
        missing=$(variables discord.css.tmpl | grep -vxFf "$work/set")
        if [[ -z $missing ]]; then ok "CSS variables"; else gone "Discord no longer has: $(tr '\n' ' ' <<<"$missing")"; fi
    fi
fi

part Heroic
asar=/opt/Heroic/resources/app.asar
if [[ -f $asar ]]; then
    missing=$(variables heroic.css.tmpl | while read -r v; do grep -qaF -e "$v" "$asar" || echo "$v"; done)
    if [[ -z $missing ]]; then ok "CSS variables"; else gone "Heroic no longer has: $(tr '\n' ' ' <<<"$missing")"; fi
else
    skip "Heroic isn't in /opt/Heroic"
fi

part Zen
zen=/opt/zen-browser-bin
if [[ ! -x $zen/zen-bin ]]; then
    skip "Zen isn't in $zen"
elif ! command -v unzip >/dev/null; then
    skip "unzip is missing, to look into Zen with"
else
    # its own style sheets and scripts. unzip warns about Firefox's way of packing them (exit 1 or 2), and unpacks them
    for jar in omni.ja browser/omni.ja; do
        unzip -qqo "$zen/$jar" '*.css' '*.mjs' '*.js' -d "$work/${jar%%/*}" 2>/dev/null
    done
    if [[ -z $(find "$work" -name zen-theme.css -print -quit) ]]; then
        gone "Zen's files couldn't be unpacked: nothing in it checked"
    else
        # every variable read in its style sheets (not the developer tools', nor the new tab page's) or named in its scripts
        grep -rhoE --include='*.css' --exclude-dir=devtools --exclude-dir=newtab 'var\(\s*--[A-Za-z0-9-]+' "$work" |
            grep -oE -e '--[A-Za-z0-9-]+' | sort -u >"$work/read"
        grep -rhoE --include='*.mjs' --include='*.js' --exclude-dir=devtools --exclude-dir=newtab -e '--[A-Za-z0-9-]+' "$work" |
            sort -u >>"$work/read"
        missing=$(variables zen-chrome.css.tmpl | grep -vxFf "$work/read")
        if [[ -z $missing ]]; then ok "CSS variables"; else gone "Zen no longer reads: $(tr '\n' ' ' <<<"$missing")"; fi

        for name in zen.view.window.scheme zen.theme.accent-color layout.css.prefers-color-scheme.content-override \
            browser.display.background_color.dark ExtensionStorageSync.sys.mjs browser-delayed-startup-finished; do
            if grep -rqF --include='*.mjs' --include='*.js' -e "$name" "$work" || grep -qaF -e "$name" "$zen/libxul.so"; then ok "$name"; else gone "$name: nothing in Zen names it"; fi
        done
    fi
    if [[ ! -e $zen/live-theme.js ]]; then
        skip "our script isn't in it (install.sh zen)"
    else
        from="${DOTFILES:-$HOME/.dotfiles}/install/zen"
        if cmp -s "$from/live-theme.js" "$zen/live-theme.js" && cmp -s "$from/live-theme-prefs.js" "$zen/defaults/pref/live-theme.js"; then
            ok "our script"
        else
            gone "our script isn't the repo's: run install.sh zen"
        fi
    fi
fi

part "Dark Reader"
xpi=$(find "$HOME/.config/zen" "$HOME/.zen" -name addon@darkreader.org.xpi -print -quit 2>/dev/null)
if [[ -z $xpi ]]; then
    skip "not in Zen"
else
    unzip -p "$xpi" config/color-schemes.drconf >"$work/schemes" 2>/dev/null
    for palette in "${palettes[@]}"; do
        scheme=$(jq -r '.darkreader // empty' "$palette")
        [[ -n $scheme ]] || continue
        # the scheme's block, its name alone on a line: "DARK" or "LIGHT", then the two colours
        if awk -v RS='=+\n' -v name="$scheme" '$0 ~ "(^|\n)" name "\n"' "$work/schemes" | tr -d '\n' | tr '[:upper:]' '[:lower:]' |
            grep -qF "$(jq -r '"\(if .dark then "dark" else "light" end)background: \(.colors.base)text: \(.colors.text)" | ascii_downcase' "$palette")"; then
            ok "$(basename "$palette" .json): $scheme"
        else
            gone "$(basename "$palette" .json): Dark Reader's $scheme hasn't these colours, or isn't there"
        fi
    done
fi

exit $status
