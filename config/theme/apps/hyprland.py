#!/usr/bin/env python3
# Hyprland, and the hyprtoolkit apps (hyprland-dialog, the share picker): hyprtoolkit can only read its
# own format, so ~/.config/hypr/hyprtoolkit.conf is written from the theme; then Hyprland reloads its
# config for its own colours (config/hypr/lib/theme.lua reads the theme itself).

import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.realpath(__file__))))
import lib

theme = lib.load()
status = 0


# mapped the way quickshell's Theme.qml uses them: background is Theme.bg (bar, dropdowns), base Theme.surface (rows,
# buttons, inputs), alternate_base a hovered or unfocused input's border, accent Theme.accent and Theme.border
def hyprtoolkit():
    return lib.header("#") + lib.render("hyprtoolkit.conf.tmpl", theme)


if not lib.write(f"{lib.HOME}/.config/hypr/hyprtoolkit.conf", hyprtoolkit):
    status = 1

# a signature left from an earlier session (an old tmux) names no running one: the one that runs, then
if (os.environ.get("HYPRLAND_INSTANCE_SIGNATURE") and lib.run("hyprctl", "reload", errors=False) != 0
        and lib.run("hyprctl", "-i", "0", "reload") != 0):
    status = 1

sys.exit(status)
