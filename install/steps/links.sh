#!/usr/bin/env bash
# The symlinks. Where a file goes is where it sits in the repo:
#
#   config/<app>/<entry>      → ~/.config/<app>/<entry>
#   config/<file>             → ~/.config/<file> (a file read from ~/.config itself: xdg-terminals.list,
#                               mimeapps.list)
#   home/<name>               → ~/.<name>
#   local/<folder>/<entry>    → ~/.local/<folder>/<entry>
#
# One level deep: a subfolder is a single link, so files added inside it are live at once; a new entry at
# the top of an app folder needs this step again. Entries starting with "." (editor files like .luarc.json)
# aren't linked, nor what git ignores (Python's __pycache__ next to a script in local/bin), and what an app
# writes into its own config folder stays out of the repo.
#
# Safe to re-run: a correct link is left alone, a link into the repo that's outdated or broken is replaced,
# and a real file is never touched without asking. Links left broken by files removed from the repo go.

source "$(dirname "${BASH_SOURCE[0]}")/../lib.sh"

# every link the layout asks for, as "source<TAB>target": from the files git tracks or would (not those it
# ignores), each cut down to the entry that's linked
plan() {
    local top app entry src dst
    git -C "$DOTFILES" -c core.quotePath=false ls-files -co --exclude-standard config home local |
        while IFS=/ read -r top app entry _; do
            case $top in
                config) src=$app${entry:+/$entry} dst=.config/$src ;;
                home) src=$app dst=.$app entry="" ;;
                local) src=$app/$entry dst=.local/$src ;;
            esac
            [[ $app == .* || $entry == .* ]] && continue
            [[ $top == local && -z $entry ]] && continue
            [[ -e $DOTFILES/$top/$src ]] || continue        # deleted, but still in git's index
            printf '%s\t%s\n' "$DOTFILES/$top/$src" "$HOME/$dst"
        done | sort -u
}

# ---------- a real file in the way ----------

answer_all=""        # set by an uppercase answer: applies to every conflict after it
action=""            # what resolve decided

# what to do with `dst`: skip, backup or overwrite. Any other key skips, so nothing is lost by accident
resolve() {
    local dst=$1 key
    if [[ -n $answer_all ]]; then
        action=$answer_all
        return
    fi
    user "${dst/#$HOME/\~} already exists and isn't a link. [s]kip, [b]ackup, [o]verwrite? (S/B/O: the same for all)"
    read -r -n 1 key </dev/tty
    echo
    case $key in
        b) action=backup ;;
        o) action=overwrite ;;
        S) action=skip answer_all=skip ;;
        B) action=backup answer_all=backup ;;
        O) action=overwrite answer_all=overwrite ;;
        *) action=skip ;;
    esac
}

stuck() {
    warn "skipped ${1/#$HOME/\~}: it couldn't be moved or removed (above)"
    skipped=$((skipped + 1))
}

# deals with something that isn't ours at `dst`; fails when it stays where it is (called with ||, where set -e
# doesn't stop at an error)
conflict() {
    local dst=$1
    resolve "$dst"
    case $action in
        skip)
            warn "skipped ${dst/#$HOME/\~} (left as it is)"
            skipped=$((skipped + 1))
            return 1
            ;;
        backup)
            local backup="$dst.backup"
            [[ -e $backup || -L $backup ]] && backup="$dst.backup.$(date +%Y%m%d%H%M%S)"
            mv "$dst" "$backup" || { stuck "$dst"; return 1; }
            info "moved ${dst/#$HOME/\~} to ${backup/#$HOME/\~}"
            ;;
        overwrite)
            rm -rf "$dst" || { stuck "$dst"; return 1; }
            info "removed ${dst/#$HOME/\~}"
            ;;
    esac
}

# ---------- one link ----------

linked=0 kept=0 skipped=0

link() {
    local src=$1 dst=$2 current

    # a folder above `dst` links into the repo: it's the repo's own file, never moved or deleted
    if [[ ! -L $dst && -e $dst && $(realpath "$dst") == "$DOTFILES"/* ]]; then
        warn "skipped ${dst/#$HOME/\~}: it's a file of the dotfiles itself (a folder above it links into them)"
        skipped=$((skipped + 1))
        return 0
    fi

    if [[ -L $dst ]]; then
        current=$(readlink "$dst")
        if [[ $current == "$src" ]]; then
            kept=$((kept + 1))
            return 0
        fi
        if [[ $current == "$DOTFILES"/* || ! -e $dst ]]; then
            rm "$dst"            # ours, to a file that moved, or broken: just replace it
        else
            conflict "$dst" || return 0
        fi
    elif [[ -e $dst ]]; then
        conflict "$dst" || return 0
    fi

    # -T: never inside a folder that's at `dst`
    if ! mkdir -p "$(dirname "$dst")" || ! ln -sT "$src" "$dst"; then
        warn "skipped ${dst/#$HOME/\~}: it couldn't be linked (above)"
        skipped=$((skipped + 1))
        return 0
    fi
    success "linked ${dst/#$HOME/\~}"
    linked=$((linked + 1))
}

# ---------- links the repo no longer has ----------

clean() {
    local l
    while IFS= read -r -d '' l; do
        [[ $(readlink "$l") == "$DOTFILES"/* ]] || continue
        rm "$l"
        info "removed broken link ${l/#$HOME/\~}"
    done < <(
        find "$HOME" -maxdepth 1 -xtype l -print0
        find "$HOME/.config" -maxdepth 1 -xtype l -print0 2>/dev/null
        find "$HOME/.config" "$HOME/.local" -mindepth 2 -maxdepth 2 -xtype l -print0 2>/dev/null
    )
    return 0
}

# ---------- run ----------

links=$(plan) || fail "git couldn't list the dotfiles' files (above)"
while IFS=$'\t' read -r src dst; do
    link "$src" "$dst"
done <<<"$links"

clean

summary="$linked linked, $kept already in place"
[[ $skipped -gt 0 ]] && summary+=", $skipped skipped"
success "$summary"
