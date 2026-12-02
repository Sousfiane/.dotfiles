#!/usr/bin/env python3
# What the theme relies on in the apps, and an update can take away without any app failing: a theme, an icon set or
# a colour scheme renamed, a CSS variable no longer read, our script in Zen out of date. `theme check` runs it.
# It changes nothing. An app that isn't installed is skipped.
#
# Exit 1 when something is gone, 0 otherwise.

import filecmp
import glob
import os
import re
import subprocess
import sys
import tempfile
import urllib.request
import zipfile
from concurrent.futures import ThreadPoolExecutor

sys.path.insert(0, os.path.dirname(os.path.realpath(__file__)))
import lib

HOME = lib.HOME
status = 0


def part(name):
    print(f"\033[1m{name}\033[0m")


def ok(what):
    print(f"  ok    {what}")


def skip(what):
    print(f"  --    {what}")


def gone(what):
    global status
    print(f"  \033[31mGONE\033[0m  {what}")
    status = 1


def exists(what, *paths):
    """One of the paths is there."""
    if any(os.path.exists(p) for p in paths):
        ok(what)
    else:
        gone(f"{what}: not in {os.path.dirname(paths[0])}")


def variables(template):
    """The CSS variables a template sets."""
    with open(f"{lib.DIR}/apps/templates/{template}", encoding="utf-8") as f:
        return sorted(set(re.findall(r"^[ \t]+(--[A-Za-z0-9-]+)", f.read(), re.MULTILINE)))


def output(*cmd):
    try:
        out = subprocess.run(cmd, capture_output=True, text=True, check=False)
        return out.stdout if out.returncode == 0 else None
    except OSError:
        return None


def fetch(url, timeout):
    request = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
    with urllib.request.urlopen(request, timeout=timeout) as response:
        return response.read().decode("utf-8", errors="replace")


def files(root, suffixes, exclude=("devtools", "newtab")):
    """The text of each file under root with one of these suffixes, outside the excluded folders."""
    for folder, dirs, names in os.walk(root):
        dirs[:] = [d for d in dirs if d not in exclude]
        for name in names:
            if name.endswith(suffixes):
                with open(os.path.join(folder, name), encoding="utf-8", errors="replace") as f:
                    yield f.read()


def main():
    palettes = sorted(glob.glob(f"{lib.DIR}/palettes/*.json"))
    data = {}
    for path in palettes:
        try:
            data[path] = lib.read_json(path)
        except (OSError, ValueError):
            data[path] = {}
    theme = lib.read_json(lib.current())
    work = tempfile.TemporaryDirectory()

    part("Palettes")
    for path in palettes:
        name = os.path.basename(path).removesuffix(".json")
        # merged apart, as switching to it would
        state = f"{work.name}/state"
        os.makedirs(state, exist_ok=True)
        for old in glob.glob(f"{state}/current.*"):
            os.remove(old)
        with open(f"{state}/palette", "w") as f:
            f.write(f"{name}\n")
        code, problem = lib.merge(state)
        if code in (0, 3):
            ok(name)
        else:
            gone(f"{name}: {problem}")

    part("Fonts")
    families = set((output("fc-list", ":", "family") or "").replace(",", "\n").split("\n"))
    for key in ("ui", "mono", "app"):
        font = theme["font"].get(key)
        if font in families:
            ok(f"{key}: {font}")
        else:
            gone(f"{key}: {font} isn't installed")

    part("GTK")
    for path in palettes:
        gtk = data[path].get("gtk")
        exists(str(gtk), f"/usr/share/themes/{gtk}/gtk-4.0/gtk.css")
    icons = theme["icons"]
    exists(icons, f"/usr/share/icons/{icons}", f"{HOME}/.local/share/icons/{icons}")
    exists("Nautilus's extension", f"{HOME}/.local/share/nautilus-python/extensions/live_theme.py")

    part("Qt")
    exists("qt6ct", "/usr/lib/qt6/plugins/platformthemes/libqt6ct.so")

    part("Shell")
    if lib.has("vivid"):
        known = set((output("vivid", "themes") or "").split("\n"))
        for path in palettes:
            name = data[path].get("vivid")
            if name:
                ok(f"vivid: {name}") if name in known else gone(f"vivid: no theme {name}")
    else:
        skip("vivid isn't installed")

    part("Spotify")
    if lib.has("spicetify"):
        try:
            with open(f"{HOME}/.config/spicetify/Themes/Ziro/color.ini", encoding="utf-8") as f:
                ini = f.read()
        except OSError:
            ini = ""
        for path in palettes:
            name = data[path].get("spicetify")
            if name:
                ok(f"scheme {name}") if f"[{name}]" in ini else gone(f"Ziro has no scheme {name}")
        exists("its extension", f"{HOME}/.config/spicetify/Extensions/live-theme.js")
    else:
        skip("spicetify isn't installed")

    part("Discord")
    discord = "https://discord.com"
    if not os.path.isdir(f"{HOME}/.config/vesktop"):
        skip("Vesktop isn't installed")
    else:
        # every style sheet its page names: the variables are set in a few of them, under names that change
        try:
            sheets = sorted(set(re.findall(r"/assets/[A-Za-z0-9._-]+\.css", fetch(f"{discord}/app", 15))))
        except OSError:
            sheets = []
        if not sheets:
            skip("Discord's page couldn't be fetched, or names no style sheet (offline?)")
        else:
            try:
                with ThreadPoolExecutor(12) as pool:
                    css = "".join(pool.map(lambda s: fetch(discord + s, 60), sheets))
            except OSError:
                css = None
            if css is None:
                skip("Discord's style sheets couldn't all be fetched (offline?)")
            else:
                # set, not read: some are only read from its scripts
                found = set(re.findall(r"(--[A-Za-z0-9-]+):", css))
                missing = [v for v in variables("discord.css.tmpl") if v not in found]
                ok("CSS variables") if not missing else gone(f"Discord no longer has: {' '.join(missing)}")

    part("Heroic")
    asar = "/opt/Heroic/resources/app.asar"
    if os.path.isfile(asar):
        with open(asar, "rb") as f:
            blob = f.read()
        missing = [v for v in variables("heroic.css.tmpl") if v.encode() not in blob]
        ok("CSS variables") if not missing else gone(f"Heroic no longer has: {' '.join(missing)}")
    else:
        skip("Heroic isn't in /opt/Heroic")

    part("Zen")
    zen = "/opt/zen-browser-bin"
    if not os.access(f"{zen}/zen-bin", os.X_OK):
        skip(f"Zen isn't in {zen}")
    elif not lib.has("unzip"):
        skip("unzip is missing, to look into Zen with")
    else:
        # its own style sheets and scripts. Python can't read Firefox's way of packing them; unzip warns about it
        # (exit 1 or 2), and unpacks them
        unpacked = f"{work.name}/zen"
        os.makedirs(unpacked)  # unzip makes only the last folder of -d
        for jar in ("omni.ja", "browser/omni.ja"):
            lib.run("unzip", "-qqo", f"{zen}/{jar}", "*.css", "*.mjs", "*.js", "-d",
                    f"{unpacked}/{jar.split('/')[0]}", errors=False)
        if not glob.glob(f"{unpacked}/**/zen-theme.css", recursive=True):
            gone("Zen's files couldn't be unpacked: nothing in it checked")
        else:
            # every variable read in its style sheets (not the developer tools', nor the new tab page's) or named in
            # its scripts
            read = set()
            for text in files(unpacked, (".css",)):
                read.update(re.findall(r"var\(\s*(--[A-Za-z0-9-]+)", text))
            scripts = list(files(unpacked, (".mjs", ".js")))
            for text in scripts:
                read.update(re.findall(r"--[A-Za-z0-9-]+", text))
            missing = [v for v in variables("zen-chrome.css.tmpl") if v not in read]
            ok("CSS variables") if not missing else gone(f"Zen no longer reads: {' '.join(missing)}")

            # named in any of its scripts (the developer tools' too) or in its library
            scripts = list(files(unpacked, (".mjs", ".js"), exclude=()))
            with open(f"{zen}/libxul.so", "rb") as f:
                libxul = f.read()
            for name in ("zen.view.window.scheme", "zen.theme.accent-color",
                         "layout.css.prefers-color-scheme.content-override", "browser.display.background_color.dark",
                         "ExtensionStorageSync.sys.mjs", "browser-delayed-startup-finished"):
                if any(name in text for text in scripts) or name.encode() in libxul:
                    ok(name)
                else:
                    gone(f"{name}: nothing in Zen names it")
        if not os.path.exists(f"{zen}/live-theme.js"):
            skip("our script isn't in it (install.sh zen)")
        else:
            source = f"{os.environ.get('DOTFILES') or HOME + '/.dotfiles'}/install/zen"

            def same(a, b):
                try:
                    return filecmp.cmp(a, b, shallow=False)
                except OSError:
                    return False

            if same(f"{source}/live-theme.js", f"{zen}/live-theme.js") and \
                    same(f"{source}/live-theme-prefs.js", f"{zen}/defaults/pref/live-theme.js"):
                ok("our script")
            else:
                gone("our script isn't the repo's: run install.sh zen")

    part("Dark Reader")
    xpi = next(iter(glob.glob(f"{HOME}/.config/zen/**/addon@darkreader.org.xpi", recursive=True, include_hidden=True)
                    + glob.glob(f"{HOME}/.zen/**/addon@darkreader.org.xpi", recursive=True, include_hidden=True)), None)
    if not xpi:
        skip("not in Zen")
    else:
        try:
            with zipfile.ZipFile(xpi) as z:
                schemes = z.read("config/color-schemes.drconf").decode("utf-8", errors="replace")
        except (OSError, KeyError, zipfile.BadZipFile):
            schemes = ""
        # the schemes' blocks, between lines of "=": the name alone on a line, "DARK" or "LIGHT", then the two colours
        blocks = re.split(r"=+\n", schemes)
        for path in palettes:
            palette = data[path]
            scheme = palette.get("darkreader")
            if not scheme:
                continue
            colors = palette.get("colors", {})
            wanted = (f"{'dark' if lib.truthy(palette.get('dark')) else 'light'}"
                      f"background: {colors.get('base')}text: {colors.get('text')}").lower()
            name = os.path.basename(path).removesuffix(".json")
            if any(f"\n{scheme}\n" in f"\n{block}" and wanted in block.replace("\n", "").lower() for block in blocks):
                ok(f"{name}: {scheme}")
            else:
                gone(f"{name}: Dark Reader's {scheme} hasn't these colours, or isn't there")

    return status


if __name__ == "__main__":
    sys.exit(main())
