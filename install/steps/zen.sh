#!/usr/bin/env bash
# Zen follows the theme without restarting: install/zen/live-theme.js, which Zen runs as it starts (Firefox's
# autoconfig), in its own folder. It runs with all the browser's rights, so it's root's: what's in the home can't
# change it. Read it before installing it, and after it changes.
#
# Optional, by name: `install/install.sh zen`. Again after live-theme.js changes; Zen then takes it the next time it
# starts. A Zen update leaves the two files where they are. To take them out, in this order (without the first the
# second does nothing, without the second Zen doesn't start):
#   sudo rm /opt/zen-browser-bin/defaults/pref/live-theme.js /opt/zen-browser-bin/live-theme.js

source "$(dirname "${BASH_SOURCE[0]}")/../lib.sh"

ZEN=/opt/zen-browser-bin
FROM="$INSTALL_DIR/zen"

[[ -x $ZEN/zen-bin ]] || fail "Zen isn't in $ZEN (zen-browser-bin, in packages/apps.txt: run the packages step)"

# only one autoconfig script can run: another one isn't replaced
other=$(grep -ls 'general\.config\.filename' "$ZEN"/defaults/pref/*.js | grep -vxF "$ZEN/defaults/pref/live-theme.js" || true)
[[ -z $other ]] || fail "Zen already runs another script at its start ($other): left as it is"

# one that doesn't parse would keep Zen from starting
command -v node &>/dev/null || fail "node is missing, to check the script with (nodejs, in packages/apps.txt)"
for f in live-theme.js live-theme-prefs.js; do
    node --check "$FROM/$f" || fail "$f doesn't parse (above): nothing installed"
done

if cmp -s "$FROM/live-theme.js" "$ZEN/live-theme.js" && cmp -s "$FROM/live-theme-prefs.js" "$ZEN/defaults/pref/live-theme.js"; then
    success "Zen's script already installed"
    exit 0
fi

# the script first: Zen looks for it as soon as the prefs name it
sudo install -o root -g root -m 644 "$FROM/live-theme.js" "$ZEN/live-theme.js"
sudo install -o root -g root -m 644 "$FROM/live-theme-prefs.js" "$ZEN/defaults/pref/live-theme.js"
success "Zen's script installed: it follows the theme from its next start"
