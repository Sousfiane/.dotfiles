#!/usr/bin/env bash
# GTK apps: the theme, its colour scheme, the app font and the icon theme (gsettings), and GTK 4's gtk.css,
# a link to the theme's own. GTK reads gtk.css once, as an app starts: Nautilus follows it through an extension of its
# own (local/share/nautilus-python).

set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/../lib.sh"

theme_load

if command -v gsettings >/dev/null; then
    GNOME=org.gnome.desktop.interface
    gsettings set $GNOME gtk-theme "$(jq -r '.gtk' "$file")" || status=1
    # each palette says which: the rose-pine GTK themes look wrong with prefer-dark, since libadwaita apps
    # then add their own dark style on top of the theme's colours
    gsettings set $GNOME color-scheme "$(jq -r '.gtkColorScheme // "default"' "$file")" || status=1
    gsettings set $GNOME font-name "$(jq -r '.font | "\(.app // .ui) \(.appPointSize)"' "$file")" || status=1
    gsettings set $GNOME icon-theme "$(jq -r '.icons' "$file")" || status=1
fi

# GTK 4 apps (Nautilus) ignore the theme setting: they read gtk-4.0/gtk.css, a link to the theme's own
css="/usr/share/themes/$(jq -r '.gtk' "$file")/gtk-4.0/gtk.css"
link="$HOME/.config/gtk-4.0/gtk.css"
if [[ ! -f $css ]]; then
    echo "gtk.sh: the theme isn't installed ($css)" >&2
    status=1
elif [[ ( -L $link || ! -e $link ) && $(readlink "$link") != "$css" ]]; then
    mkdir -p "$(dirname "$link")" && ln -sfn "$css" "$link" || status=1
fi

exit $status
