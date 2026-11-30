#!/usr/bin/env bash
# Checks the scripts: shellcheck on the shell ones, ruff on the Python ones (.shellcheckrc and ruff.toml at the
# top of the repo), and how Hyprland's and Neovim's Lua is formatted, where stylua is (Mason's). Prints what they
# find; exit 1 when they find something.

set -uo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 1

# the files run by sh or bash, or written for them (the lib.sh, which say so to shellcheck): the tracked ones and
# those new, not ignored. grep -I: no binary file
mapfile -t shell < <(git grep --untracked -IlE -e '^#!.*[/ ](ba)?sh$' -e '^# shellcheck shell=bash$')

status=0
shellcheck "${shell[@]}" || status=1
ruff check --quiet || status=1
if command -v stylua >/dev/null; then
    for lua in config/hypr config/nvim; do
        (cd "$lua" && stylua --check .) || status=1         # each has its stylua.toml
    done
fi
exit $status
