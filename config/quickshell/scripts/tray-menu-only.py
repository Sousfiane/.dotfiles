#!/usr/bin/env python3
# The tray icons that only have a menu (services/desktop/Tray.qml): the ids of the registered StatusNotifierItems
# whose interface has no Activate method, one a line. AppIndicator apps (nm-applet, Electron apps like Vesktop)
# don't implement it and don't say they're menu-only, so a left click would do nothing; the tray opens their menu
# instead. Asked through busctl's JSON.

import json
import subprocess


def busctl(*args):
    """What busctl answers, as JSON; None when it can't."""
    try:
        out = subprocess.run(["busctl", "--user", "--json=short", *args], capture_output=True, text=True,
                             timeout=5, check=False)
        return json.loads(out.stdout) if out.returncode == 0 else None
    except (OSError, ValueError, subprocess.TimeoutExpired):
        return None


ITEM = "org.kde.StatusNotifierItem"
items = busctl("get-property", "org.kde.StatusNotifierWatcher", "/StatusNotifierWatcher",
               "org.kde.StatusNotifierWatcher", "RegisteredStatusNotifierItems") or {"data": []}
for item in items["data"]:
    # "<bus name>/<object path>", or the bus name alone (the object at its usual path)
    service, _, path = item.partition("/")
    path = f"/{path}" if path else "/StatusNotifierItem"
    members = busctl("introspect", service, path, ITEM)
    if members is None or any(m.get("name") == ".Activate" for m in members):
        continue
    found = busctl("get-property", service, path, ITEM, "Id")
    if found:
        print(found["data"])
