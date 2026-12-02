# The theme's shared code, imported by its scripts (theme, merge.py, apply.py, check.py, apps/*.py, tmux's
# theme.py): where the theme lives, which palette is current, the merge itself, and what the apps/ scripts write with.
#
#   import lib
#   lib.current()               ~/.local/state/theme/current.json: the whole theme, what the apps read
#   lib.palette_name()          "rose-pine-moon" (merge, and `theme` to switch)
#   lib.merge()                 writes current.json (merge.py says how): its exit code, and why it failed
#   lib.load()                  the merged theme as a dict (the apps/ scripts), or exits when it can't be read
#   lib.write(path, make)       a file written from what a function returns (the apps/ scripts)
#   lib.header(mark)            the note at the top of such a file
#   lib.render(name, theme)     a template of apps/templates, its {{name}}s filled in
#   lib.detach(*cmd)            runs a command in the background, outliving the script
#   lib.run(*cmd)               a program's exit code, its output dropped (127 when it isn't installed)
#
# The scripts find it next to them (apps/ one folder down), through the links into the dotfiles.

import json
import os
import re
import shutil
import subprocess
import sys

HOME = os.path.expanduser("~")
DIR = f"{HOME}/.config/theme"  # theme.json and palettes/ (config/theme in the dotfiles)
# the choices, out of the repo: palette, fonts.json (check.py merges elsewhere)
STATE = os.environ.get("THEME_STATE") or f"{HOME}/.local/state/theme"
CURRENT = f"{STATE}/current.json"  # theme.json + fonts.json + the palette, written by merge()

PROG = os.path.basename(sys.argv[0])

COLORS = ("base", "surface", "overlay", "muted", "subtle", "text", "love", "gold", "rose", "pine", "foam", "iris",
          "highlightLow", "highlightMed", "highlightHigh")
TERMINAL = ("black", "red", "green", "yellow", "blue", "magenta", "cyan", "white")


# ---------- JSON, as jq has it ----------

def read_json(path):
    with open(path, encoding="utf-8") as f:
        return json.load(f)


def dump(value, indent=2):
    """Pretty-printed as jq prints it (--tab: indent="\\t"), without the final newline."""
    return json.dumps(value, indent=indent, ensure_ascii=False)


def tojson(value):
    return json.dumps(value, ensure_ascii=False, separators=(",", ":"))


def tostring(value):
    """A value in a string, as jq's tostring and "\\(...)" put it."""
    return value if isinstance(value, str) else tojson(value)


def kind(value):
    """jq's type."""
    if value is None:
        return "null"
    if isinstance(value, bool):
        return "boolean"
    if isinstance(value, (int, float)):
        return "number"
    if isinstance(value, str):
        return "string"
    return "array" if isinstance(value, list) else "object"


def truthy(value):
    """jq's truth: only null and false are false."""
    return value is not None and value is not False


def get(value, path):
    """jq's getpath: null through what's missing; a TypeError through what isn't an object."""
    for key in path:
        if value is None:
            return None
        if not isinstance(value, dict):
            raise TypeError(f"can't index {kind(value)} with {key}")
        value = value.get(key)
    return value


def write_text(path, text):
    """In one step (a new file renamed over the old), so nothing reads half a file."""
    tmp = f"{path}.tmp"
    try:
        with open(tmp, "w", encoding="utf-8") as f:
            f.write(text)
        os.replace(tmp, path)  # a link there (into the dotfiles, from before) is replaced too, not followed
    except BaseException:
        try:
            os.remove(tmp)
        except OSError:
            pass
        raise


# ---------- the palette and the merge ----------

def palette_name(state=None):
    """The current palette: the state file (written by `theme`), or theme.json's default when it names none or
    one that's gone (renamed, deleted)."""
    try:
        with open(f"{state or STATE}/palette", encoding="utf-8") as f:
            name = "".join(f.readline().split())
    except OSError:
        name = ""
    if not name or not os.path.isfile(f"{DIR}/palettes/{name}.json"):
        try:
            name = read_json(f"{DIR}/theme.json").get("palette")
        except (OSError, ValueError, AttributeError):
            name = None
        name = tostring(name) if truthy(name) else ""
    return name


def _missing(t):
    """What the merged theme lacks, or has wrong, of what the apps can't do without: as "colors.iris"."""
    missing = []

    def want(path, ok):
        try:
            good = ok(get(t, path))
        except (TypeError, KeyError, AttributeError):
            good = False
        if not good:
            missing.append(".".join(path))

    def is_color(name):
        colors = t["colors"]
        if not isinstance(colors, dict) or not isinstance(name, str):
            raise TypeError
        return name in colors

    def text(v):
        return isinstance(v, str) and v != ""

    def number(v):
        return kind(v) == "number"

    def buttons(v):
        items = v.values() if isinstance(v, dict) else v
        if not isinstance(items, (list, type({}.values()))):
            raise TypeError
        return all(isinstance(b, dict) and is_color(b.get("color")) and isinstance(b.get("action"), str)
                   for b in items)

    for c in COLORS:
        want(["colors", c], lambda v: isinstance(v, str) and re.search(r"^#[0-9a-fA-F]{6}$", v))
    for k in ("name", "gtk", "icons"):
        want([k], text)
    want(["dark"], lambda v: isinstance(v, bool))
    # these can be left out
    for k in ("spicetify", "vivid", "darkreader"):
        want([k], lambda v: v is None or text(v))
    want(["gtkColorScheme"], lambda v: v in (None, "default", "prefer-dark", "prefer-light"))
    for f in ("ui", "mono"):
        want(["font", f], text)
    for f in ("uiPixelSize", "monoPointSize", "appPointSize"):
        want(["font", f], number)
    for r in ("small", "medium", "large"):
        want(["radius", r], number)
    for o in ("panel", "control", "terminal"):
        want(["opacity", o], number)
    for b in ("height", "textSize", "textWeight", "padding", "dotSize", "dotGap", "inactiveDotAlpha"):
        want(["titleBar", b], number)
    want(["titleBar", "buttons"], buttons)
    for c in TERMINAL:
        for n in (c, "bright" + c[:1].upper() + c[1:]):
            want(["terminal", n], is_color)
    return missing


def to_lua(value):
    if isinstance(value, dict):
        return "{" + ",".join(f"[{tojson(k)}]={to_lua(v)}" for k, v in value.items()) + "}"
    if isinstance(value, list):
        return "{" + ",".join(to_lua(v) for v in value) + "}"
    return "nil" if value is None else tojson(value)


def merge(state=None):
    """Writes current.json (and current.lua) in `state`: merge.py says how. Returns its exit code (0 written, 1 failed,
    3 nothing changed) and, on a failure, why."""
    state = state or STATE
    out, lua = f"{state}/current.json", f"{state}/current.lua"
    os.makedirs(state, exist_ok=True)

    def empty(path):
        try:
            return os.path.getsize(path) == 0
        except OSError:
            return True

    if empty(f"{state}/palette"):
        try:
            default = read_json(f"{DIR}/theme.json").get("palette")
            with open(f"{state}/palette", "w", encoding="utf-8") as f:
                f.write(f"{tostring(default) if truthy(default) else 'rose-pine'}\n")
        except (OSError, ValueError, AttributeError):
            pass  # theme.json doesn't parse: said below
    if empty(f"{state}/fonts.json"):
        with open(f"{state}/fonts.json", "w", encoding="utf-8") as f:
            f.write("{}\n")

    # the fonts picked; a file that doesn't parse is ignored, as is (below) a value that isn't of theme.json's type
    try:
        fonts = read_json(f"{state}/fonts.json")
    except (OSError, ValueError):
        fonts = None
    if not isinstance(fonts, dict):
        fonts = {}

    name = palette_name(state)
    try:
        t, p = read_json(f"{DIR}/theme.json"), read_json(f"{DIR}/palettes/{name}.json")
        if not isinstance(t, dict) or not isinstance(p, dict):
            raise TypeError
    except (OSError, ValueError, TypeError):
        return 1, f"merge.py: theme.json or palettes/{name}.json doesn't parse: current.json left as it was"

    # (the app font is the shell's when theme.json has none)
    own = dict(t["font"]) if isinstance(t.get("font"), dict) else {}
    if not truthy(own.get("app")):
        own["app"] = own.get("ui")
    font = dict(own)
    font.update((k, v) for k, v in fonts.items() if kind(v) == kind(own.get(k)))
    merged = dict(t)
    merged["font"] = font
    merged.update(p)
    merged["palette"] = name

    missing = _missing(merged)
    if missing:
        return 1, (f"merge.py: theme.json with palettes/{name}.json lacks, or has wrong: {', '.join(missing)}: "
                   "current.json left as it was")

    text = dump(merged)
    try:
        with open(out, encoding="utf-8") as f:
            changed = f.read().rstrip("\n") != text
    except (OSError, ValueError):
        changed = True
    if not changed and os.path.isfile(lua):
        return 3, ""

    # the Lua first, so it's there once current.json says the theme changed
    write_text(lua, f"return {to_lua(merged)}\n")
    if not changed:
        return 3, ""
    write_text(out, text + "\n")
    return 0, ""


def current():
    """The merged theme's path, written first if it isn't there yet (a new machine)."""
    if not os.path.isfile(CURRENT):
        _, problem = merge()
        if problem:
            print(problem, file=sys.stderr)
    return CURRENT


# ---------- what the apps/ scripts write with ----------

def load():
    """What an apps/ script starts with: the merged theme. Without one that can be read, the script stops there: it
    would write its files with no colours in them."""
    path = current()
    try:
        theme = read_json(path)
        ok = isinstance(theme.get("colors"), dict)
    except (OSError, ValueError, AttributeError):
        ok = False
    if not ok:
        sys.exit(f"{PROG}: can't read the theme in {path}")
    return theme


def write(path, make):
    """Writes what the function `make` returns to `path`, in one step so an app never reads half a file. Only once
    it's all there: when `make` fails (a template naming what the theme hasn't), the old file stays."""
    try:
        text = make()
        os.makedirs(os.path.dirname(path), exist_ok=True)
        write_text(path, text)
        return True
    except (OSError, ValueError) as e:
        print(f"{PROG}: {e}\n{PROG}: couldn't write {path}", file=sys.stderr)
        return False


def header(mark):
    """The note at the top of a written file, with that format's comment mark ("/*" is closed on each line): which
    apps/ script writes it."""
    end = " */" if mark == "/*" else ""
    return (f"{mark} Written by ~/.config/theme/apps/{PROG} from ~/.config/theme/theme.json and its palette:{end}\n"
            f"{mark} edit those, since this file is replaced on every theme change.{end}\n\n")


def render(name, theme, extra=None):
    """A template (apps/templates/<name>) filled in from the theme. Fails (ValueError) on a name the theme doesn't
    have, so write() keeps the old file. Named .tmpl, not .css: a CSS formatter would break the {{name}}s
      {{iris}}                   a colour of the palette: #c4a7e7
      {{iris|hex}}               without the #: c4a7e7
      {{font.mono}}              anything else in the theme, by its path
      {{font.appPointSize|+2}}   a number, with some added or (-2) taken away
      {{scheme}}                 "dark" or "light"
      {{other}}                  what `extra` says: render(name, theme, {"other": ...})"""
    with open(f"{DIR}/apps/templates/{name}", encoding="utf-8") as f:
        template = f.read()
    values = {**theme, **theme["colors"], "scheme": "dark" if truthy(theme.get("dark")) else "light", **(extra or {})}

    def filled(match):
        name, flt = match.group("name"), match.group("filter")
        try:
            value = get(values, name.split("."))
        except TypeError:
            value = None
        if not truthy(value):
            raise ValueError(f"nothing named {name} in the theme")
        if flt is None:
            pass
        elif flt == "hex":
            value = value.removeprefix("#") if isinstance(value, str) else value
        elif re.search(r"^[+-][0-9]+$", flt):
            if kind(value) != "number":
                raise ValueError(f"{name} isn't a number, to add to")
            value += int(flt)
            if isinstance(value, float) and value.is_integer():
                value = int(value)  # as jq prints what it worked out
        else:
            raise ValueError(f"no filter named {flt}")
        return tostring(value)

    return re.sub(r"\{\{(?P<name>[^{}|]+)(\|(?P<filter>[^{}]+))?\}\}", filled, template.removesuffix("\n")) + "\n"


QUIET = {"stdin": subprocess.DEVNULL, "stdout": subprocess.DEVNULL, "stderr": subprocess.DEVNULL}


def run(*cmd, **kwargs):
    """A program's exit code, its output dropped (stderr too, with errors=False); 127 when it isn't installed."""
    errors = kwargs.pop("errors", True)
    try:
        return subprocess.run(cmd, stdout=subprocess.DEVNULL, stderr=None if errors else subprocess.DEVNULL,
                              check=False, **kwargs).returncode
    except OSError:
        return 127


def has(program):
    return shutil.which(program) is not None


def detach(*cmd):
    """Runs a command in the background, on its own: one that takes longer than the apps/ script asking for it. As its
    own transient unit, so it's in no one's process group or cgroup: whatever started apply.py (a terminal closed, the
    shell reloading) can go without taking it along. Outside systemd (an install from a tty), just detached."""
    if run("systemd-run", "--user", "--quiet", "--collect", "--", *cmd, errors=False) == 0:
        return
    try:
        subprocess.Popen(cmd, start_new_session=True, **QUIET)
    except OSError:
        pass
