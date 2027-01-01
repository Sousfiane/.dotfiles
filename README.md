# .dotfiles

Arch Linux with Hyprland and a Quickshell desktop.

## Installing

On a fresh Arch, set up with **archinstall**:

- **Profile:** "minimal": the install brings the desktop itself, and the graphics driver for the GPU it finds
- **Audio:** PipeWire • **Bluetooth:** on • **Network:** "Use NetworkManager"

Then, as your user:

```sh
bash <(curl -fsSL https://raw.githubusercontent.com/Sousfiane/.dotfiles/main/install/bootstrap.sh)
```

It clones this repo to `~/.dotfiles` and runs `install/install.sh`, which goes through `install/steps/` in order:

| Step | Does |
|---|---|
| `links` | links the files where their folder says (see below) |
| `pacman` | enables multilib, full system upgrade |
| `yay` | builds the AUR helper |
| `packages` | installs `packages/desktop.txt`, `packages/apps.txt` and the driver for each GPU found (`packages/gpu/nvidia.txt`, `amd.txt`, `intel.txt`; both on a laptop with two), removes `packages/remove.txt` (what archinstall adds that the desktop replaces). A package that can't be installed is named and left out, unless the desktop needs it |
| `services` | enables NetworkManager, Bluetooth, the power profiles and the session's user services (Quickshell, the session guard, the background daemons), turns on the panel's power saving on a laptop with an AMD GPU, and installs sddm when there's no login screen yet |
| `system` | the apps' theme, zsh as the login shell, swap set for zram where it's the only one, and on the IdeaPad Slim 3 14AMN8 two kernel options, from the next boot: one keeps the CPU's boost after a sleep on battery (`thermal.psv=-1`), one saves memory (`transparent_hugepage=madvise`) |

**The repo must live at `~/.dotfiles`:** configs and scripts refer to it there (`$DOTFILES`, set in `home/zprofile`), and `install.sh` refuses to run from anywhere else.

Every step checks before it acts, so running it again is safe. Afterwards:

```sh
~/.dotfiles/install/install.sh links packages   # only some steps (after a git pull)
~/.dotfiles/install/install.sh check            # installed packages vs. the lists
```

Optional steps, by name, from a terminal in the desktop (each script's header has the details):

```sh
~/.dotfiles/install/install.sh plugins          # Hyprland's plugins, through hyprpm: opens by itself at the first login, again after a Hyprland upgrade
~/.dotfiles/install/install.sh calendar         # the Nextcloud calendar: server, user, app password (kept in the keyring)
~/.dotfiles/install/install.sh spicetify        # the Spotify theme, after opening and closing Spotify once
~/.dotfiles/install/install.sh zen              # Zen follows the theme without restarting: a script of ours in the browser, owned by root
~/.dotfiles/install/install.sh greeter          # the login screen in the theme: greetd with a Quickshell greeter, instead of sddm
~/.dotfiles/install/install.sh secureboot       # Secure Boot with our own keys, systemd-boot instead of GRUB: run again after each reboot it asks for
```

Before and after changing something:

```sh
~/.dotfiles/install/test.sh                     # all the checks, on copies: the linters, the QML, what the theme writes, Hyprland's Lua, the session guard
~/.dotfiles/install/test.sh theme               # only one (lint, guard, hypr, qml, theme)
~/.dotfiles/install/tests/theme.sh HEAD~3       # what the theme writes, against an older commit (HEAD otherwise)
```

If the greeter ever fails to come up, Ctrl+Alt+F2 gives a text console, where `uwsm start hyprland.desktop` starts the desktop. To go back to sddm: `sudo systemctl disable greetd && ~/.dotfiles/install/install.sh services`.

## Layout

Where a file sits in the repo is where it goes:

| In the repo | Linked to |
|---|---|
| `config/<app>/<entry>` | `~/.config/<app>/<entry>` |
| `config/<file>` | `~/.config/<file>` (`config/xdg-terminals.list`; `config/mimeapps.list`, the default apps: what Nautilus's "Open With → Set as default" and `gio mime` change is written through the link, into the repo) |
| `home/<name>` | `~/.<name>` (`home/zshrc` → `~/.zshrc`) |
| `local/<folder>/<entry>` | `~/.local/<folder>/<entry>` (`local/bin/theme` → `~/.local/bin/theme`) |

Each entry at the top of an app folder is one link, so a file added inside a subfolder is live at once. A new app folder, or a new file at its top, needs `install.sh links`. Names starting with a dot (editor files) aren't linked.

## Session

The login screen (sddm, or greetd with the Quickshell greeter) starts Hyprland through **uwsm**, which runs the session as systemd units:

- the environment (Wayland backends, NVIDIA variables...) is in `config/uwsm/env`, plus `env-hyprland` for Hyprland only, so every app gets it, D-Bus-activated ones included
- Quickshell (`install/units/quickshell.service`) is a user service, started with the session and restarted if it crashes; it's also the polkit agent (its password prompt) and the idle daemon (`services/session/Idle.qml`: screens off, lock; the times are on the hub's Power page)
- the session guard (`local/bin/session-guard`) is one too: it pauses what's playing and locks before sleep, locks for `loginctl lock-session`, and takes the apps' requests to stay awake (`org.freedesktop.ScreenSaver`, `systemd-inhibit --what=idle`) for Quickshell
- the background daemons (clipboard history, the Bluetooth agent, EasyEffects) are user services too (`install/units`), in the background slice; `hypr/config/autostart.lua` only loads Hyprland's plugins
- uwsm's app daemon starts with the session too, so that the first app opened doesn't wait for it
- apps opened from the keybinds, the launcher and the dock go through `uwsm-app` too, and SUPER + SHIFT + Backspace (or the power menu) ends the session with `uwsm stop`

## Theme

```sh
theme                           # the palettes, the current one marked
theme moon                      # switch (or: theme next)
theme font                      # the fonts: ui (Quickshell), mono (kitty, window titles), app (GTK and Qt)
theme font app "Noto Sans"      # change one; `theme font app size 11`, `theme font app default`
theme apply                     # after editing theme.json or a palette by hand
theme check                     # after an update: what the theme relies on in the apps, and is gone
```

The hub's Appearance page does the same.

- `config/theme/theme.json`: fonts, radii, opacities, the title bar (its measurements and buttons, for hyprbars and for its stand-in over a fullscreen window), icons, the terminal's colours, and the default palette
- `config/theme/palettes/<name>.json`: the colours, and the GTK, spicetify and vivid themes that go with them
- `~/.local/state/theme/`, out of the repo: the palette and fonts picked, and `current.json` (`current.lua` for Hyprland), all of it merged by `config/theme/merge.py`. It's the one file every app reads

A switch runs `config/theme/apply.py`: it merges, then runs each script in `config/theme/apps/`; one that fails is told in a notification and run again, alone, the next time; a script or template that changed is run again too (`theme apply`: all of them, at once). Nautilus, Spotify and Zen change as they run, through a script of ours in each (`local/share/nautilus-python`, `config/spicetify/Extensions/live-theme.js`, `install/zen` with `install.sh zen`); without it they take the theme the next time they open. A new app is a new script there; its header says what it writes and how the app takes the change. Quickshell, Neovim and zsh follow `current.json` by themselves. The files these scripts write aren't in the repo: change `theme.json`, the palette or the script instead.

## Screens: apps cut off at wake

**The bug.** Waking from screen-off, the DisplayPort screens drop their connection for a moment (NVIDIA and the monitors, not the config), sometimes all of them at once. `hypr/actions/displays.lua` then had no screen left on and lit the TV, which went off again as the DPs came back, all within a second. A screen that appears and disappears that fast kills the Wayland apps that are slow to answer: Hyprland deletes the screen as soon as no app holds it, and an app told of it but not yet holding it is disconnected (`wl_registry: error 0: global wl_output (76) is unavailable` in the journal). XWayland goes with it, so Discord, Zen, the portals and EasyEffects die, and an X11 app opened afterwards shows no window. The real fix belongs in Hyprland, which should keep a deleted screen a few seconds for late apps; reported upstream in discussion [#16211](https://github.com/hyprwm/Hyprland/discussions/16211).

**The fix (config side).** After a screen goes, `displays.lua` waits 20 s (`GRACE`) before acting on it:

- the TV, or any screen turned off, comes on only after 20 s with no screen back
- the screens left keep their places 20 s, so they don't move there and back as one blinks out; one back by then comes back where it was

**Where it gets in the way:**

- unplugging or losing the last screen that's on (the TV turned off): 20 s of black before the TV comes on
- a screen unplugged for good leaves its room empty for 20 s; between two screens that are on, the cursor can't cross that gap until the others close up
- start and reload (`theme apply`, input settings) don't wait: a reload while every DP is asleep and unplugged lights the TV at once
- a DP taking just over 20 s to come back (the longest seen is 8 s) lights the TV just before it, and the crash can happen again

**Not covered.** A single DP flapping on its own (DP-2 drops its link for ~1.5 s when it wakes or is replugged), and Hyprland's own `FALLBACK` screen, made when none is left and removed ~0.4 s later, are the same appear-and-disappear; the config can't stop either. Apps cut off again with no TV in the logs means one of these: the fix is then a Hyprland patch or plugin. A monitor setting like "DP deep sleep" off, where a monitor has one, may keep its link up while it sleeps.
