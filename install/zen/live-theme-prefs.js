// Runs live-theme.js as Zen starts (Firefox's autoconfig). Installed by the dotfiles: install/steps/zen.sh.
// To take it out, this file first: without live-theme.js it would keep Zen from starting.
pref("general.config.filename", "live-theme.js");
pref("general.config.obscure_value", 0);
pref("general.config.sandbox_enabled", false);
