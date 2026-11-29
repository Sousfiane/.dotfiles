#!/usr/bin/env bash
# tmux: it reads the theme itself (config/tmux/theme.sh, which also lays out the status bar) when its config
# is sourced, so a running server sources it again.
if tmux info &>/dev/null; then
    tmux source-file "$HOME/.config/tmux/tmux.conf"
fi
exit 0
