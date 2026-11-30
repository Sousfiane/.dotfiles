pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick
import qs.services.util

// The TV, as one of the screens. Hyprland's (config/hypr/actions/tv.lua): toggle() turns it on or off and keeps which
// in ~/.local/state/hypr/tv, which this follows; SUPER + T does the same.
Singleton {
    readonly property bool on: stateFile.text().trim() === "on"

    function toggle() {
        Hypr.call("tv", "toggle()");
    }

    FileView {
        id: stateFile
        path: Quickshell.env("HOME") + "/.local/state/hypr/tv"
        blockLoading: true
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
    }
}
