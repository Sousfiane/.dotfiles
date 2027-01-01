#!/usr/bin/env bash
# the user's side of the system: the apps' theme, zsh as the shell, the groups apps need; and a laptop's kernel option

source "$(dirname "${BASH_SOURCE[0]}")/../lib.sh"

# ---------- the theme ----------

# the merged theme every app reads, then each app's own files (config/theme/apply.py, also run whenever the
# theme changes). First, since nothing may come up without it
"$DOTFILES/config/theme/apply.py" --force || warn "An app couldn't be themed (above): theme apply tries again"
[[ -f $HOME/.local/state/theme/current.json ]] || fail "The theme couldn't be made"
success "Theme set"

# ---------- zsh as the login shell ----------

zsh_path=$(command -v zsh) || fail "zsh isn't installed (it's in packages/apps.txt: run the packages step first)"
if [[ $(getent passwd "$USER" | cut -d: -f7) == "$zsh_path" ]]; then
    success "zsh already the login shell"
else
    info "Making zsh the login shell"
    sudo chsh -s "$zsh_path" "$USER"
    success "zsh is the login shell (from the next login)"
fi

# ---------- the groups apps need ----------

# gamemode: GameMode's system changes (the CPU's performance governor, split_lock_mitigate off) go through polkit, which
# refuses them to everyone but this group (the package's gamemode.rules); without it, only the game's priority applies.
# realtime: real-time priority and locked memory for audio (realtime-privileges' limits), for REAPER and Wine's audio
# threads at low latency
for group in gamemode realtime; do
    if ! getent group "$group" >/dev/null; then
        warn "No $group group (its package isn't installed: run the packages step first)"
    elif grep -qw "$group" <<<"$(id -nG "$USER")"; then
        success "Already in the $group group"
    else
        info "Adding $USER to the $group group"
        sudo usermod -aG "$group" "$USER"
        success "In the $group group (from the next login)"
    fi
done

# ---------- the IdeaPad's CPU boost ----------

# On the IdeaPad Slim 3 14AMN8 (82XN), the CPU stayed at its base clock (2.8 GHz for 4.4) once plugged in after waking on
# battery. On waking, the kernel sets its thermal limit again as a share of the highest clock of that moment
# (cpufreq_update_thermal_limit, drivers/acpi/processor_thermal.c): in power saver, which turns boost off, that's the
# base clock, and boost coming back doesn't update it. thermal.psv=-1 leaves out the slowing down it's for, of no use
# here: from 50 C, and only looked at on booting and waking (the firmware never notifies it). The CPU's own protection
# stays, and the kernel's shutdown at 110 C. For this model only: another may rely on it.
if [[ $(cat /sys/class/dmi/id/product_name 2>/dev/null) == 82XN ]]; then
    option=thermal.psv=-1
    cmdline=/etc/kernel/cmdline         # the options of the UKI mkinitcpio builds
    if grep -qwF -- "$option" "$cmdline" 2>/dev/null; then
        success "$option already in $cmdline"
    elif [[ -s $cmdline ]] && grep -qs '^default_uki=' /etc/mkinitcpio.d/linux.preset; then
        sudo sed -i "1s/[[:space:]]*\$/ $option/" "$cmdline"
        sudo mkinitcpio -P || fail "The UKI couldn't be built with $option: run sudo mkinitcpio -P again before rebooting"
        success "$option added to the kernel's options (from the next boot)"
    else
        warn "No UKI built from $cmdline here: add $option to the kernel's options by hand"
    fi
fi
