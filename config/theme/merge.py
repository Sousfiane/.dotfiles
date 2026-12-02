#!/usr/bin/env python3
# The theme as every app reads it: ~/.local/state/theme/current.json, theme.json with the fonts picked over
# its own and the current palette on top (its colors, name, dark, gtk...), "palette" being that palette's
# file name. The one place that works out which palette is current; the apps only read the result.
#
# apply.py runs this first on every theme change (the `theme` command runs apply.py), and an app that finds
# no current.json yet runs it itself (lib.current()). The work is lib.merge(): this is its command.
# Also written as Lua, current.lua, which Hyprland loads (Lua has no JSON of its own).
# Also creates the state files when missing, so they can be watched: the palette's name (theme.json's
# default) and the fonts picked (none).
#
# The file is written only when it changes, in one step (a new file renamed over the old), so an app
# watching it never sees half a file or a change that isn't one. When a file doesn't parse (a typo while
# editing), or the result lacks what the apps can't do without (an empty palette, a colour left out), the last good
# current.json stays and this fails (exit 1). Exit 3: nothing changed.

import os
import sys

sys.path.insert(0, os.path.dirname(os.path.realpath(__file__)))
import lib

code, problem = lib.merge()
if problem:
    print(problem, file=sys.stderr)
sys.exit(code)
