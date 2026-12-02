#!/usr/bin/env python3
# Heroic: the palette as a custom theme of its own, system-palette.css in its themes folder (the one set in
# Heroic, or ~/.config/heroic/themes), picked in its settings. Heroic reads its theme as its page loads, so if
# it's open the page is reloaded, through its tray icon's menu: no restart, a game or a download goes on.
# Without a tray icon (a setting of Heroic's), it shows the next time it opens.

import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.realpath(__file__))))
import hashlib
import json
import subprocess

import lib

theme = lib.load()
status = 0

config = f"{lib.HOME}/.config/heroic/config.json"  # its settings, which it keeps in memory while open
store = f"{lib.HOME}/.config/heroic/store/config.json"  # the theme picked, which it reads from the file each time
NAME = "system-palette.css"

if not (os.path.isfile(config) and os.path.isfile(store)):
    sys.exit(0)  # not installed, or never opened


# ---------- the theme ----------

# Heroic's colours are CSS variables, some derived from others on :root: those are set again here, where the
# palette is. One that Heroic already derives from another set here is left out. The class is the file's
# name, put on the body by Heroic
def heroic():
    return lib.header("/*") + lib.render("heroic.css.tmpl", theme)


def running():
    return lib.run("pgrep", "-x", "heroic") == 0


def setting(path, keys):
    """A setting of one of Heroic's JSON files, None when it isn't there (or is empty)."""
    try:
        value = lib.get(lib.read_json(path), keys)
    except (OSError, ValueError, TypeError):
        return None
    return lib.tostring(value) if lib.truthy(value) else None


def edit(path, keys, value):
    """Sets one in a JSON file of Heroic's, in one step."""
    try:
        data = lib.read_json(path)
        if data is None:
            data = {}
        parent = data
        for key in keys[:-1]:
            if parent.get(key) is None:
                parent[key] = {}
            parent = parent[key]
        parent[keys[-1]] = value
        mode = os.stat(path).st_mode & 0o7777
        lib.write_text(path, lib.dump(data, indent="\t") + "\n")
        os.chmod(path, mode)
        return True
    except (OSError, ValueError, TypeError, AttributeError) as e:
        print(f"heroic.py: {path}: {e}", file=sys.stderr)
        return False


# the themes folder: Heroic's own setting, or one set for it, only while it's closed (it would save over it)
themes = setting(config, ["defaultSettings", "customThemesPath"])
if not themes:
    themes = f"{lib.HOME}/.config/heroic/themes"
    if not running() and not edit(config, ["defaultSettings", "customThemesPath"], themes):
        status = 1


def state():
    try:
        with open(f"{themes}/{NAME}", "rb") as f:
            css = hashlib.md5(f.read()).hexdigest()
    except OSError:
        css = None
    return css, setting(store, ["theme"])


before = state()

if not lib.write(f"{themes}/{NAME}", heroic):
    sys.exit(1)

# picked, once Heroic knows the folder
if (setting(config, ["defaultSettings", "customThemesPath"]) == themes and setting(store, ["theme"]) != NAME
        and not edit(store, ["theme"], NAME)):
    status = 1


# ---------- reload ----------

def busctl(*args):
    """What busctl answers, its data; None when it can't."""
    try:
        out = subprocess.run(["busctl", "--user", "--json=short", *args], capture_output=True, text=True, check=False)
        return json.loads(out.stdout)["data"] if out.returncode == 0 else None
    except (OSError, ValueError, KeyError, TypeError):
        return None


def shortcut_entry(value):
    """The menu entry whose shortcut is Ctrl+R, first found as jq's .. walks the layout."""
    if isinstance(value, list):
        if len(value) > 1 and isinstance(value[1], dict) and                 (value[1].get("shortcut") or {}).get("data") == [["Control", "r"]]:
            return value[0]
        children = value
    elif isinstance(value, dict):
        children = value.values()
    else:
        return None
    for child in children:
        found = shortcut_entry(child)
        if found is not None:
            return found
    return None


# its tray icon's menu (dbusmenu), where Reload is found by its shortcut, the same in every language
def reload():
    items = busctl("get-property", "org.kde.StatusNotifierWatcher", "/StatusNotifierWatcher",
                   "org.kde.StatusNotifierWatcher", "RegisteredStatusNotifierItems")
    for item in items or []:
        bus = item.split("/", 1)[0]
        path = "/" + (item.split("/", 1)[1] if "/" in item else item)
        if not str(busctl("get-property", bus, path, "org.kde.StatusNotifierItem", "Id")).startswith(
                "heroic_status_icon"):
            continue
        menu = busctl("get-property", bus, path, "org.kde.StatusNotifierItem", "Menu")
        entry = shortcut_entry(busctl("call", bus, str(menu), "com.canonical.dbusmenu", "GetLayout", "iias", "--",
                                      "0", "-1", "0"))
        if entry is None:
            continue
        lib.run("busctl", "--user", "call", bus, str(menu), "com.canonical.dbusmenu", "Event", "isvu", "--",
                str(entry), "clicked", "s", "", "0", errors=False)
        return


if running() and state() != before:
    reload()

sys.exit(status)
