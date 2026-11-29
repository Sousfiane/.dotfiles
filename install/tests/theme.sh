#!/usr/bin/env bash
# The theme's scripts (config/theme): each runs for every palette in a home of its own, once as they are now
# and once as they were at a commit, and what they wrote must be the same. A difference is printed: a mistake in
# a refactor, or what you meant to change.
#
#   theme.sh            against HEAD
#   theme.sh <commit>   against that one (HEAD~3, main...)
#
# Also fails, whatever the commit, when a script fails, or leaves a {{name}} or a null in a file, or when merge.sh
# takes a palette or a theme.json that lacks something, or touches the last good theme then.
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

        sandboxed "$home/.config/theme/merge.sh" >"$home/merge.log" 2>&1 ||
            echo "merge.sh: exit $?" >>"$home/failed"
        for app in "$home"/.config/theme/apps/*.sh; do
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
    if grep -rnE '\{\{\w+\}\}|\bnull\b' --include='*.css' --include='*.js' --include='*.conf' --include='*.colors' \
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
    sandboxed "$home/.config/theme/merge.sh" || { echo "merge.sh fails on the theme as it is"; return 1; }
    good=$(cat "$state"/current.*)
    jq "$filter" "$work/now/config/theme/$file" >"$home/.config/theme/$file"
    sandboxed "$home/.config/theme/merge.sh" 2>/dev/null
    if [[ $? -ne 1 || $(cat "$state"/current.*) != "$good" ]]; then
        echo "merge.sh takes $what"
        return 1
    fi
}
broken "an empty palette" palettes/rose-pine.json empty || status=1
broken "a palette without colours" palettes/rose-pine.json 'del(.colors)' || status=1
broken "a palette with a colour missing" palettes/rose-pine.json 'del(.colors.iris)' || status=1
broken "a colour that isn't one" palettes/rose-pine.json '.colors.iris = "purple"' || status=1
broken "an empty theme.json" theme.json empty || status=1
broken "a terminal colour the palette lacks" theme.json '.terminal.red = "nope"' || status=1

exit $status
