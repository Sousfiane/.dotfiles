#!/usr/bin/env bash
# Secure Boot, with keys of our own (sbctl) and systemd-boot in place of GRUB. The kernel is already one signed
# file: mkinitcpio builds a UKI (default_uki in /etc/mkinitcpio.d/linux.preset) that systemd-boot finds in
# /boot/EFI/Linux by itself. This step:
#   1. installs sbctl and makes the keys (in /var/lib/sbctl)
#   2. signs systemd-boot where bootctl takes it from (its .efi.signed copy), then installs it on /boot
#   3. turns the fallback UKI on (a second menu entry, without autodetect, if the first ever fails), signs both
#      and the plain kernel on /boot they're built from
#   4. once the machine has booted through systemd-boot: offers to remove GRUB
#   5. once the firmware is in setup mode: enrolls the keys, Microsoft's kept (-m), then Secure Boot is turned on
#      in the firmware
# Run it again after each reboot it asks for: every part checks before it acts.
#
# Optional, run by name: `install/install.sh secureboot`. Afterwards nothing needs doing by hand: sbctl's
# pacman hook re-signs systemd-boot and the UKIs on every update, its mkinitcpio hook each new UKI, and
# systemd-boot-update.service copies a new systemd-boot to /boot at the next boot.
#
# Microsoft's keys stay because the GPU's firmware (its option ROM, run before any OS) is signed by them: with
# only our keys it may not run, and the screen stays black until the firmware's keys are reset (CMOS clear).
# The NVIDIA driver is fine: Arch's kernel doesn't ask for signed modules.
#
# If a boot is ever refused: turn Secure Boot off in the firmware, boot, then `sudo sbctl verify` lists what
# isn't signed (`sudo sbctl sign -s <file>` signs it). To go back to GRUB: `sudo pacman -S grub`, then
# `sudo grub-install --target=x86_64-efi --efi-directory=/boot --removable` (the old setup lived at the fallback
# path, EFI/BOOT/BOOTX64.EFI) and `sudo grub-mkconfig -o /boot/grub/grub.cfg`.

source "$(dirname "${BASH_SOURCE[0]}")/../lib.sh"

PRESET=/etc/mkinitcpio.d/linux.preset
SDBOOT=/usr/lib/systemd/boot/efi/systemd-bootx64.efi
LOADER_CONF=/boot/loader/loader.conf

ask() {
    user "$1 [y/N]"
    read -r -n 1 key </dev/tty
    echo
    [[ $key == [yY] ]]
}

# ---------- what this needs ----------

[[ -d /sys/firmware/efi ]] || fail "Not booted in UEFI mode: Secure Boot needs it"
esp=$(bootctl --print-esp-path 2>/dev/null) || fail "No EFI system partition found (bootctl --print-esp-path)"
[[ $esp == /boot ]] || fail "The EFI system partition is at $esp, not /boot: this step expects the UKIs on it at /boot/EFI/Linux"
grep -q '^default_uki=' "$PRESET" \
    || fail "mkinitcpio builds no UKI ($PRESET has no default_uki line): set default_uki=\"/boot/EFI/Linux/arch-linux.efi\" there first"
command -v jq &>/dev/null || fail "jq is missing (in packages/desktop.txt: run the packages step)"
[[ -s /etc/kernel/cmdline ]] || fail "/etc/kernel/cmdline is missing or empty: the UKI takes the kernel's options from it"

sudo -v

# ---------- sbctl and the keys ----------

if is_installed sbctl; then
    success "sbctl already installed"
else
    info "Installing sbctl"
    sudo pacman -S --needed --noconfirm sbctl
    success "sbctl installed"
fi

# {"installed", "guid", "setup_mode", "secure_boot", "vendors"}
sbctl_status() {
    sudo sbctl status --json
}

if [[ $(sbctl_status | jq -r .installed) == true ]]; then
    success "The signing keys already exist (/var/lib/sbctl)"
else
    sudo sbctl create-keys
    success "Signing keys made (/var/lib/sbctl): keep a copy somewhere safe, they're needed to sign anything new"
fi

# ---------- systemd-boot ----------

# bootctl copies the .efi.signed file when there's one, for install and for update; sbctl keeps it signed
# (saved in its database, re-signed by its pacman hook when systemd is upgraded)
sudo sbctl sign -s -o "$SDBOOT.signed" "$SDBOOT"
success "systemd-boot signed ($SDBOOT.signed)"

# the fallback UKI: the same kernel with every module, as a second entry
if grep -q "^PRESETS=('default')$" "$PRESET"; then
    sudo sed -i "s/^PRESETS=('default')$/PRESETS=('default' 'fallback')/" "$PRESET"
    success "Fallback UKI turned on ($PRESET)"
fi
grep -q "^PRESETS=.*fallback" "$PRESET" || warn "No fallback UKI ($PRESET has its own PRESETS line): only one boot entry"

if bootctl is-installed &>/dev/null; then
    sudo bootctl update --graceful
    success "systemd-boot already installed (updated if it was older)"
else
    info "Installing systemd-boot on /boot (it becomes the firmware's first boot entry, and EFI/BOOT/BOOTX64.EFI)"
    sudo bootctl install
    success "systemd-boot installed"
fi
sudo systemctl enable --quiet systemd-boot-update.service

# the menu stays hidden (hold Space while booting to see it), the main UKI is the default, and its kernel options
# can't be edited at boot (a UKI under Secure Boot ignores them anyway)
if sudo test -e "$LOADER_CONF" && sudo grep -q "dotfiles" "$LOADER_CONF"; then
    success "systemd-boot's menu already set ($LOADER_CONF)"
else
    sudo tee "$LOADER_CONF" >/dev/null <<'EOF'
# Written by ~/.dotfiles/install/steps/secureboot.sh. Hold Space while booting to see the menu.
default arch-linux.efi
timeout 0
editor no
EOF
    success "systemd-boot's menu set ($LOADER_CONF)"
fi

# ---------- the UKIs ----------

# sbctl's mkinitcpio hook signs each UKI it builds, now that the keys exist
info "Rebuilding the UKIs"
sudo mkinitcpio -P
while IFS= read -r -d '' uki; do
    sudo sbctl sign -s "$uki"
done < <(sudo find /boot/EFI/Linux -maxdepth 1 -name '*.efi' -print0)
success "UKIs built and signed (/boot/EFI/Linux)"

# the plain kernel the linux package copies to /boot: nothing boots it (the UKIs are built from it, ALL_kver in
# the preset), but sbctl verify checks every EFI file on /boot. Signed with -s, sbctl's pacman hook re-signs it
# on each kernel update; removed, mkinitcpio couldn't rebuild the UKIs
while IFS= read -r -d '' kernel; do
    sudo sbctl sign -s "$kernel"
done < <(sudo find /boot -maxdepth 1 -name 'vmlinuz-*' -print0)

# what's left unsigned on /boot (GRUB's files, until it's removed) would be refused once Secure Boot is on
check_signed() {
    unsigned=$(sudo sbctl verify 2>&1 | grep -i "not signed" || true)
    if [[ -n $unsigned ]]; then
        warn "Not signed, refused once Secure Boot is on:\n$unsigned"
    else
        success "Every EFI file on /boot is signed"
    fi
}
check_signed

# ---------- GRUB ----------

boot_status=$(bootctl status 2>/dev/null || true)
booted_by=$(sed -n 's/^ *Product: //p' <<<"$boot_status" | head -n 1)
if [[ $booted_by != systemd-boot* ]]; then
    info "This boot went through ${booted_by:-an unknown boot loader}: reboot once (systemd-boot now), then run this again"
    info "  to remove GRUB and enroll the keys. If systemd-boot fails, the firmware's boot menu still has GRUB's entry"
    exit 0
fi
success "Booted through systemd-boot"

if is_installed grub; then
    if ask "This boot went through systemd-boot. Remove GRUB (the package, /boot/grub, /boot/EFI/GRUB)?"; then
        sudo pacman -Rns --noconfirm grub
        sudo rm -rf /boot/grub /boot/EFI/GRUB
        success "GRUB removed"
        check_signed
    else
        success "GRUB kept"
    fi
fi

# ---------- the keys in the firmware ----------

# whether the firmware's Platform Key is ours: its owner GUID is the one sbctl made the keys with. The PK
# variable is 4 bytes of attributes, then an EFI_SIGNATURE_LIST: a 28-byte header, its own header (usually
# empty), then the entry, which starts with the owner's GUID
pk_is_ours() {
    python3 - "$1" <<'EOF'
import sys, uuid
from pathlib import Path

pk = Path("/sys/firmware/efi/efivars/PK-8be4df61-93ca-11d2-aa0d-00e098032b8c")
try:
    data = pk.read_bytes()[4:]
    header = int.from_bytes(data[20:24], "little")
    owner = uuid.UUID(bytes_le=data[28 + header:28 + header + 16])
except (OSError, ValueError):
    sys.exit(1)  # no PK (setup mode), or not one we can read
sys.exit(0 if str(owner) == sys.argv[1].lower() else 1)
EOF
}

status=$(sbctl_status)
if [[ $(jq -r .secure_boot <<<"$status") == true ]]; then
    success "Secure Boot is on"
    exit 0
fi

if [[ $(jq -r .setup_mode <<<"$status") == true ]]; then
    [[ -z $unsigned ]] || fail "Something on /boot isn't signed (above): sign it (sudo sbctl sign -s <file>) or remove it, then run this again"
    info "The firmware is in setup mode: it takes new keys"
    if ! ask "Enroll our keys, with Microsoft's (the GPU's firmware needs them)?"; then
        success "Keys not enrolled: run this again to enroll them"
        exit 0
    fi
    # sbctl checks the TPM's event log for option ROMs and stops if they'd be refused; then -t (their hashes)
    # may be needed, never --yolo
    sudo sbctl enroll-keys -m
    success "Keys enrolled"
elif pk_is_ours "$(jq -r .guid <<<"$status")"; then
    success "Our keys are already in the firmware"
else
    info "The firmware still has its own keys. To take ours it must be in setup mode:"
    info "  in the firmware's settings, Security / Boot / Secure Boot (the names vary): Secure Boot Mode Custom or Expert,"
    info "  then Reset to Setup Mode, or Clear Secure Boot Keys (not Restore Factory Keys). Save, boot, run this again."
    if ask "Reboot into the firmware's settings now?"; then
        systemctl reboot --firmware-setup
    fi
    exit 0
fi

info "Last part, in the firmware's settings: turn Secure Boot on, save and boot. Then 'sbctl status' says it's on."
if ask "Reboot into the firmware's settings now?"; then
    systemctl reboot --firmware-setup
fi
