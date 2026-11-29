#!/usr/bin/env bash
# Zen: its userChrome.css, userContent.css and user.js in each profile, written from the theme (Zen can
# only read its own format), and Dark Reader's colours (darkreader.py). Zen reads them only as it starts. Open, it
# follows through a script of ours in it (install/zen, installed by name: install.sh zen), Dark Reader too. Without it,
# or if it doesn't say it's done, Zen is closed (TERM to its main process: a normal quit, the session saved)
# and opened again, its tabs restored and its windows where they were (reopen.sh). Dark Reader's colours are
# written in between, as it saves over them while Zen runs; when Zen is closed, at once.

set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/../lib.sh"

theme_load

# ---------- Zen browser ----------

# Zen's own colours are CSS variables (zen-theme.css in its omni.ja), most derived from one accent: they're
# all set from the palette in userChrome.css, a user sheet, so its !important wins over Zen's and over the
# workspace gradient Zen sets on the window itself. Its pages (new tab, blank) in userContent.css, and the
# prefs in user.js: the stylesheets switched on, the window and websites dark or light with the palette,
# the accent. Zen reads all three only as it starts: a switch shows the next time it opens.
zen_chrome() {
    theme_header "/*"
    theme_render zen-chrome.css.tmpl
}

zen_content() {
    theme_header "/*"
    theme_render zen-content.css.tmpl
}

zen_prefs() {
    theme_header "//"
    jq -r '
        (if .dark then 0 else 1 end) as $scheme
        | "user_pref(\"toolkit.legacyUserProfileCustomizations.stylesheets\", true);",
          "user_pref(\"zen.view.window.scheme\", \($scheme));                           // 0 dark, 1 light",
          "user_pref(\"layout.css.prefers-color-scheme.content-override\", \($scheme));  // websites the same",
          "user_pref(\"zen.theme.accent-color\", \"\(.colors.iris)\");",
          "user_pref(\"browser.display.background_color.dark\", \"\(.colors.base)\");    // before a page draws"
    ' <<<"$theme"
}

# the profiles Zen uses: each one listed in its profiles.ini that has been opened (it has a prefs.js)
zen_profiles() {
    local root ini line
    for root in "$HOME/.config/zen" "$HOME/.zen"; do
        ini="$root/profiles.ini"
        [[ -r $ini ]] || continue
        while IFS= read -r line; do
            [[ $line == Path=* ]] || continue
            line=${line#Path=}
            [[ $line == /* ]] || line="$root/$line"
            [[ -f $line/prefs.js ]] && printf '%s\n' "$line"
        done <"$ini"
    done | sort -u
}

mapfile -t profiles < <(zen_profiles)

# its colours as they are, to tell whether they change
zen_colors() {
    cat "${profiles[@]/%//chrome/userChrome.css}" 2>/dev/null </dev/null | md5sum
}
zen_before=$(zen_colors)
started=$(date +%s)

# a file written here, or none yet: one the user made themselves is never replaced
ours() {
    [[ ! -e $1 ]] || grep -q "Written by ~/.config/theme/" "$1"
}

zen() {
    local profile file status=0
    for profile in "${profiles[@]}"; do
        # user.js last: it's what the script in Zen goes by
        for file in chrome/userChrome.css:zen_chrome chrome/userContent.css:zen_content user.js:zen_prefs; do
            if ours "$profile/${file%%:*}"; then
                theme_write "$profile/${file%%:*}" "${file##*:}" || status=1
            else
                echo "zen.sh: $profile/${file%%:*} isn't one of these files: left as it is" >&2
            fi
        done
    done
    return $status
}

zen || status=1

darkreader=(python3 -I "$(dirname "${BASH_SOURCE[0]}")/darkreader.py" "$file" "${profiles[@]}")
if main=$(pgrep -o -x zen-bin); then
    if [[ $(zen_colors) != "$zen_before" ]]; then
        theme_detach bash -c '
            # our script in Zen leaves its pid, and the time of the user.js it last applied
            mark() { read -r pid time 2>/dev/null <"${XDG_RUNTIME_DIR:-/tmp}/theme-live-zen" && [[ $pid == "$1" ]]; }
            if mark "$1"; then
                for _ in $(seq 32); do
                    mark "$1" && ((time >= $3)) && exit 0
                    sleep 0.25
                done
            fi
            "$2" save zen
            kill -TERM "$1"
            for _ in $(seq 75); do
                if ! kill -0 "$1" 2>/dev/null; then
                    "${@:4}"
                    exec "$2" start zen "uwsm-app -- zen.desktop"
                fi
                sleep 0.2
            done' _ "$main" "$(dirname "${BASH_SOURCE[0]}")/../reopen.sh" "$started" "${darkreader[@]}" >/dev/null 2>&1
    fi
elif command -v python3 >/dev/null; then
    "${darkreader[@]}"
fi

exit $status
