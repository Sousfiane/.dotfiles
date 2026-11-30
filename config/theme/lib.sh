# shellcheck shell=bash
# Sourced by the theme's shell scripts (theme, merge.sh, apply.sh, apps/*.sh, tmux's theme.sh,
# spotify-themed, the spicetify step): where the theme lives and which palette is current.
#
#   source "$HOME/.config/theme/lib.sh"
#   theme_current           ~/.local/state/theme/current.json: the whole theme, what the apps read
#   theme_palette_name      "rose-pine-moon" (merge.sh, and `theme` to switch)
#   theme_load              its path in $file, its text in $theme, and status=0 (the apps/ scripts)
#   theme_write <path> <fn> a file written from what a function prints (the apps/ scripts)
#   theme_header <mark>     the note at the top of such a file
#   theme_render <name>     a template of apps/templates, its {{name}}s filled in
#   theme_detach <cmd...>   runs a command in the background, outliving the script

THEME_DIR="$HOME/.config/theme"            # theme.json and palettes/ (config/theme in the dotfiles)
THEME_STATE="${THEME_STATE:-$HOME/.local/state/theme}"     # the choices, out of the repo: palette, fonts.json (check.sh sets another)
THEME_CURRENT="$THEME_STATE/current.json"  # theme.json + fonts.json + the palette, written by merge.sh

# the current palette: the state file (written by `theme`), or theme.json's default when it names none or
# one that's gone (renamed, deleted)
theme_palette_name() {
    local name
    name=$(head -n 1 "$THEME_STATE/palette" 2>/dev/null | tr -d '[:space:]') || true
    if [[ -z $name || ! -f $THEME_DIR/palettes/$name.json ]]; then
        name=$(jq -r '.palette // empty' "$THEME_DIR/theme.json" 2>/dev/null) || true
    fi
    printf '%s\n' "$name"
}

# the merged theme's path, written first if it isn't there yet (a new machine)
theme_current() {
    [[ -f $THEME_CURRENT ]] || "$THEME_DIR/merge.sh" || true
    printf '%s\n' "$THEME_CURRENT"
}

# what an apps/ script starts with: the merged theme, and the status it exits with. Without a theme that can be
# read, the script stops there: it would write its files with no colours in them
# shellcheck disable=SC2034
theme_load() {
    file=$(theme_current)
    theme=$(<"$file")
    if ! jq -e '.colors | type == "object"' >/dev/null 2>&1 <<<"$theme"; then
        echo "${0##*/}: can't read the theme in $file" >&2
        exit 1
    fi
    status=0
}

# writes what the function `make` prints to `path`, in one step so an app never reads half a file. Only once
# it's all there: when `make` fails, the old file stays
theme_write() {
    local path=$1 make=$2 tmp="$1.tmp"
    mkdir -p "$(dirname "$path")"
    if ! "$make" >"$tmp"; then
        rm -f "$tmp"
        echo "${0##*/}: couldn't write $path" >&2
        return 1
    fi
    mv -f "$tmp" "$path"     # a link there (into the dotfiles, from before) is replaced too, not followed
}

# the note at the top of a written file, with that format's comment mark ("/*" is closed on each line): which
# apps/ script writes it
theme_header() {
    local end=""
    [[ $1 == "/*" ]] && end=" */"
    printf '%s Written by ~/.config/theme/apps/%s from ~/.config/theme/theme.json and its palette:%s\n' "$1" "${0##*/}" "$end"
    printf '%s edit those, since this file is replaced on every theme change.%s\n\n' "$1" "$end"
}

# a template (apps/templates/<name>) filled in from $theme (theme_load). Fails on a name the theme doesn't have, so
# theme_write keeps the old file. Named .tmpl, not .css: a CSS formatter would break the {{name}}s
#   {{iris}}                   a colour of the palette: #c4a7e7
#   {{iris|hex}}               without the #: c4a7e7
#   {{font.mono}}              anything else in the theme, by its path
#   {{font.appPointSize|+2}}   a number, with some added or (-2) taken away
#   {{scheme}}                 "dark" or "light"
#   {{other}}                  what the second argument says: theme_render <name> '{other: (jq on the theme)}'
theme_render() {
    local extra=${2:-'{}'}
    jq -rn --rawfile template "$THEME_DIR/apps/templates/$1" --argjson theme "$theme" '
        ($theme + $theme.colors + {scheme: (if $theme.dark then "dark" else "light" end)}
            + ($theme | '"$extra"')) as $values
        | def filled($f):
            if $f == null then .
            elif $f == "hex" then ltrimstr("#")
            elif $f | test("^[+-][0-9]+$") then . + ($f | ltrimstr("+") | tonumber)
            else error("no filter named \($f)") end;
        $template | rtrimstr("\n")
        | gsub("\\{\\{(?<name>[^{}|]+)(\\|(?<filter>[^{}]+))?\\}\\}";
            .filter as $f | .name as $n
            | (try ($values | getpath($n / ".")) catch null) // error("nothing named \($n) in the theme")
            | filled($f) | tostring)'
}

# runs a command in the background, on its own: one that takes longer than the apps/ script asking for it. As its own
# transient unit, so it's in no one's process group or cgroup: whatever started apply.sh (a terminal closed, the shell
# reloading) can go without taking it along.
# Outside systemd (an install from a tty), just detached
theme_detach() {
    systemd-run --user --quiet --collect -- "$@" >/dev/null 2>&1 || setsid -f "$@" >/dev/null 2>&1
}
