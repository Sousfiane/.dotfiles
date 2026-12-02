#!/usr/bin/env python3
# Zen: its userChrome.css, userContent.css and user.js in each profile, written from the theme (Zen can
# only read its own format), and Dark Reader's colours (darkreader.py). Zen reads them only as it starts. Open, it
# follows through a script of ours in it (install/zen, installed by name: install.sh zen), Dark Reader too. Without it,
# or if it doesn't say it's done, Zen takes them the next time it opens, Dark Reader's colours being written as it
# closes: it saves over them while Zen runs.

import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.realpath(__file__))))
import hashlib
import sqlite3
import subprocess
import time

import darkreader
import lib

theme = lib.load()
status = 0


# ---------- Zen browser ----------

# Zen's own colours are CSS variables (zen-theme.css in its omni.ja), most derived from one accent: they're
# all set from the palette in userChrome.css, a user sheet, so its !important wins over Zen's and over the
# workspace gradient Zen sets on the window itself. Its pages (new tab, blank) in userContent.css, and the
# prefs in user.js: the stylesheets switched on, the window and websites dark or light with the palette,
# the accent. Zen reads all three only as it starts: a switch shows the next time it opens.
def zen_chrome():
    return lib.header("/*") + lib.render("zen-chrome.css.tmpl", theme)


def zen_content():
    return lib.header("/*") + lib.render("zen-content.css.tmpl", theme)


def zen_prefs():
    return lib.header("//") + lib.render("zen-user.js.tmpl", theme,
                                         {"schemePref": 0 if lib.truthy(theme.get("dark")) else 1})


def zen_profiles():
    """The profiles Zen uses: each one listed in its profiles.ini that has been opened (it has a prefs.js)."""
    found = set()
    for root in (f"{lib.HOME}/.config/zen", f"{lib.HOME}/.zen"):
        try:
            with open(f"{root}/profiles.ini", encoding="utf-8", errors="replace") as f:
                lines = f.read().split("\n")
        except OSError:
            continue
        for line in lines:
            if not line.startswith("Path="):
                continue
            path = line.removeprefix("Path=")
            if not path.startswith("/"):
                path = f"{root}/{path}"
            if os.path.isfile(f"{path}/prefs.js"):
                found.add(path)
    return sorted(found)


profiles = zen_profiles()


def zen_colors():
    """Its colours as they are, to tell whether they change."""
    digest = hashlib.md5()
    for profile in profiles:
        try:
            with open(f"{profile}/chrome/userChrome.css", "rb") as f:
                digest.update(f.read())
        except OSError:
            pass
    return digest.hexdigest()


zen_before = zen_colors()
started = int(time.time())


def ours(path):
    """A file written here, or none yet: one the user made themselves is never replaced."""
    if not os.path.exists(path):
        return True
    with open(path, encoding="utf-8", errors="replace") as f:
        return "Written by ~/.config/theme/" in f.read()


for profile in profiles:
    # user.js last: it's what the script in Zen goes by
    for file, make in (("chrome/userChrome.css", zen_chrome), ("chrome/userContent.css", zen_content),
                       ("user.js", zen_prefs)):
        if not ours(f"{profile}/{file}"):
            print(f"zen.py: {profile}/{file} isn't one of these files: left as it is", file=sys.stderr)
        elif not lib.write(f"{profile}/{file}", make):
            status = 1

try:
    zen = subprocess.run(["pgrep", "-o", "-x", "zen-bin"], capture_output=True, text=True, check=False)
except OSError:
    zen = None
if zen and zen.returncode == 0:
    if zen_colors() != zen_before:
        lib.detach("python3", "-I", darkreader.__file__, "--after", zen.stdout.split()[0], str(started), lib.CURRENT,
                   *profiles)
else:
    try:
        darkreader.apply(lib.CURRENT, profiles)
    except (OSError, ValueError, KeyError, TypeError, sqlite3.Error) as e:  # its own, which don't fail Zen's theme
        print(f"zen.py: Dark Reader's colours: {e}", file=sys.stderr)

sys.exit(status)
