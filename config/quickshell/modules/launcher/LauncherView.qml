import Quickshell
import QtQuick
import qs.config
import qs.services.desktop
import qs.services.launcher
import qs.components.ui

// The app launcher (SUPER + Space): search the installed apps and their actions, Enter starts one.
// = calculates, : finds an emoji, > runs a command, ? searches the web, / opens a file (the modes are
// Launcher's).
// Shown in its own panel and in the hub.
SearchList {
    placeholder: "Apps..."
    hint: Launcher.hint
    // diffed, so typing only adds and removes the rows that changed (icons aren't reloaded)
    model: ScriptModel {
        values: Launcher.results
    }

    onSearched: text => Launcher.query = text
    onAccepted: index => Launcher.launch(Launcher.results[index])

    delegate: SearchRow {
        id: row

        required property var modelData

        text: modelData.name
        detail: modelData.detail ?? ""     // for an action, the app it belongs to
        // a mode's row: its glyph, or the emoji itself
        glyph: modelData.glyph ?? ""
        glyphColor: modelData.run ? Theme.accent : Theme.dim
        glyphSize: modelData.emoji ? Theme.fontSize + 6 : Theme.fontSize + 4
        iconSource: modelData.glyph ? "" : Quickshell.iconPath(modelData.icon, "application-x-executable")
        // pinned to the dock
        badge: !!modelData.entry && !modelData.action && Dock.isPinned(modelData.entry.id) ? Icons.pin : ""

        acceptedButtons: Qt.LeftButton | Qt.RightButton
        // right click pins an app to the dock (or unpins it), or opens a file's folder
        onClicked: mouse => {
            if (mouse.button === Qt.LeftButton)
                Launcher.launch(row.modelData);
            else if (row.modelData.entry)
                Dock.togglePin(row.modelData.entry.id);
            else if (row.modelData.alt)
                Launcher.launchAlt(row.modelData);
        }
    }
}
