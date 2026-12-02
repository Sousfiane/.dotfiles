#!/usr/bin/env python3
# Brings every app up to date with the theme: theme.json, the fonts picked and the current palette.
# The `theme` command runs this after each change (`theme apply` to run it by hand, after editing theme.json
# or a palette), and steps/system.sh on install (--force).
#
#   apply.py            the apps the theme, or their script, changed for, or that failed the last time
#   apply.py --force    every app, changed or not
#
# First the merged theme every app reads, ~/.local/state/theme/current.json (merge.py): when it can't be
# made (a file that doesn't parse), nothing else happens. An app is left alone when it has this theme already:
# ~/.local/state/theme/applied/<app> is the checksum of what it was last given (the theme, lib.py, its script, and the
# templates and .py files the script names), written once its script succeeds. Then
# each app's own script in apps/, side by side, which does all that app needs and nothing else: writes the files
# it can only read in its own format, then reloads it. Zen, Spotify and Nautilus, which only read them as they
# start, follow through a script of ours in each; without it they take the theme the next time they open:
#
#   discord    its own theme in Vesktop, which reloads it by itself
#   gtk        theme, colour scheme, font and icons (gsettings), GTK 4's gtk.css; Nautilus follows (its extension)
#   heroic     its own custom theme, picked in its settings; its page reloads (a game goes on)
#   hyprland   hyprtoolkit's file; Hyprland reloads
#   kitty      reloads (it reads the theme itself)
#   qt         qt6ct's files and kdeglobals; open apps follow
#   spotify    spicetify's scheme; follows (its extension)
#   tmux       sources its config (it reads the theme itself)
#   zen        its userChrome.css, userContent.css, user.js and Dark Reader's colours; follows (install.sh zen)
#
# Quickshell, Neovim and zsh follow current.json by themselves. A new app is a new script in apps/: any executable
# file there.
#
# An app that fails, or is stopped for taking too long (a later change waits for this one), is told in a
# notification: its script says why. Not running, or not installed, isn't failing.

import fcntl
import hashlib
import os
import re
import signal
import subprocess
import sys
import time

HERE = os.path.dirname(os.path.realpath(__file__))
sys.path.insert(0, HERE)
import lib


def given(app, theme):
    """The checksum of what the script `app` gives its app."""
    files = [f"{HERE}/lib.py", app]
    with open(app, encoding="utf-8", errors="replace") as f:
        names = sorted(set(re.findall(r"[A-Za-z0-9_.-]+\.(?:tmpl|py)", f.read())))
    for name in names:
        for folder in (f"{HERE}/apps", f"{HERE}/apps/templates", HERE):
            if os.path.isfile(f"{folder}/{name}"):
                files.append(f"{folder}/{name}")
    digest = hashlib.sha256(theme.encode())
    for path in files:
        with open(path, "rb") as f:
            digest.update(f.read())
    return digest.hexdigest()


def stop(proc, sig):
    try:
        os.killpg(proc.pid, sig)
    except ProcessLookupError:
        pass


def main():
    force = sys.argv[1:] == ["--force"]

    # one run at a time: quick changes (font size presses in the picker) each start one. A run that waited finds
    # its theme already applied and stops there. The apps don't get the lock (Python's files aren't inherited):
    # what they start may outlive this
    os.makedirs(lib.STATE, exist_ok=True)
    with open(f"{lib.STATE}/apply.lock", "w") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        return locked(force)


def locked(force):
    code, problem = lib.merge()
    if problem:
        print(problem, file=sys.stderr)
    if code not in (0, 3):
        return 1

    with open(lib.CURRENT, encoding="utf-8") as f:
        theme = f.read().rstrip("\n") + "\n"
    applied = f"{lib.STATE}/applied"
    if os.path.isfile(applied):
        os.remove(applied)  # one for all the apps, as it was before
    os.makedirs(applied, exist_ok=True)

    # all at once, so they change together: none needs another. Each in a process group of its own, to be stopped
    # with what it started
    apps = sorted(entry.path for entry in os.scandir(f"{HERE}/apps")
                  if entry.is_file() and not entry.name.startswith(".") and os.access(entry.path, os.X_OK))
    running = {}
    failed = []
    for app in apps:
        name = os.path.splitext(os.path.basename(app))[0]
        stamp = given(app, theme)
        try:
            with open(f"{applied}/{name}", encoding="utf-8") as f:
                if not force and f.read().strip() == stamp:
                    continue
        except OSError:
            pass
        # none while the app's script runs: a run cut short (a logout) leaves the next one to do it again
        try:
            os.remove(f"{applied}/{name}")
        except FileNotFoundError:
            pass
        try:
            running[name] = (app, subprocess.Popen([app], start_new_session=True), stamp)
        except OSError as e:
            print(f"apply.py: {os.path.basename(app)} can't be run: {e}", file=sys.stderr)
            failed.append(name)

    # stopped once THEME_TIMEOUT has gone by (TERM, then KILL 5 s later)
    deadline = time.monotonic() + float(os.environ.get("THEME_TIMEOUT") or 30)
    codes = {}
    for name, (_, proc, _) in running.items():
        try:
            codes[name] = proc.wait(max(0.0, deadline - time.monotonic()))
        except subprocess.TimeoutExpired:
            stop(proc, signal.SIGTERM)
    grace = time.monotonic() + 5
    for name, (_, proc, _) in running.items():
        if name in codes:
            continue
        try:
            proc.wait(max(0.0, grace - time.monotonic()))
        except subprocess.TimeoutExpired:
            stop(proc, signal.SIGKILL)
            proc.wait()
        codes[name] = None

    for name, (app, _, stamp) in running.items():
        if codes[name] == 0:
            lib.write_text(f"{applied}/{name}", stamp + "\n")
            continue
        failed.append(name)
        why = "took too long: stopped" if codes[name] is None else "failed"
        print(f"apply.py: {os.path.basename(app)} {why}", file=sys.stderr)

    if failed:
        lib.run("notify-send", "-a", "Theme", "Theme not applied everywhere",
                f"Failed: {', '.join(sorted(failed))}. `theme apply` tries again and says why", errors=False)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
