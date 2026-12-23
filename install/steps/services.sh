#!/usr/bin/env bash
# the services the desktop relies on, enabled for the next boot or login (not started now: starting the
# login screen in the middle of the install would take over the screen)

source "$(dirname "${BASH_SOURCE[0]}")/../lib.sh"

# enable --system|--user <unit, or a unit file's path, which links it in too>
enable() {
    local scope=$1 unit=$2 name=${2##*/} as=()
    [[ $scope == --system ]] && as=(sudo)
    if systemctl "$scope" is-enabled -q "$name" 2>/dev/null; then
        success "$name already enabled"
    else
        "${as[@]}" systemctl "$scope" enable "$unit"
        success "$name enabled"
    fi
}

enable --system NetworkManager.service    # the network panel
enable --system bluetooth.service         # the Bluetooth panel
enable --system power-profiles-daemon.service    # the power profiles (the hub's Power page)
# less backlight in power saver, made up for in the picture (colours a bit off): on a laptop whose screen is on an
# AMD GPU, the only one with this file
panel=(/sys/class/drm/card*-eDP-*/amdgpu/panel_power_savings)
battery=(/sys/class/power_supply/BAT*)
if [[ -e ${panel[0]} && -e ${battery[0]} ]]; then
    actions=$(powerprofilesctl list-actions 2>/dev/null | grep -A2 '^Name: amdgpu_panel_power$' || true)
    if [[ $actions == *'Enabled: True'* ]]; then
        success "panel power saving already on"
    else
        # the daemon only applies and saves it when the profile changes: to another one and back
        profile=$(powerprofilesctl get) || profile=balanced
        other=balanced
        [[ $profile == balanced ]] && other=power-saver
        if powerprofilesctl configure-action amdgpu_panel_power --enable >/dev/null &&
            powerprofilesctl set "$other" && powerprofilesctl set "$profile"; then
            success "panel power saving on (in power saver)"
        else
            warn "panel power saving couldn't be turned on"
        fi
    fi
fi
# the CPU's boost kept after a sleep on battery (a kernel bug, told in the unit): on a laptop with amd_pstate
if [[ -e ${battery[0]} && $(cat /sys/devices/system/cpu/cpufreq/policy0/scaling_driver 2>/dev/null) == amd-pstate* ]]; then
    unit=cpu-boost-resume.service
    if ! cmp -s "$DOTFILES/install/units/$unit" "/etc/systemd/system/$unit"; then
        sudo install -m 644 "$DOTFILES/install/units/$unit" "/etc/systemd/system/$unit"
        sudo systemctl daemon-reload
    fi
    enable --system "$unit"
fi
# GPU clocks and fans (lact, in packages/apps.txt: the install goes on without an app that couldn't be installed)
if systemctl cat lactd.service &>/dev/null; then
    enable --system lactd.service
else
    warn "lactd.service isn't there (lact isn't installed): left out"
fi

# the session's own daemons, as user services: uwsm starts them with the session (graphical-session.target),
# systemd restarts them if they crash, and they stop when it ends
enable --user "$DOTFILES/install/units/session-guard.service"    # locks before sleep
enable --user "$DOTFILES/install/units/quickshell.service"    # the shell, from its unit in the repo
enable --user "$DOTFILES/install/units/clipboard-history.service"
enable --user "$DOTFILES/install/units/bt-agent.service"
# an app, which the install may have gone on without
if [[ -x /usr/bin/easyeffects ]]; then
    enable --user "$DOTFILES/install/units/easyeffects.service"
else
    warn "EasyEffects isn't installed: its service is left out"
fi
# uwsm's app daemon, which is otherwise started by the first app opened, which then waits a second for it (uwsm-app's
# sleep 1). uwsm's unit has no [Install], so nothing to enable: wanted by the session instead
if [[ -L ${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user/graphical-session.target.wants/wayland-wm-app-daemon.service ]]; then
    success "wayland-wm-app-daemon.service already enabled"
else
    systemctl --user add-wants graphical-session.target wayland-wm-app-daemon.service
    success "wayland-wm-app-daemon.service enabled"
fi
enable --user ssh-agent.socket           # holds the SSH keys (SSH_AUTH_SOCK, in config/uwsm/env)

# a key goes in the agent the first time its passphrase is typed, until the end of the session
ssh_config=$(readlink -m "$HOME/.ssh/config")       # the file itself, when it's a link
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

# the login screen: sddm, installed only if there's none (the greeter step replaces it with greetd)
current=$(readlink /etc/systemd/system/display-manager.service 2>/dev/null || true)
if [[ -z $current ]]; then
    yay -S --needed --noconfirm sddm
    enable --system sddm.service
else
    success "login screen already enabled ($(basename "$current"))"
fi
