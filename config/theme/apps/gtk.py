#!/usr/bin/env python3
# GTK apps: the theme, its colour scheme, the app font and the icon theme (gsettings), and GTK 4's gtk.css,
# a link to the theme's own. GTK reads gtk.css once, as an app starts: Nautilus follows it through an extension of its
# own (local/share/nautilus-python).

import os
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.realpath(__file__))))
import lib

theme = lib.load()
status = 0

if lib.has("gsettings"):
    font = theme["font"]
    for key, value in (
        ("gtk-theme", theme["gtk"]),
        # each palette says which: the rose-pine GTK themes look wrong with prefer-dark, since libadwaita apps
        # then add their own dark style on top of the theme's colours
        ("color-scheme", theme.get("gtkColorScheme") or "default"),
        ("font-name", f"{lib.tostring(font.get('app') or font.get('ui'))} {lib.tostring(font.get('appPointSize'))}"),
        ("icon-theme", theme["icons"]),
    ):
        if subprocess.run(["gsettings", "set", "org.gnome.desktop.interface", key, value], check=False).returncode != 0:
            status = 1

# GTK 4 apps (Nautilus) ignore the theme setting: they read gtk-4.0/gtk.css, a link to the theme's own
css = f"/usr/share/themes/{theme['gtk']}/gtk-4.0/gtk.css"
link = f"{lib.HOME}/.config/gtk-4.0/gtk.css"
try:
    target = os.readlink(link)
except OSError:
    target = ""
if not os.path.isfile(css):
    print(f"gtk.py: the theme isn't installed ({css})", file=sys.stderr)
    status = 1
elif (os.path.islink(link) or not os.path.exists(link)) and target != css:
    try:
        os.makedirs(os.path.dirname(link), exist_ok=True)
        if os.path.lexists(f"{link}.tmp"):
            os.remove(f"{link}.tmp")
        os.symlink(css, f"{link}.tmp")
        os.replace(f"{link}.tmp", link)
    except OSError as e:
        print(f"gtk.py: {e}", file=sys.stderr)
        status = 1

sys.exit(status)
