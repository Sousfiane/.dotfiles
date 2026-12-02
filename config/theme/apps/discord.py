#!/usr/bin/env python3
# Discord (Vesktop): the palette as a theme of its own, ~/.config/vesktop/themes/palette.theme.css, which Vesktop
# reloads by itself. It's enabled in Vesktop's settings when it isn't, only while it's closed: it keeps its
# settings in memory and would save over the change.

import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.realpath(__file__))))
import lib

theme = lib.load()
status = 0


# Only Discord's own colour variables are set, no class of its: those are renamed every few months, all at once,
# and a theme built on them stops working until it's rewritten. `theme check` says which variables are gone. Set on
# Discord's four appearances, so whichever is picked there doesn't matter; not inside a profile with its own colours
def discord():
    # Vesktop names the theme from this first comment
    return ("/**\n * @name System palette\n * @description The current palette from ~/.config/theme.\n */\n\n"
            + lib.header("/*") + lib.render("discord.css.tmpl", theme))


if not lib.write(f"{lib.HOME}/.config/vesktop/themes/palette.theme.css", discord):
    status = 1

vesktop = f"{lib.HOME}/.config/vesktop/settings/settings.json"
if os.path.isfile(vesktop) and lib.run("pgrep", "-x", "vesktop") != 0:
    try:
        settings = lib.read_json(vesktop)
        enabled = settings.get("enabledThemes") or []
        if "palette.theme.css" not in enabled:
            settings["enabledThemes"] = enabled + ["palette.theme.css"]
            lib.write_text(vesktop, lib.dump(settings) + "\n")
    except (OSError, ValueError, AttributeError, TypeError):
        pass  # one that doesn't parse is Vesktop's to fix

sys.exit(status)
