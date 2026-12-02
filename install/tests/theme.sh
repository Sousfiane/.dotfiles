#!/usr/bin/env bash
# The theme's scripts (config/theme): each runs for every palette in a home of its own, once as they are now
# and once as they were at a commit, and what they wrote must be the same. A difference is printed: a mistake in
# a refactor, or what you meant to change.
#
#   theme.sh            against HEAD
#   theme.sh <commit>   against that one (HEAD~3, main...)
#
# Also fails, whatever the commit, when a script fails, or leaves a {{name}} or a null in a file, or when merge.py
# takes a palette or a theme.json that lacks something, or touches the last good theme then, or when apply.py
# doesn't try a failed app again (that one alone), or waits for one that hangs, or misses a template that changed.
#
# The scripts see nothing of the session (no environment, no D-Bus, no Hyprland), and the programs they would
# reload, restart or ask are stand-ins that only note the call, so the calls are compared too.

set -uo pipefail

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
ref=${1:-HEAD}

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
home="$work/home"        # the same path for both, since some files hold it

mkdir "$work/bin" "$work/before" "$work/now"
for program in pgrep pkill killall hyprctl busctl gdbus dbus-send systemd-run systemctl setsid gsettings \
    dconf notify-send nautilus tmux kitty kitten qs uwsm-app zen-browser spotify spicetify; do
    cat >"$work/bin/$program" <<EOF
#!/bin/sh
echo "$program \$*" >>"$home/calls"
exit 1
EOF
    chmod +x "$work/bin/$program"
done
sed -i 's/^exit 1$/exit 0/' "$work/bin/gsettings"        # no "not running" for it: a 1 is a failure

git -C "$repo" archive "$ref" config/theme >"$work/before.tar" || exit 1
tar -xf "$work/before.tar" -C "$work/before"
mkdir -p "$work/now/config"
cp -a "$repo/config/theme" "$work/now/config/theme"

sandboxed() {
    env -i HOME="$home" PATH="$work/bin:$PATH" LANG=C.UTF-8 "$@"
}

# what the scripts of `before` or `now` write, per palette, in <which>.out
run() {
    local which=$1 palette entry app
    for palette in "$work/$which"/config/theme/palettes/*.json; do
        palette=$(basename "$palette" .json)
        rm -rf "$home"

        # linked as the links step does, and a home where every app is installed
        mkdir -p "$home/.config/theme" "$home/.local/state/theme" "$home/.config/heroic/store" \
            "$home/.config/zen/profile" "$home/.config/vesktop/settings"
        for entry in "$work/$which"/config/theme/*; do
            ln -s "$entry" "$home/.config/theme/"
        done
        echo "$palette" >"$home/.local/state/theme/palette"
        echo '{"defaultSettings":{}}' >"$home/.config/heroic/config.json"
        echo '{}' >"$home/.config/heroic/store/config.json"
        echo '{}' >"$home/.config/vesktop/settings/settings.json"
        printf '[Profile0]\nPath=profile\n' >"$home/.config/zen/profiles.ini"
        : >"$home/.config/zen/profile/prefs.js"

        sandboxed "$home/.config/theme/merge.py" >"$home/merge.log" 2>&1 ||
            echo "merge.py: exit $?" >>"$home/failed"
        for app in "$home"/.config/theme/apps/*; do
            [[ -f $app && -x $app ]] || continue
            app=${app##*/}
            sandboxed "$home/.config/theme/apps/$app" >"$home/$app.log" 2>&1 ||
                echo "$app: exit $?" >>"$home/failed"
        done

        rm -rf "$home/.config/theme"
        # paths of the copy, in what the calls were given
        [[ -f $home/calls ]] && sed -i "s|$work/$which|REPO|g" "$home/calls"
        mkdir -p "$work/$which.out"
        mv "$home" "$work/$which.out/$palette"
    done
}

run before
run now

status=0
diff -r --no-dereference "$work/before.out" "$work/now.out" || status=1
for out in "$work"/now.out/*; do
    if [[ -f $out/failed ]]; then
        sed "s|^|${out##*/}: |" "$out/failed"
        cat "$out"/*.log
        status=1
    fi
    # only in the files made for the apps: JSON may hold a null
    if grep -rnE '\{\{|\bnull\b' --include='*.css' --include='*.js' --include='*.conf' --include='*.colors' \
        --include=kdeglobals "$out"; then
        status=1
    fi
done

# a broken file is refused, and the theme made before it stays
broken() {
    local what=$1 file=$2 filter=$3 state="$home/.local/state/theme" good
    rm -rf "$home"
    mkdir -p "$home/.config" "$state"
    cp -a "$work/now/config/theme" "$home/.config/theme"
    echo rose-pine >"$state/palette"
    sandboxed "$home/.config/theme/merge.py" || { echo "merge.py fails on the theme as it is"; return 1; }
    good=$(cat "$state"/current.*)
    jq "$filter" "$work/now/config/theme/$file" >"$home/.config/theme/$file"
    sandboxed "$home/.config/theme/merge.py" 2>/dev/null
    if [[ $? -ne 1 || $(cat "$state"/current.*) != "$good" ]]; then
        echo "merge.py takes $what"
        return 1
    fi
}
broken "an empty palette" palettes/rose-pine.json empty || status=1
broken "a palette without colours" palettes/rose-pine.json 'del(.colors)' || status=1
broken "a palette with a colour missing" palettes/rose-pine.json 'del(.colors.iris)' || status=1
broken "a colour that isn't one" palettes/rose-pine.json '.colors.iris = "purple"' || status=1
broken "an empty theme.json" theme.json empty || status=1
broken "a terminal colour the palette lacks" theme.json '.terminal.red = "nope"' || status=1
broken "a palette without a GTK theme" palettes/rose-pine.json 'del(.gtk)' || status=1
broken "a palette without a name" palettes/rose-pine.json 'del(.name)' || status=1
broken "a palette neither dark nor light" palettes/rose-pine.json 'del(.dark)' || status=1
broken "a title bar without its height" theme.json 'del(.titleBar.height)' || status=1
broken "a title bar button in a colour the palette lacks" theme.json '.titleBar.buttons[0].color = "nope"' || status=1
broken "a GTK colour scheme that isn't one" palettes/rose-pine.json '.gtkColorScheme = "light"' || status=1
broken "a spicetify scheme that isn't a name" palettes/rose-pine.json '.spicetify = 3' || status=1
broken "a theme.json without icons" theme.json 'del(.icons)' || status=1

# apply.py: every app once per theme, one that failed or hung again the next time, and the failure told
applying() {
    local theme="$home/.config/theme" code
    rm -rf "$home"
    mkdir -p "$home/.config"
    cp -a "$work/now/config/theme" "$theme"
    rm "$theme"/apps/*.py
    printf '#!/bin/sh\necho x >>"$HOME/runs"\n. "$HOME/app"\n' >"$theme/apps/app.sh"
    chmod +x "$theme/apps/app.sh"

    # what the app does, what apply.py must exit with, how often the app has run by then
    step() {
        echo "$2" >"$home/app"
        sandboxed THEME_TIMEOUT=1 timeout 10 "$theme/apply.py" ${5:+"$5"} >/dev/null 2>&1
        code=$?
        [[ $code -eq $3 && $(wc -l <"$home/runs") -eq $4 ]] && return
        echo "apply.py, $1: exit $code, $(wc -l <"$home/runs") runs"
        return 1
    }
    step "an app that fails" "exit 1" 1 1 || return
    grep -q '^notify-send .*app' "$home/calls" || { echo "apply.py doesn't tell of a failure"; return 1; }
    step "an app that hangs" "sleep 30" 1 2 || return
    step "tried again" "exit 0" 0 3 || return
    step "nothing changed" "exit 0" 0 3 || return
    step "forced" "exit 1" 1 4 --force || return
    step "tried again after being forced" "exit 0" 0 5 || return
    echo rose-pine-moon >"$home/.local/state/theme/palette"
    step "another palette" "exit 0" 0 6 || return

    # each app on its own: one that fails doesn't have the others run again, nor one whose template changed
    printf '#!/bin/sh\n# other.tmpl\necho x >>"$HOME/others"\n' >"$theme/apps/other.sh"
    chmod +x "$theme/apps/other.sh"
    echo a >"$theme/apps/templates/other.tmpl"
    others() {
        [[ $(wc -l <"$home/others") -eq $2 ]] && return
        echo "apply.py, $1: the other app ran $(wc -l <"$home/others") times"
        return 1
    }
    step "a new app" "exit 1" 0 6 || return
    others "a new app" 1 || return
    step "an app that fails, forced" "exit 1" 1 7 --force || return
    others "forced" 2 || return
    step "an app that fails again" "exit 1" 1 8 || return
    others "an app that fails again" 2 || return
    step "an app that works again" "exit 0" 0 9 || return
    echo b >"$theme/apps/templates/other.tmpl"
    step "another app's template changed" "exit 1" 0 9 || return
    others "its template changed" 3 || return
    echo "# changed" >>"$theme/apps/app.sh"
    step "its script changed" "exit 0" 0 10 || return
    others "another app's script changed" 3 || return

    # the file from before the stamps were per app
    rm -rf "$home/.local/state/theme/applied"
    echo x >"$home/.local/state/theme/applied"
    step "the stamp as it was before" "exit 0" 0 11
}
applying || status=1

exit $status
