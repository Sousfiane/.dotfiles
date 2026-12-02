#!/usr/bin/env python3
# tmux: it reads the theme itself (config/tmux/theme.py, which also lays out the status bar) when its config
# is sourced, so a running server sources it again.

import os
import subprocess
import sys

try:
    if subprocess.run(["tmux", "info"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, check=False).returncode == 0:
        sys.exit(subprocess.run(["tmux", "source-file", os.path.expanduser("~/.config/tmux/tmux.conf")], check=False).returncode)
except OSError:
    pass  # not installed
