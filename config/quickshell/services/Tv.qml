pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// The TV, as one of the screens. Hyprland's (config/hypr/actions/tv.lua): toggle() turns it on or off and keeps which
// in ~/.local/state/hypr/tv, which this follows; SUPER + T does the same.
Singleton {
    readonly property bool on: stateFile.text().trim() === "on"

    function toggle() {
        toggler.running = true;
    }

    FileView {
        id: stateFile
        path: Quickshell.env("HOME") + "/.local/state/hypr/tv"
        blockLoading: true
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
    }

    // a file that doesn't exist can't be watched: it's created first, as "off" (what Hyprland does without it)
    Process {
        running: true
        command: ["sh", "-c", 'mkdir -p "$(dirname "$1")" && { [ -s "$1" ] || echo off > "$1"; }', "sh", stateFile.path]
        onExited: stateFile.reload()
    }

    Process {
        id: toggler
        command: ["hyprctl", "eval", 'require("actions.tv").toggle()']
    }
}
