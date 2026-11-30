#!/usr/bin/env bash
# Brings every app up to date with the theme: theme.json, the fonts picked and the current palette.
# The `theme` command runs this after each change (`theme apply` to run it by hand, after editing theme.json
# or a palette), and steps/system.sh on install (--force).
#
#   apply.sh            the apps the theme, or their script, changed for, or that failed the last time
#   apply.sh --force    every app, changed or not
#
# First the merged theme every app reads, ~/.local/state/theme/current.json (merge.sh): when it can't be
# made (a file that doesn't parse), nothing else happens. An app is left alone when it has this theme already:
# ~/.local/state/theme/applied/<app> is the checksum of what it was last given (the theme, lib.sh, its script, and the
# templates and .py files the script names), written once its script succeeds. Then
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

theme=$(<"$THEME_CURRENT")
applied="$THEME_STATE/applied"
[[ ! -f $applied ]] || rm -f "$applied"        # one for all the apps, as it was before
mkdir -p "$applied"

# the checksum of what the script $1 gives its app
given() {
    local app=$1 name file
    local -a files=("$dir/lib.sh" "$app")
    while read -r name; do
        for file in "$dir/apps/$name" "$dir/apps/templates/$name"; do
            [[ ! -f $file ]] || files+=("$file")
        done
    done < <(grep -oE '[A-Za-z0-9_.-]+\.(tmpl|py)' "$app" | sort -u)
    { printf '%s\n' "$theme" && cat "${files[@]}"; } | sha256sum
}

# all at once, so they change together: none needs another
failed=()
declare -A running stamps
for app in "$dir"/apps/*.sh; do
    name=$(basename "$app" .sh)
    stamp=$(given "$app")
    [[ ${1:-} != --force && -f $applied/$name && $(<"$applied/$name") == "$stamp" ]] && continue
    # none while the app's script runs: a run cut short (a logout) leaves the next one to do it again
    rm -f "$applied/$name"
    timeout --kill-after=5 "${THEME_TIMEOUT:-30}" "$app" 9>&- &    # without the lock: what it starts may outlive this
    running[$!]=$name
    stamps[$name]=$stamp
done
for pid in "${!running[@]}"; do
    wait "$pid"
    code=$?
    name=${running[$pid]}
    if ((code == 0)); then
        printf '%s\n' "${stamps[$name]}" >"$applied/$name.tmp" && mv -f "$applied/$name.tmp" "$applied/$name"
        continue
    fi
    failed+=("$name")
    case $code in
    124 | 137) echo "apply.sh: $name.sh took too long: stopped" >&2 ;;
    *) echo "apply.sh: $name.sh failed" >&2 ;;
    esac
done

if ((${#failed[@]})); then
    names=$(printf '%s, ' "${failed[@]}")
    notify-send -a Theme "Theme not applied everywhere" "Failed: ${names%, }. \`theme apply\` tries again and says why" 2>/dev/null 9>&-
    exit 1
fi
