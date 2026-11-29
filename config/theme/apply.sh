#!/usr/bin/env bash
# Brings every app up to date with the theme: theme.json, the fonts picked and the current palette.
# The `theme` command runs this after each change (`theme apply` to run it by hand, after editing theme.json
# or a palette), and steps/system.sh on install (--force).
#
#   apply.sh            only when the theme changed, or didn't reach every app the last time
#   apply.sh --force    every app, changed or not
#
# First the merged theme every app reads, ~/.local/state/theme/current.json (merge.sh): when it can't be
# made (a file that doesn't parse), or is the one every app has (~/.local/state/theme/applied, a copy of it written
# once they all do), nothing else happens. Then
# each app's own script in apps/, side by side, which does all that app needs and nothing else: writes the files
# it can only read in its own format, then reloads it. Zen, Spotify and Nautilus, which only read them as they
# start, follow through a script of ours in each; without it they take the theme the next time they open:
#
#   discord    its palette over rin's Rosé Pine theme; Vesktop reloads it by itself
#   gtk        theme, colour scheme, font and icons (gsettings), GTK 4's gtk.css; Nautilus follows (its extension)
#   heroic     its own custom theme, picked in its settings; its page reloads (a game goes on)
#   hyprland   hyprtoolkit's file; Hyprland reloads
#   kitty      reloads (it reads the theme itself)
#   qt         qt6ct's files and kdeglobals; open apps follow
#   spotify    spicetify's scheme; follows (its extension)
#   tmux       sources its config (it reads the theme itself)
#   zen        its userChrome.css, userContent.css, user.js and Dark Reader's colours; follows (install.sh zen)
#
# Quickshell, Neovim and zsh follow current.json by themselves. A new app is a new script in apps/.
#
# An app that fails, or is stopped for taking too long (a later change waits for this one), is told in a
# notification: its script says why. Not running, or not installed, isn't failing.

dir="$(dirname "${BASH_SOURCE[0]}")"
source "$dir/lib.sh"

# one run at a time: quick changes (font size presses in the picker) each start one. A run that waited finds
# its theme already applied and stops there
mkdir -p "$THEME_STATE"
exec 9>"$THEME_STATE/apply.lock"
flock 9

"$dir/merge.sh"
[[ $? == [03] ]] || exit 1

# none while the apps run: a run cut short (a logout) leaves the next one to do it again
applied="$THEME_STATE/applied"
theme=$(<"$THEME_CURRENT")
[[ ${1:-} != --force && -f $applied && $(<"$applied") == "$theme" ]] && exit 0
rm -f "$applied"

# all at once, so they change together: none needs another
failed=()
declare -A running
for app in "$dir"/apps/*.sh; do
    timeout --kill-after=5 "${THEME_TIMEOUT:-30}" "$app" 9>&- &    # without the lock: what it starts may outlive this
    running[$!]=${app##*/}
done
for pid in "${!running[@]}"; do
    wait "$pid"
    code=$?
    ((code)) || continue
    failed+=("$(basename "${running[$pid]}" .sh)")
    case $code in
    124 | 137) echo "apply.sh: ${running[$pid]} took too long: stopped" >&2 ;;
    *) echo "apply.sh: ${running[$pid]} failed" >&2 ;;
    esac
done

if ((${#failed[@]})); then
    names=$(printf '%s, ' "${failed[@]}")
    notify-send -a Theme "Theme not applied everywhere" "Failed: ${names%, }. \`theme apply\` tries again and says why" 2>/dev/null 9>&-
    exit 1
fi

printf '%s\n' "$theme" >"$applied.tmp" && mv -f "$applied.tmp" "$applied"
