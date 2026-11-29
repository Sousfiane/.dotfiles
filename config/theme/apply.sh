#!/usr/bin/env bash
# Brings every app up to date with the theme: theme.json, the fonts picked and the current palette.
# The `theme` command runs this after each change (`theme apply` to run it by hand, after editing theme.json
# or a palette), and steps/system.sh on install (--force).
#
#   apply.sh            only when the theme changed
#   apply.sh --force    every app, changed or not
#
# First the merged theme every app reads, ~/.local/state/theme/current.json (merge.sh): when it can't be
# made (a file that doesn't parse), or didn't change (a file saved as it was), nothing else happens. Then
# each app's own script in apps/, side by side, which does
# all that app needs and nothing else: writes the files it can only read in its own format, then reloads
# it, or restarts it where it was when it only reads them as it starts (reopen.sh: Zen, Nautilus or Spotify
# without our script in them):
#
#   discord    its palette over rin's Rosé Pine theme; Vesktop reloads it by itself
#   gtk        theme, colour scheme, font and icons (gsettings), GTK 4's gtk.css; Nautilus follows (its extension)
#   heroic     its own custom theme, picked in its settings; its page reloads (a game goes on)
#   hyprland   hyprtoolkit's file; Hyprland reloads
#   kitty      reloads (it reads the theme itself)
#   qt         qt6ct's files and kdeglobals; open apps follow
#   spotify    spicetify's scheme; follows (its extension)
#   tmux       sources its config (it reads the theme itself)
#   zen        its userChrome.css, userContent.css, user.js and Dark Reader's colours; follows (install.sh zen), or
#              restarts
#
# Quickshell, Neovim and zsh follow current.json by themselves. A new app is a new script in apps/.

dir="$(dirname "${BASH_SOURCE[0]}")"

# one run at a time: quick changes (font size presses in the picker) each start one. A run that waited finds
# current.json already up to date and stops at merge.sh
mkdir -p "$HOME/.local/state/theme"
exec 9>"$HOME/.local/state/theme/apply.lock"
flock 9

"$dir/merge.sh"
case $? in
0) ;;
3) [[ ${1:-} == --force ]] || exit 0 ;;
*) exit 1 ;;
esac

# all at once, so they change together: none needs another
status=0
declare -A running
for app in "$dir"/apps/*.sh; do
    "$app" 9>&- &                # without the lock: what it starts may outlive this
    running[$!]=${app##*/}
done
for pid in "${!running[@]}"; do
    if ! wait "$pid"; then
        echo "apply.sh: ${running[$pid]} failed" >&2
        status=1
    fi
done
exit $status
