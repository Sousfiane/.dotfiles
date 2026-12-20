pragma Singleton
import Quickshell
import QtQuick
import qs.config
import qs.services.software
import qs.modules.pickers
import qs.modules.network
import qs.modules.bluetooth
import qs.modules.displays
import qs.modules.mixer
import qs.modules.updates
import qs.modules.dotfiles
import qs.modules.hub.settings.pages
import qs.modules.hub.system

// The settings' pages, in the sidebar's order, grouped (after Home and the tools: HubPages). Most are also a panel of their own (the same view): its
// name is the page's id, which its service goes by (Panels.isShown). A new page is an entry here:
//   id, label, icon, tint    its row in the sidebar
//   words                    what else the search finds it by
//   view                     its content; from a picker (Pickers) when it is one
//   fill                     as tall as the window (a list or a grid that scrolls), not its content
//   ownFocus                 it has a search box, which takes the keyboard itself
//   badge                    a count on its row, 0 = none
//   panel                    it's also a panel on the right edge (PagePanels), Theme.sidePanelWidth wide
Singleton {
    readonly property var groups: [
        [
            {
                id: "network",
                label: "Network",
                icon: Icons.web,
                tint: Theme.pine,
                words: "wifi wi-fi ethernet internet connection",
                view: network,
                fill: true,
                panel: true
            },
            {
                id: "bluetooth",
                label: "Bluetooth",
                icon: Icons.bluetooth,
                tint: Theme.pine,
                words: "devices headphones pair",
                view: bluetooth,
                fill: true,
                panel: true
            }
        ],
        [
            {
                id: "displays",
                label: "Displays",
                icon: Icons.shotMonitor,
                tint: Theme.foam,
                words: "screens monitors resolution refresh rate hz scale rotation vrr tv",
                view: displays,
                panel: true
            },
            {
                id: "mixer",
                label: "Sound",
                icon: Icons.volumeHigh,
                tint: Theme.love,
                words: "audio volume mixer output input microphone",
                view: mixer,
                fill: true,
                panel: true
            },
            {
                id: "notifications",
                label: "Notifications",
                icon: Icons.bell,
                tint: Theme.love,
                words: "do not disturb silent toasts mute apps",
                view: notifications
            },
            {
                id: "idle",
                label: "Power",
                icon: Icons.power,
                tint: Theme.foam,
                words: "battery charger charge limit conservation profile saver performance brightness sleep idle lock screens off awake",
                view: idle
            },
            {
                id: "input",
                label: "Mouse & Keyboard",
                icon: Icons.mouse,
                tint: Theme.foam,
                words: "touchpad trackpad pointer speed acceleration scroll natural layout azerty repeat",
                view: input
            }
        ],
        [
            picker("theme", {
                tint: Theme.iris,
                words: "theme palette colors dark light font size dock"
            }),
            picker("wallpaper", {
                tint: Theme.rose,
                words: "background image",
                fill: true,
                ownFocus: true
            }),
            picker("keybinds", {
                tint: Theme.subtle,
                words: "keyboard shortcuts keys",
                fill: true,
                ownFocus: true
            }),
            {
                id: "apps",
                label: "Default Apps",
                icon: Icons.defaultApps,
                tint: Theme.subtle,
                words: "browser files pdf images video music open with",
                view: defaultApps
            },
            {
                id: "rules",
                label: "Window Rules",
                icon: Icons.windowRules,
                tint: Theme.subtle,
                words: "workspace float floating game tearing apps open on",
                view: windowRules
            }
        ],
        [
            {
                id: "updates",
                label: "Updates",
                icon: Icons.update,
                tint: Theme.gold,
                words: "upgrade packages pacman yay aur software",
                view: updates,
                fill: true,
                panel: true,
                badge: Updates.pending
            },
            picker("install", {
                tint: Theme.gold,
                words: "packages apps add aur pacman software",
                fill: true,
                ownFocus: true
            }),
            picker("remove", {
                tint: Theme.gold,
                words: "packages apps uninstall delete software",
                fill: true,
                ownFocus: true
            }),
            {
                id: "dotfiles",
                label: "Dotfiles",
                icon: Icons.git,
                tint: Theme.rose,
                words: "git commit push config",
                view: dotfiles,
                fill: true,
                panel: true,
                badge: Dotfiles.count
            }
        ],
        [
            {
                id: "system",
                label: "System",
                icon: Icons.system,
                tint: Theme.subtle,
                words: "monitor cpu memory gpu disk processes",
                view: system,
                fill: true,
                async: true
            },
            {
                id: "about",
                label: "About",
                icon: Icons.about,
                tint: Theme.subtle,
                words: "machine version kernel information",
                view: about,
                fill: true
            }
        ]
    ]

    readonly property var all: [].concat(...groups)

    // those with a panel of their own, by id: the pages themselves are made again when a badge changes
    readonly property var panels: all.filter(p => p.panel).map(p => p.id)

    function find(id) {
        return all.find(p => p.id === id) ?? null;
    }

    // a picker as a page: its icon, name and view, with what's said here
    function picker(id, page) {
        const p = Pickers.all.find(p => p.id === id);
        return Object.assign({
            id: id,
            label: p.label,
            icon: p.icon,
            view: p.view
        }, page);
    }

    Component {
        id: network
        NetView {}
    }
    Component {
        id: bluetooth
        BtView {}
    }
    Component {
        id: displays
        DisplaysView {}
    }
    Component {
        id: mixer
        MixerView {}
    }
    Component {
        id: notifications
        NotifSettingsView {}
    }
    Component {
        id: idle
        PowerView {}
    }
    Component {
        id: input
        InputView {}
    }
    Component {
        id: defaultApps
        DefaultAppsView {}
    }
    Component {
        id: windowRules
        WindowRulesView {}
    }
    Component {
        id: updates
        UpdatesView {}
    }
    Component {
        id: dotfiles
        DotfilesView {}
    }
    Component {
        id: system
        HubSystem {}
    }
    Component {
        id: about
        HubAbout {}
    }
}
