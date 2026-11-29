#!/usr/bin/env bash
# Qt apps: qt6ct (qt6ct-kde, their platform theme: QT_QPA_PLATFORMTHEME in uwsm/env) and the Darkly style can
# only read their own formats, so they're written from the theme:
#   ~/.config/qt6ct/colors/<palette>.colors    colours, a KDE colour scheme
#   ~/.config/kdeglobals                       the same colours ([Colors:*] only), which Darkly reads
#   ~/.config/qt6ct/qt6ct.conf                 style, fonts, icons, and which colours
# Open apps follow: qt6ct watches its config. Each palette has its own file, since KDE's libraries keep a scheme
# they've read: a new name is what makes them read it (a palette edited by hand shows in apps opened after).

set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/../lib.sh"

theme_load

scheme="$HOME/.config/qt6ct/colors/$(jq -r '.palette' "$file").colors"

# ---------- qt6ct ----------

# The style is Darkly (rounded, from the AUR), which takes its colours from the scheme below; without it Qt falls
# back to Fusion
qt6ct() {
    theme_header ";"
    jq -r --arg scheme "$scheme" '
        .font.appPointSize as $size
        | [
            "[Appearance]",
            "color_scheme_path=" + $scheme,
            "custom_palette=true",
            "icon_theme=" + .icons,
            "standard_dialogs=default",
            "style=Darkly",
            "",
            "[Fonts]",
            "fixed=\"\(.font.mono),\($size)\"",
            "general=\"\(.font.app // .font.ui),\($size)\"",
            "",
            "[Interface]",
            "activate_item_on_single_click=1",
            "menus_have_icons=true",
            "show_shortcuts_in_context_menus=true"
        ] | join("\n")' <<<"$theme"
}

# ---------- KDE colours ----------

# A KDE colour scheme, which qt6ct makes Qt's palette from. It has to be one, named .colors: only then does it
# tell KDE's libraries which scheme is in use. Without that, an app with a scheme manager of its own
# (EasyEffects) switches itself to Breeze, light or dark
colors() {
    theme_header "#"
    jq -r '
        # "#rrggbb" to KDE'"'"'s "r,g,b"
        def hex: ascii_downcase | explode | reduce .[] as $d (0; . * 16 + (if $d >= 97 then $d - 87 else $d - 48 end));
        def rgb(name): .colors[name] | [.[1:3], .[3:5], .[5:7]] | map(hex | tostring) | join(",");
        . as $t
        | def group(name; bg; alt; fg; inactive):
            "[Colors:" + name + "]",
            "BackgroundNormal=" + ($t | rgb(bg)),
            "BackgroundAlternate=" + ($t | rgb(alt)),
            "ForegroundNormal=" + ($t | rgb(fg)),
            "ForegroundInactive=" + ($t | rgb(inactive)),
            "ForegroundActive=" + ($t | rgb("rose")),
            "ForegroundLink=" + ($t | rgb("foam")),
            "ForegroundVisited=" + ($t | rgb("iris")),
            "ForegroundNegative=" + ($t | rgb("love")),
            "ForegroundNeutral=" + ($t | rgb("gold")),
            "ForegroundPositive=" + ($t | rgb("pine")),
            "DecorationFocus=" + ($t | rgb("iris")),
            "DecorationHover=" + ($t | rgb("highlightHigh")),
            "";
        group("Window";          "base";          "surface";      "text";   "subtle"),
        group("View";            "overlay";       "surface";      "text";   "subtle"),
        # rose is too faint on a light palette
        group("Button";          "overlay";       "surface";      (if $t.dark then "rose" else "text" end); "subtle"),
        # like the highlighted rows of the shell. Darkly also puts its text on a checked button, over the iris
        # that View has for focus
        group("Selection";       "iris";          "iris";         "base";   "overlay"),
        group("Tooltip";         "highlightLow";  "surface";      "subtle"; "muted"),
        group("Complementary";   "base";          "surface";      "text";   "subtle"),
        group("Header";          "base";          "surface";      "text";   "subtle"),
        group("Header][Inactive"; "base";         "surface";      "text";   "subtle"),
        # an unfocused window in the same colours: KDE tints it, and recolours selections (a checked button then
        # had light text on light)
        "[ColorEffects:Inactive]",
        "Enable=false",
        "ChangeSelectionColor=false",
        ""
    ' <<<"$theme"
}

# Darkly takes some colours straight from kdeglobals: the menu bar from Header, text fields from View... Without
# them they fall back to KDE's light defaults (dark menu bar text, white fields). kdeglobals also holds the KDE
# apps' own settings (the file dialog's): those stay, only [Colors:*] and [ColorEffects:*] are replaced
kdeglobals() {
    local file="$HOME/.config/kdeglobals"
    # the file as the apps left it, without its colour groups or the blank lines they leave at the end
    if [[ -f $file ]]; then
        awk '/^\[/ { skip = /^\[Color(s|Effects):/ }
             skip { next }
             /^[[:space:]]*$/ { blanks++; next }
             { while (blanks) { print ""; blanks-- } print }' "$file"
        echo
    fi
    colors | sed '1,/^$/d'        # without the header
}

# the config last: it's what open apps watch
theme_write "$scheme" colors || status=1
theme_write "$HOME/.config/kdeglobals" kdeglobals || status=1
theme_write "$HOME/.config/qt6ct/qt6ct.conf" qt6ct || status=1

exit $status
