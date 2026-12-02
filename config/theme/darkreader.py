#!/usr/bin/env python3
# Dark Reader in Zen, in the current palette: its page background and text from the palette's base and
# text, dark or light as the palette is. apps/zen.py runs it only while Zen is closed (when Zen is open without
# our script, once it closes: --after), since Dark Reader reads its settings once as it starts and saves over them.
#
# They're in the profile's storage-sync-v2.sqlite (extension storage.sync), where Dark Reader loads them
# from while "Synchronize settings" is on, its default. Only the theme's colours and mode change; the rest
# (sites, per-site themes) stays. The change counter goes up so Zen Sync carries it to other devices too.
# The colour scheme's name, which its popup shows, is the palette's "darkreader" (Dark Reader's own scheme with these
# colours: `theme check` looks), or the palette's name. live-theme.js (install/zen) does the same while Zen is open.
#
#   darkreader.py <theme.json> <profile>...     the merged theme (~/.local/state/theme/current.json) or a
#                                               palette, and Zen's profile folders (apps/zen.py finds them)
#   darkreader.py --after <pid> <time> <theme.json> <profile>...
#                                               the same once Zen (its main process) has closed, unless our script in
#                                               it says it has applied a user.js written since <time> (apps/zen.py
#                                               runs it detached, while Zen is open)

import json
import os
import select
import sqlite3
import subprocess
import sys
import time

EXT = "addon@darkreader.org"


def after(pid, since):
    """Whether Zen took the theme itself: our script in it leaves its pid, and the time of the user.js it last
    applied. If it doesn't say so soon, told in a notification, then waits for Zen to close."""
    for _ in range(32):
        try:
            with open(f"{os.environ.get('XDG_RUNTIME_DIR') or '/tmp'}/theme-live-zen") as f:
                fields = f.readline().split()
        except OSError:
            break
        if not fields or fields[0] != pid:
            break
        if len(fields) > 1 and fields[1].isdigit() and int(fields[1]) >= int(since):
            return True
        time.sleep(0.25)
    subprocess.run(["notify-send", "-a", "Theme", "Zen", "It takes the new theme the next time it opens"],
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, check=False)
    try:
        fd = os.pidfd_open(int(pid))
    except (OSError, ValueError):
        return False  # already gone
    try:
        select.select([fd], [], [])
    finally:
        os.close(fd)
    return False


def apply(theme_path, profiles):
    with open(theme_path) as f:
        palette = json.load(f)
    dark = palette.get("dark", True)
    bg, fg = palette["colors"]["base"], palette["colors"]["text"]
    which, prefix = ("DARK", "darkScheme") if dark else ("LIGHT", "lightScheme")

    for profile in profiles:
        db_path = f"{profile}/storage-sync-v2.sqlite"
        if not os.path.isfile(db_path):
            continue
        db = sqlite3.connect(db_path, timeout=5)
        try:
            row = db.execute("SELECT data FROM storage_sync_data WHERE ext_id = ?", (EXT,)).fetchone()
            if not row or not row[0]:
                continue                       # Dark Reader isn't installed in this profile
            settings = json.loads(row[0])
            if settings.get("syncSettings") is False:
                print(f"darkreader.py: {profile}: Dark Reader keeps its settings in local storage "
                      "(Synchronize settings is off): left as it is", file=sys.stderr)
                continue
            theme = settings.setdefault("theme", {})
            wanted = {
                "mode": 1 if dark else 0,
                f"{prefix}BackgroundColor": bg,
                f"{prefix}TextColor": fg,
                f"{which.lower()}ColorScheme": palette.get("darkreader") or palette.get("name", "Custom"),
            }
            if all(theme.get(k) == v for k, v in wanted.items()):
                continue
            theme.update(wanted)
            with db:
                db.execute(
                    "UPDATE storage_sync_data SET data = ?, sync_change_counter = sync_change_counter + 1 "
                    "WHERE ext_id = ?",
                    (json.dumps(settings, ensure_ascii=False, separators=(",", ":")), EXT),
                )
        finally:
            db.close()


def main(args):
    if args[:1] == ["--after"]:
        if after(args[1], args[2]):
            return
        args = args[3:]
    apply(args[0], args[1:])


if __name__ == "__main__":
    main(sys.argv[1:])
