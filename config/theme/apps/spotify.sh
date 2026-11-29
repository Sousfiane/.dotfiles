#!/usr/bin/env bash
# Spotify can't change theme while it runs: spotify-themed applies it (spicetify) as Spotify opens. If it's
# open now with another scheme, it's quit and opened again with the new one, where it was (reopen.sh). In
# the background, so nothing here waits.

set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/../lib.sh"

file=$(theme_current)

if pgrep -x spotify >/dev/null; then
    wanted=$(jq -r '.spicetify // ""' "$file" 2>/dev/null)
    scheme=$(awk -F' *= *' '$1=="color_scheme"{print $2; exit}' "$HOME/.config/spicetify/config-xpui.ini" 2>/dev/null)
    if [[ -n $wanted && $scheme != "$wanted" ]]; then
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
