#!/usr/bin/env bash
# the user's side of the system: the apps' theme, zsh as the shell, the groups apps need; swap in compressed
# memory; and a laptop's kernel options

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

# ---------- swap in compressed memory ----------

# The kernel's defaults are for swapping to a disk. With zram alone (zram-generator, packages/system.txt), swapping costs
# little next to reading a file again: swappiness 180 swaps idle memory out before dropping the files kept in cache, and
# page-cluster 0 reads back only the page asked for, where the default takes 8 at once to spare a disk's seeks. Left
# alone where there's a swap on a disk.
sysctl_conf=/etc/sysctl.d/99-zram.conf
settings=$'vm.swappiness = 180\nvm.page-cluster = 0'
if awk 'NR > 1 && $1 !~ /^\/dev\/zram/ { disk = 1 } END { exit !disk }' /proc/swaps; then
    info "There's a swap on a disk: the swap settings stay as they are"
elif ! pacman -Qq zram-generator &>/dev/null; then
    warn "zram-generator isn't installed (it's in packages/system.txt: run the packages step first)"
elif [[ $(cat "$sysctl_conf" 2>/dev/null) == "$settings" ]]; then
    success "Swap already set for zram"
else
    info "Setting swap for zram"
    sudo tee "$sysctl_conf" <<<"$settings" >/dev/null
    sudo sysctl -q -p "$sysctl_conf"
    success "Swap set for zram"
fi

# ---------- the IdeaPad's kernel options ----------

# For the IdeaPad Slim 3 14AMN8 (82XN) only: another may rely on what they turn off.
#
# thermal.psv=-1: the CPU stayed at its base clock (2.8 GHz for 4.4) once plugged in after waking on battery. On waking,
# the kernel sets its thermal limit again as a share of the highest clock of that moment (cpufreq_update_thermal_limit,
# drivers/acpi/processor_thermal.c): in power saver, which turns boost off, that's the base clock, and boost coming back
# doesn't update it. The option leaves out the slowing down it's for, of no use here: from 50 C, and only looked at on
# booting and waking (the firmware never notifies it). The CPU's own protection stays, and the kernel's shutdown at
# 110 C.
#
# transparent_hugepage=madvise: 2 MB pages only for the programs that ask for them, where Arch's kernel gives them to
# all (always): they take more memory than they use, and there are 7 GB here.
if [[ $(cat /sys/class/dmi/id/product_name 2>/dev/null) == 82XN ]]; then
    cmdline=/etc/kernel/cmdline         # the options of the UKI mkinitcpio builds
    missing=()
    for option in thermal.psv=-1 transparent_hugepage=madvise; do
        if grep -qwF -- "$option" "$cmdline" 2>/dev/null; then
            success "$option already in $cmdline"
        else
            missing+=("$option")
        fi
    done
    if ((${#missing[@]} == 0)); then
        :
    elif [[ -s $cmdline ]] && grep -qs '^default_uki=' /etc/mkinitcpio.d/linux.preset; then
        sudo sed -i "1s/[[:space:]]*\$/ ${missing[*]}/" "$cmdline"
        sudo mkinitcpio -P || fail "The UKI couldn't be built with ${missing[*]}: run sudo mkinitcpio -P again before rebooting"
        success "${missing[*]} added to the kernel's options (from the next boot)"
    else
        warn "No UKI built from $cmdline here: add ${missing[*]} to the kernel's options by hand"
    fi
fi
