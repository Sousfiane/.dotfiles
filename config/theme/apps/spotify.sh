#!/usr/bin/env bash
# Spotify takes the theme as it opens (spotify-themed, with spicetify). Open now with another scheme: spicetify writes
# the new one's colours in its folder, and an extension of ours in it (spicetify's Extensions/live-theme.js) shows them.

set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/../lib.sh"

theme_load

if pgrep -x spotify >/dev/null && command -v spicetify >/dev/null; then
    wanted=$(jq -r '.spicetify // ""' "$file" 2>/dev/null)
    scheme=$(awk -F' *= *' '$1=="color_scheme"{print $2; exit}' "$HOME/.config/spicetify/config-xpui.ini" 2>/dev/null)
    if [[ -n $wanted && $scheme != "$wanted" ]]; then
        # when it fails, the scheme as it was: spotify-themed goes by it to tell what's to be applied. Stopped by
        # apply.sh too, for taking too long: spicetify is, and this goes on
        trap : TERM
        if ! { spicetify -q -n config color_scheme "$wanted" && spicetify -q -n refresh; } >/dev/null 2>&1; then
            spicetify -q -n config color_scheme "$scheme" >/dev/null 2>&1
            echo "spotify.sh: spicetify couldn't apply $wanted" >&2
            status=1
        fi
    fi
fi

exit $status
