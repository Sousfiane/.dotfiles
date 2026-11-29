#!/usr/bin/env bash
# the packages: everything in desktop.txt and apps.txt, the driver for each GPU found (gpu/), then out with what
# remove.txt names. One that can't be installed (renamed, gone, its AUR build broken) doesn't keep the others out: it's
# named at the end, and only a missing package of the desktop's own (from the repos) stops the install

source "$(dirname "${BASH_SOURCE[0]}")/../lib.sh"

mapfile -t wanted < <(wanted_packages)

gpus=$(gpu_vendors | paste -sd " ")
if [[ -n $gpus ]]; then
    info "GPU: $gpus (its driver from packages/gpu)"
else
    warn "No NVIDIA, AMD or Intel GPU found: no graphics driver installed (a VM uses Mesa, which comes as a dependency)"
fi

trap 'exit 130' INT          # ctrl+c ends the step, not only the package being installed

# all at once, or when that fails each one that's still missing on its own
install_all() {
    local p
    [[ $# -gt 0 ]] || return 0
    yay -S --needed --noconfirm "$@" && return 0
    warn "They couldn't all be installed together (above): one by one"
    for p in "$@"; do
        is_installed "$p" || yay -S --needed --noconfirm "$p" || warn "$p couldn't be installed (above)"
    done
}

# the repos' first, on their own: nothing in the AUR can keep them out
sorted=$(printf '%s\n' "${wanted[@]}" | sort -u)
in_repos=$(pacman -Slq | sort -u)
mapfile -t repo < <(comm -12 <(echo "$sorted") <(echo "$in_repos"))
mapfile -t aur < <(comm -23 <(echo "$sorted") <(echo "$in_repos"))

info "Installing ${#wanted[@]} packages (already installed ones are skipped)"
install_all "${repo[@]}" || true
install_all "${aur[@]}" || true

apps=$(read_list apps.txt)
missing=() needed=()
for p in "${wanted[@]}"; do
    is_installed "$p" && continue
    missing+=("$p")
    if ! grep -qxF -- "$p" <<<"$apps" && grep -qxF -- "$p" <<<"$in_repos"; then
        needed+=("$p")
    fi
done
[[ ${#needed[@]} -eq 0 ]] || fail "The desktop needs these, which couldn't be installed (above): ${needed[*]}"
if [[ ${#missing[@]} -eq 0 ]]; then
    success "Packages installed"
else
    warn "Packages installed, except: ${missing[*]} (install.sh packages tries again)"
fi

# What came in as a dependency (of archinstall's nm-applet, say) and is listed here is wanted for itself:
# mark it so. `--needed` above skipped it, and the removals below would otherwise take it along.
mapfile -t present < <(comm -12 <(echo "$sorted") <(pacman -Qq | sort))
sudo pacman -D --asexplicit "${present[@]}" >/dev/null

mapfile -t remove < <(read_list remove.txt | while read -r p; do
    if is_installed "$p"; then echo "$p"; fi
done)

if [[ ${#remove[@]} -eq 0 ]]; then
    success "Nothing to remove"
else
    info "Removing what the desktop replaces: ${remove[*]}"
    if sudo pacman -Rns --noconfirm "${remove[@]}"; then
        success "Removed"
    else
        warn "They couldn't be removed (above: something else needs one): left installed"
    fi
fi
