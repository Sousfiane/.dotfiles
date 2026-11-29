#!/usr/bin/env bash
# the user's side of the system: the apps' theme, zsh as the shell

source "$(dirname "${BASH_SOURCE[0]}")/../lib.sh"

# ---------- the theme ----------

# the merged theme every app reads, then each app's own files (config/theme/apply.sh, also run whenever the
# theme changes). First, since nothing may come up without it
"$DOTFILES/config/theme/apply.sh" --force || warn "An app couldn't be themed (above): theme apply tries again"
[[ -f $HOME/.local/state/theme/current.json ]] || fail "The theme couldn't be made"
success "Theme set"

# ---------- zsh as the login shell ----------

zsh_path=$(command -v zsh) || fail "zsh isn't installed (it's in packages/apps.txt: run the packages step first)"
if [[ $(getent passwd "$USER" | cut -d: -f7) == "$zsh_path" ]]; then
    success "zsh already the login shell"
else
    info "Making zsh the login shell (asks for your password)"
    chsh -s "$zsh_path"
    success "zsh is the login shell (from the next login)"
fi
