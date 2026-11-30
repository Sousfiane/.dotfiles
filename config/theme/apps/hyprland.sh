#!/usr/bin/env bash
# Hyprland, and the hyprtoolkit apps (hyprland-dialog, the share picker): hyprtoolkit can only read its
# own format, so ~/.config/hypr/hyprtoolkit.conf is written from the theme; then Hyprland reloads its
# config for its own colours (config/hypr/lib/theme.lua reads the theme itself).

set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/../lib.sh"

theme_load

# ---------- hyprtoolkit ----------

# mapped the way quickshell's Theme.qml uses them: background is Theme.bg (bar, dropdowns), base Theme.surface (rows,
# buttons, inputs), alternate_base a hovered or unfocused input's border, accent Theme.accent and Theme.border
hyprtoolkit() {
    theme_header "#"
    theme_render hyprtoolkit.conf.tmpl
}

theme_write "$HOME/.config/hypr/hyprtoolkit.conf" hyprtoolkit || status=1

if [[ -n ${HYPRLAND_INSTANCE_SIGNATURE:-} ]]; then
    # a signature left from an earlier session (an old tmux) names no running one: the one that runs, then
    hyprctl reload >/dev/null 2>&1 || hyprctl -i 0 reload >/dev/null || status=1
fi

exit $status
