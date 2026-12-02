#!/usr/bin/env python3
# kitty: it reads the theme itself (config/kitty/theme.py, through geninclude); every window reloads its
# config on SIGUSR1.

import subprocess
import sys

try:
    code = subprocess.run(["pkill", "-USR1", "-x", "kitty"], check=False).returncode
except OSError:
    code = 127
sys.exit(0 if code <= 1 else 1)  # 1: none open
