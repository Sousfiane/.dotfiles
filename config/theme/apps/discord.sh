#!/usr/bin/env bash
# Discord (Vesktop): the palette as a theme of its own, ~/.config/vesktop/themes/palette.theme.css, which Vesktop
# reloads by itself. It's enabled in Vesktop's settings when it isn't, only while it's closed: it keeps its
# settings in memory and would save over the change.

set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/../lib.sh"

theme_load

# ---------- Discord (Vesktop) ----------

# Only Discord's own colour variables are set, no class of its: those are renamed every few months, all at once,
# and a theme built on them stops working until it's rewritten. `theme check` says which variables are gone. Set on
# Discord's four appearances, so whichever is picked there doesn't matter; not inside a profile with its own colours
discord() {
    # Vesktop names the theme from this first comment
    printf '/**\n * @name System palette\n * @description The current palette from ~/.config/theme.\n */\n\n'
    theme_header "/*"
    theme_render discord.css.tmpl
}

theme_write "$HOME/.config/vesktop/themes/palette.theme.css" discord || status=1

vesktop="$HOME/.config/vesktop/settings/settings.json"
if [[ -f $vesktop ]] && ! pgrep -x vesktop >/dev/null &&
    ! jq -e '.enabledThemes // [] | index("palette.theme.css")' "$vesktop" >/dev/null 2>&1; then
    # shellcheck disable=SC2015    # the .tmp goes too when it's the mv that fails
    jq '.enabledThemes = ((.enabledThemes // []) + ["palette.theme.css"])' \
        "$vesktop" >"$vesktop.tmp" && mv -f "$vesktop.tmp" "$vesktop" || rm -f "$vesktop.tmp"
fi

exit $status
