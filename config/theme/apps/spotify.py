#!/usr/bin/env python3
# Spotify takes the theme as it opens (spotify-themed, with spicetify). Open now with another scheme: spicetify writes
# the new one's colours in its folder, and an extension of ours in it (spicetify's Extensions/live-theme.js) shows them.

import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.realpath(__file__))))
import re
import signal

import lib

theme = lib.load()
status = 0


def spicetify(*args):
    return lib.run("spicetify", "-q", "-n", *args, errors=False) == 0


if lib.run("pgrep", "-x", "spotify") == 0 and lib.has("spicetify"):
    wanted = theme.get("spicetify") or ""
    scheme = ""
    try:
        with open(f"{lib.HOME}/.config/spicetify/config-xpui.ini", encoding="utf-8") as f:
            for line in f:
                fields = re.split(r" *= *", line.rstrip("\n"))
                if fields[0] == "color_scheme":
                    scheme = fields[1] if len(fields) > 1 else ""
                    break
    except OSError:
        pass
    if wanted and scheme != wanted:
        # when it fails, the scheme as it was: spotify-themed goes by it to tell what's to be applied. Stopped by
        # apply.py too, for taking too long: spicetify is, and this goes on
        signal.signal(signal.SIGTERM, lambda *_: None)
        if not (spicetify("config", "color_scheme", wanted) and spicetify("refresh")):
            spicetify("config", "color_scheme", scheme)
            print(f"spotify.py: spicetify couldn't apply {wanted}", file=sys.stderr)
            status = 1

sys.exit(status)
