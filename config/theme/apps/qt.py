#!/usr/bin/env python3
# Qt apps: qt6ct (qt6ct-kde, their platform theme: QT_QPA_PLATFORMTHEME in uwsm/env) and KDE's libraries can
# only read their own formats, so they're written from the theme:
#   ~/.config/qt6ct/colors/<palette>.colors    colours, a KDE colour scheme
#   ~/.config/kdeglobals                       the same colours ([Colors:*] only), for KDE's libraries
#   ~/.config/qt6ct/qt6ct.conf                 style, fonts, icons, and which colours
# Open apps follow: qt6ct watches its config. Each palette has its own file, since KDE's libraries keep a scheme
# they've read: a new name is what makes them read it (a palette edited by hand shows in apps opened after).

import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.realpath(__file__))))
import re

import lib

theme = lib.load()
status = 0
c = theme["colors"]

scheme = f"{lib.HOME}/.config/qt6ct/colors/{theme['palette']}.colors"


# ---------- qt6ct ----------

# The style is Fusion, Qt's own, which takes its colours from the scheme below
def qt6ct():
    # the scheme's path is ours, not the theme's: from the palette's file name, as scheme
    return lib.header(";") + lib.render("qt6ct.conf.tmpl", theme, {"colorScheme": scheme})


# ---------- KDE colours ----------

def rgb(name):
    """"#rrggbb" to KDE's "r,g,b"."""
    return ",".join(str(int(c[name][i:i + 2], 16)) for i in (1, 3, 5))


def group(name, bg, alt, fg, inactive):
    return (f"[Colors:{name}]\n"
            f"BackgroundNormal={rgb(bg)}\n"
            f"BackgroundAlternate={rgb(alt)}\n"
            f"ForegroundNormal={rgb(fg)}\n"
            f"ForegroundInactive={rgb(inactive)}\n"
            f"ForegroundActive={rgb('rose')}\n"
            f"ForegroundLink={rgb('foam')}\n"
            f"ForegroundVisited={rgb('iris')}\n"
            f"ForegroundNegative={rgb('love')}\n"
            f"ForegroundNeutral={rgb('gold')}\n"
            f"ForegroundPositive={rgb('pine')}\n"
            f"DecorationFocus={rgb('iris')}\n"
            f"DecorationHover={rgb('highlightHigh')}\n"
            "\n")


# A KDE colour scheme, which qt6ct makes Qt's palette from. It has to be one, named .colors: only then does it
# tell KDE's libraries which scheme is in use. Without that, an app with a scheme manager of its own
# (EasyEffects) switches itself to Breeze, light or dark
def groups():
    return (group("Window", "base", "surface", "text", "subtle")
            + group("View", "overlay", "surface", "text", "subtle")
            # rose is too faint on a light palette
            + group("Button", "overlay", "surface", "rose" if lib.truthy(theme.get("dark")) else "text", "subtle")
            # like the highlighted rows of the shell
            + group("Selection", "iris", "iris", "base", "overlay")
            + group("Tooltip", "highlightLow", "surface", "subtle", "muted")
            + group("Complementary", "base", "surface", "text", "subtle")
            + group("Header", "base", "surface", "text", "subtle")
            + group("Header][Inactive", "base", "surface", "text", "subtle")
            # an unfocused window in the same colours: KDE tints it, and recolours selections (a checked button then
            # had light text on light)
            + "[ColorEffects:Inactive]\nEnable=false\nChangeSelectionColor=false\n\n")


def colors():
    return lib.header("#") + groups()


# KDE's libraries can take colours straight from kdeglobals, and without them fall back to their light defaults.
# kdeglobals also holds the KDE apps' own settings (the file dialog's): those stay, only [Colors:*] and
# [ColorEffects:*] are replaced
def kdeglobals():
    path = f"{lib.HOME}/.config/kdeglobals"
    text = ""
    if os.path.isfile(path):
        # the file as the apps left it, without its colour groups or the blank lines they leave at the end
        with open(path, encoding="utf-8") as f:
            lines = f.read().split("\n")
        if lines[-1] == "":
            lines.pop()
        skip, blanks = False, 0
        for line in lines:
            if line.startswith("["):
                skip = re.match(r"\[Color(s|Effects):", line) is not None
            if skip:
                continue
            if not line.strip():
                blanks += 1
                continue
            text += "\n" * blanks + line + "\n"
            blanks = 0
        text += "\n"
    return text + groups()


# the config last: it's what open apps watch
for path, make in ((scheme, colors), (f"{lib.HOME}/.config/kdeglobals", kdeglobals),
                   (f"{lib.HOME}/.config/qt6ct/qt6ct.conf", qt6ct)):
    if not lib.write(path, make):
        status = 1

sys.exit(status)
