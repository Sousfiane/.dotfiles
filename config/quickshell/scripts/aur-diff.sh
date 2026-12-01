#!/bin/sh
# What an AUR package's build files change since the version installed, as a diff; the whole PKGBUILD when that
# version isn't among its last commits. For the updates panel (see services/software/UpdateDetails.qml).
#   aur-diff.sh NAME VERSION

name=$1
from=$2

# the repository goes by the package's base (a split package's isn't its name)
base=$(sed -n '/^%BASE%$/{n;p;}' "/var/lib/pacman/local/$name-$from/desc" 2>/dev/null)

work=$(mktemp -d) || exit 1
trap 'rm -rf "$work"' EXIT
trap 'exit 1' HUP INT TERM

# bare: nothing is checked out, only read
export GIT_TERMINAL_PROMPT=0
timeout 60 git clone -q --bare --depth 50 -- "https://aur.archlinux.org/${base:-$name}.git" "$work" 2>/dev/null || exit 1

# a name the AUR doesn't have is an empty repository
git -C "$work" rev-parse -q --verify HEAD >/dev/null || exit 1

# "[epoch:]pkgver-pkgrel", as pacman writes it
version_at() {
    git -C "$work" show "$1:.SRCINFO" 2>/dev/null | awk -F ' = ' '
        $1 ~ /^[ \t]*epoch$/ { epoch = $2 ":" }
        $1 ~ /^[ \t]*pkgver$/ { ver = $2 }
        $1 ~ /^[ \t]*pkgrel$/ { rel = $2 }
        END { print epoch ver "-" rel }'
}

for commit in $(git -C "$work" rev-list HEAD); do
    [ "$(version_at "$commit")" = "$from" ] || continue
    git -C "$work" diff --no-color --no-ext-diff --no-textconv "$commit" HEAD -- . ':(exclude).SRCINFO'
    exit
done

echo "@@ PKGBUILD, whole: $from isn't among the last commits @@"
git -C "$work" show HEAD:PKGBUILD
