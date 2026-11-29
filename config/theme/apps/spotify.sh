#!/usr/bin/env bash
# Spotify takes the theme as it opens (spotify-themed, with spicetify). Open now with another scheme: spicetify writes
# the new one's colours in its folder, and an extension of ours in it (spicetify's Extensions/live-theme.js) shows them.
# Without the extension, or if that fails, it's quit and opened again with the new scheme, where it was (reopen.sh), in
# the background so nothing here waits.

set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/../lib.sh"

file=$(theme_current)

# the new scheme in the Spotify that runs: only if it started with the extension
live() {
    local ext="$HOME/.local/share/spotify-launcher/install/usr/share/spotify/Apps/xpui/extensions/live-theme.js" age
    age=$(ps -o etimes= -p "$(pgrep -o -x spotify)") || return 1
    [[ -f $ext && $(stat -c %Y "$ext") -le $(($(date +%s) - age)) ]] || return 1
    spicetify -q -n config color_scheme "$wanted" >/dev/null 2>&1 && spicetify -q -n refresh >/dev/null 2>&1 && return 0
    # as it was: spotify-themed goes by it to tell what's to be applied
    spicetify -q -n config color_scheme "$scheme" >/dev/null 2>&1
    return 1
}

if pgrep -x spotify >/dev/null; then
    wanted=$(jq -r '.spicetify // ""' "$file" 2>/dev/null)
    scheme=$(awk -F' *= *' '$1=="color_scheme"{print $2; exit}' "$HOME/.config/spicetify/config-xpui.ini" 2>/dev/null)
    if [[ -n $wanted && $scheme != "$wanted" ]] && ! live; then
        theme_detach bash -c '
            "$1" save spotify
            # asked to quit (MPRIS): killed, it crashes on the way out and leaves a core dump. Killed only
            # when it does not answer or is still there after 5 s, for good 5 s later
            busctl --user call org.mpris.MediaPlayer2.spotify /org/mpris/MediaPlayer2 org.mpris.MediaPlayer2 Quit ||
                pkill -x spotify
            for _ in $(seq 25); do pgrep -x spotify >/dev/null || break; sleep 0.2; done
            pkill -x spotify
            for _ in $(seq 25); do pgrep -x spotify >/dev/null || break; sleep 0.2; done
            pkill -KILL -x spotify && sleep 1
            exec "$1" start spotify "uwsm-app -- $HOME/.local/bin/spotify-themed"' _ "$(dirname "${BASH_SOURCE[0]}")/../reopen.sh" >/dev/null 2>&1
    fi
fi

exit 0
