#!/usr/bin/env python3
# tmux's colours and status bar, from the merged theme (~/.local/state/theme/current.json), which quickshell,
# Hyprland, kitty and Neovim read too. tmux.conf runs this with run-shell, so it applies on start and whenever the
# config is sourced again.
#
#   left:   session name (love while the prefix is pressed)
#   middle: windows, "number  name", iris, the current one gold
#   right:  current folder

import os
import subprocess
import sys

sys.path.insert(0, os.path.expanduser("~/.config/theme"))
import lib

# the colours come from the merged theme (the current palette's)
path = lib.current()
try:
    c = lib.read_json(path)["colors"]
    readable = isinstance(c, dict) and "base" in c
except (OSError, ValueError, KeyError, TypeError):
    readable = False
if not readable:
    subprocess.run(["tmux", "display-message", f"tmux theme: can't read {path}"], check=False)
    sys.exit(0)

# Nerd Font icons
session_icon = ""
window_icon = ""
folder_icon = ""

options = {
    "status": "on",
    "status-style": f"fg={c['pine']},bg={c['base']}",
    "status-left-length": "200",
    "status-right-length": "200",
    "status-left": f"#[fg=#{{?client_prefix,{c['love']},{c['text']}}}]{session_icon} #[fg={c['text']}]#S"
                   f"#[fg={c['text']}]  ",
    "status-right": f"#[fg={c['subtle']}]{folder_icon} #[fg={c['rose']}]#{{b:pane_current_path}}",

    "message-style": f"fg={c['muted']},bg={c['base']}",
    "message-command-style": f"fg={c['base']},bg={c['gold']}",

    "pane-border-style": f"fg={c['highlightHigh']}",
    "pane-active-border-style": f"fg={c['gold']}",
    "display-panes-active-colour": c["text"],
    "display-panes-colour": c["gold"],

    "window-status-style": f"fg={c['iris']},bg={c['base']}",
    "window-status-activity-style": f"fg={c['base']},bg={c['rose']}",
    "window-status-current-style": f"fg={c['gold']},bg={c['base']}",
    "window-status-format": f"#[fg={c['iris']}]#I#[fg={c['iris']},] {window_icon} #[fg={c['iris']}]#W",
    "window-status-current-format": f"#I#[fg={c['gold']},bg=] {window_icon} #[fg={c['gold']},bg=]#W",
    "window-status-separator": " ",

    "clock-mode-colour": c["love"],
    "mode-style": f"bg={c['highlightMed']}",
}

# all in one tmux call
args = []
for name, value in options.items():
    args += ["set-option", "-gq", name, value, ";"]
subprocess.run(["tmux", *args], check=False)
