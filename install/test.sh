#!/usr/bin/env bash
# The checks to run before and after a change: the linters (lint.sh) and each test in tests/. Nothing they do
# touches the desktop: what they run, they run on copies, in a folder of their own.
#
#   test.sh             all of them
#   test.sh qml theme   only those (lint too, by its name)
#
# Exit 1 when one fails.

set -uo pipefail

dir="$(dirname "${BASH_SOURCE[0]}")"

names=("$@")
if [[ $# -eq 0 ]]; then
    names=(lint)
    for t in "$dir"/tests/*.sh; do
        t=${t##*/}
        names+=("${t%.sh}")
    done
fi

status=0
for name in "${names[@]}"; do
    script="$dir/tests/$name.sh"
    [[ $name == lint ]] && script="$dir/lint.sh"
    if [[ ! -x $script ]]; then
        echo "test.sh: no test named '$name'" >&2
        exit 1
    fi
    printf '\033[1m==> %s\033[0m\n' "$name"
    if "$script"; then
        echo "  ok"
    else
        echo "  FAILED"
        status=1
    fi
done
exit $status
