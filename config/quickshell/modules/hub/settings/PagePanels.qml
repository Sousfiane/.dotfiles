import Quickshell
import QtQuick
import qs.components.panel

// The settings' pages that are also a panel on the right edge (the bar's icons, the keys of hypr/config/binds/menus.lua).
Variants {
    model: SettingsPages.panels

    DropdownPanel {
        required property string modelData
        readonly property var page: SettingsPages.find(modelData)

        name: modelData
        edge: "right"
        cardWidth: page?.panelWidth ?? 0
        content: page?.view ?? null
    }
}
