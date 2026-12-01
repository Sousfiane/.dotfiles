pragma Singleton
import Quickshell
import QtQuick
import qs.config
import qs.modules.hub.settings

// Everything in the hub's sidebar: Home and the tools (Hub.tools), then the settings (SettingsPages, which says
// what a page is made of). Home has no view: the hub keeps it itself (HubView).
Singleton {
    readonly property var groups: [
        [
            {
                id: "home",
                label: "Home",
                icon: Icons.home,
                tint: Theme.gold,
                words: "calendar events weather date media toggles"
            },
            SettingsPages.picker("launcher", {
                tint: Theme.foam,
                words: "applications launch start",
                fill: true,
                ownFocus: true
            }),
            SettingsPages.picker("clipboard", {
                tint: Theme.iris,
                words: "history copy paste",
                fill: true,
                ownFocus: true
            }),
            SettingsPages.picker("screenshot", {
                tint: Theme.love,
                words: "capture region window monitor"
            })
        ],
        ...SettingsPages.groups
    ]

    readonly property var all: [].concat(...groups)

    function find(id) {
        return all.find(p => p.id === id) ?? null;
    }
}
