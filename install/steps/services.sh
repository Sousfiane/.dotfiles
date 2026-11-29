#!/usr/bin/env bash
# the services the desktop relies on, enabled for the next boot or login (not started now: starting the
# login screen in the middle of the install would take over the screen)

source "$(dirname "${BASH_SOURCE[0]}")/../lib.sh"

enable() {
    local unit=$1
    if systemctl is-enabled -q "$unit" 2>/dev/null; then
        success "$unit already enabled"
    else
        sudo systemctl enable "$unit"
        success "$unit enabled"
    fi
}

enable NetworkManager.service    # the network panel
enable bluetooth.service         # the Bluetooth panel
enable lactd.service             # GPU clocks and fans (lact, in packages/apps.txt)

# the session's own daemons, as user services: uwsm starts them with the session (graphical-session.target),
# systemd restarts them if they crash, and they stop when it ends
enable_user() {
    local unit=$1
    if systemctl --user is-enabled -q "$unit" 2>/dev/null; then
        success "$unit already enabled"
    else
        systemctl --user enable "$unit"
        success "$unit enabled"
    fi
}

enable_user hypridle.service           # screens off when idle
enable_user ssh-agent.socket           # holds the SSH keys (SSH_AUTH_SOCK, in config/uwsm/env)

# a key goes in the agent the first time its passphrase is typed, until the end of the session
ssh_config="$HOME/.ssh/config"
if grep -qis '^[[:space:]]*AddKeysToAgent' "$ssh_config"; then
    success "AddKeysToAgent already set in ~/.ssh/config"
else
    # shellcheck disable=SC2174    # the home is there: .ssh is the only folder made
    mkdir -p -m 700 "$HOME/.ssh"
    # at the top: below a Host block it would only count for that host
    { printf 'AddKeysToAgent yes\n'; [[ ! -s $ssh_config ]] || { echo; cat "$ssh_config"; }; } >"$ssh_config.tmp"
    chmod 600 "$ssh_config.tmp"
    mv "$ssh_config.tmp" "$ssh_config"
    success "AddKeysToAgent set in ~/.ssh/config"
fi

# Quickshell, from its unit in the repo (install/units): `enable` with a path links it in, then enables it
shell_unit="$DOTFILES/install/units/quickshell.service"
if systemctl --user is-enabled -q quickshell.service 2>/dev/null; then
    success "quickshell.service already enabled"
else
    systemctl --user enable "$shell_unit"
    success "quickshell.service enabled (restarted if it crashes)"
fi

# the login screen: sddm, installed only if there's none (the greeter step replaces it with greetd)
current=$(readlink /etc/systemd/system/display-manager.service 2>/dev/null || true)
if [[ -z $current ]]; then
    yay -S --needed --noconfirm sddm
    enable sddm.service
else
    success "login screen already enabled ($(basename "$current"))"
fi
