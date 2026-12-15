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
# the motion shared by Hyprland (hypr/config/animations.lua) and the shell (quickshell/config/Motion.qml): cubic béziers
# [x1, y1, x2, y2], durations in milliseconds
MOTION_CURVES = ("move", "enter", "exit", "spring")
MOTION_DURATIONS = ("fast", "normal", "out", "resize", "slow", "barIn", "barOut", "spring")


# ---------- JSON ----------

def read_json(path):
    with open(path, encoding="utf-8") as f:
        return json.load(f)


def dump(value, indent=2):
    """Pretty-printed as jq prints it (--tab: indent="\\t"), without the final newline."""
    return json.dumps(value, indent=indent, ensure_ascii=False)


def tostring(value):
    """A value in a template: a string as it is, anything else as JSON."""
    return value if isinstance(value, str) else json.dumps(value, ensure_ascii=False)


def number(value):
    return isinstance(value, (int, float)) and not isinstance(value, bool)


def same_kind(a, b):
    """Both numbers, or of the same type: a font picked must be what theme.json has there."""
    return number(a) and number(b) or type(a) is type(b)


def get(value, path):
    """The value at a path of keys ("font", "mono"), None when it isn't there."""
    for key in path:
        if not isinstance(value, dict):
            return None
        value = value.get(key)
    return value


def write_text(path, text):
    """In one step (a new file renamed over the old), so nothing reads half a file."""
    with open(f"{path}.tmp", "w", encoding="utf-8") as f:
        f.write(text)
    os.replace(f"{path}.tmp", path)  # a link there (into the dotfiles, from before) is replaced too, not followed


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
            name = str(read_json(f"{DIR}/theme.json").get("palette") or "")
        except (OSError, ValueError, AttributeError):
            name = ""
    return name


def _missing(t):
    """What the merged theme lacks, or has wrong, of what the apps can't do without: as "colors.iris"."""
    colors = t.get("colors") if isinstance(t.get("colors"), dict) else {}

    def text(v):
        return isinstance(v, str) and v != ""

    def color_name(v):
        return isinstance(v, str) and v in colors

    def buttons(v):
        return isinstance(v, list) and all(
            isinstance(b, dict) and color_name(b.get("color")) and isinstance(b.get("action"), str) for b in v)

    rules = [(f"colors.{c}", lambda v: isinstance(v, str) and re.fullmatch(r"#[0-9a-fA-F]{6}", v)) for c in COLORS]
    rules += [(k, text) for k in ("name", "gtk", "icons", "font.ui", "font.mono")]
    rules.append(("dark", lambda v: isinstance(v, bool)))
    rules += [(k, lambda v: v is None or text(v)) for k in ("spicetify", "vivid", "darkreader")]  # can be left out
    rules.append(("gtkColorScheme", lambda v: v in (None, "default", "prefer-dark", "prefer-light")))
    rules += [(k, number) for k in ("font.uiPixelSize", "font.monoPointSize", "font.appPointSize",
                                    "radius.small", "radius.medium", "radius.large",
                                    "opacity.panel", "opacity.control", "opacity.terminal",
                                    "titleBar.height", "titleBar.textSize", "titleBar.textWeight", "titleBar.padding",
                                    "titleBar.dotSize", "titleBar.dotGap", "titleBar.inactiveDotAlpha")]
    rules.append(("titleBar.buttons", buttons))
    # the window classes Hyprland's binds and rules and the shell both go by: the floating terminal's (SUPER + SHIFT +
    # Return, the shell's terminals)
    rules.append(("classes.floatingTerminal", text))
    rules += [(f"motion.curves.{c}", lambda v: isinstance(v, list) and len(v) == 4 and all(number(n) for n in v))
              for c in MOTION_CURVES]
    rules += [(f"motion.durations.{d}", number) for d in MOTION_DURATIONS]
    rules += [(f"terminal.{n}", color_name) for c in TERMINAL for n in (c, f"bright{c.capitalize()}")]
    return [path for path, ok in rules if not ok(get(t, path.split(".")))]


def to_lua(value):
    if isinstance(value, dict):
        return "{" + ",".join(f"[{json.dumps(k, ensure_ascii=False)}]={to_lua(v)}" for k, v in value.items()) + "}"
    if isinstance(value, list):
        return "{" + ",".join(to_lua(v) for v in value) + "}"
    return "nil" if value is None else json.dumps(value, ensure_ascii=False)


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
            write_text(f"{state}/palette", f"{read_json(f'{DIR}/theme.json').get('palette') or 'rose-pine'}\n")
        except (OSError, ValueError, AttributeError):
            pass  # theme.json doesn't parse: said below
    if empty(f"{state}/fonts.json"):
        write_text(f"{state}/fonts.json", "{}\n")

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
    font = dict(t["font"]) if isinstance(t.get("font"), dict) else {}
    font["app"] = font.get("app") or font.get("ui")
    font |= {k: v for k, v in fonts.items() if same_kind(v, font.get(k))}
    merged = t | {"font": font} | p | {"palette": name}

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
    values = theme | theme["colors"] | {"scheme": "dark" if theme.get("dark") else "light"} | (extra or {})

    def filled(match):
        name, flt = match.group("name"), match.group("filter")
        value = get(values, name.split("."))
        if value is None:
            raise ValueError(f"nothing named {name} in the theme")
        if flt == "hex" and isinstance(value, str):
            value = value.removeprefix("#")
        elif flt and re.fullmatch(r"[+-][0-9]+", flt) and number(value):
            value += int(flt)
        elif flt:
            raise ValueError(f"{{{{{name}|{flt}}}}}: no such filter, or not for that value")
        return tostring(value)

    return re.sub(r"\{\{(?P<name>[^{}|]+)(\|(?P<filter>[^{}]+))?\}\}", filled, template.removesuffix("\n")) + "\n"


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
        subprocess.Popen(cmd, start_new_session=True, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
                         stderr=subprocess.DEVNULL)
    except OSError:
        pass
