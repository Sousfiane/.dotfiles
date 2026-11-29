#!/usr/bin/env bash
# kitty: it reads the theme itself (config/kitty/theme.py, through geninclude); every window reloads its
# config on SIGUSR1.
pkill -USR1 -x kitty
(($? <= 1))        # 1: none open
