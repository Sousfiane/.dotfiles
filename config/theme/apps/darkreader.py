#!/usr/bin/env python3
# Dark Reader in Zen, in the current palette: its page background and text from the palette's base and
# text, dark or light as the palette is. zen.sh runs it only while Zen is closed (when Zen is open without
# our script, once it closes), since Dark Reader reads its settings once as it starts and saves over them.
#
# They're in the profile's storage-sync-v2.sqlite (extension storage.sync), where Dark Reader loads them
# from while "Synchronize settings" is on, its default. Only the theme's colours and mode change; the rest
# (sites, per-site themes) stays. The change counter goes up so Zen Sync carries it to other devices too.
# The colour scheme's name, which its popup shows, is the palette's "darkreader" (Dark Reader's own scheme with these
# colours: `theme check` looks), or the palette's name. live-theme.js (install/zen) does the same while Zen is open.
#
#   darkreader.py <theme.json> <profile>...     the merged theme (~/.local/state/theme/current.json) or a
#                                               palette, and Zen's profile folders (zen.sh finds them)

import json
import os
import sqlite3
import sys

EXT = "addon@darkreader.org"


def main():
    with open(sys.argv[1]) as f:
        palette = json.load(f)
    dark = palette.get("dark", True)
    bg, fg = palette["colors"]["base"], palette["colors"]["text"]
    which, prefix = ("DARK", "darkScheme") if dark else ("LIGHT", "lightScheme")

    for profile in sys.argv[2:]:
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


if __name__ == "__main__":
    main()
