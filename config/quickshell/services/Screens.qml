pragma Singleton
import Quickshell
import Quickshell.Hyprland
import QtQuick

// The monitors to draw on: Quickshell.screens without the placeholder Qt puts in when there are none at all
// (every monitor asleep or unplugged at once: a screen with no name and no size). A window put on it has no
// output (the compositor picks one, "Layershell screen does not correspond to a real screen") and is left
// as a dangling screen when the monitors come back. Every window made per monitor takes its list from here.
Singleton {
    readonly property var real: Quickshell.screens.filter(s => s.name !== "" && s.width > 0)

    // Hyprland's monitor for a screen, or null. Looked up in the live list, not with Hyprland.monitorFor():
    // when the screens wake, the outputs go away and come back, and the object monitorFor() handed out can be
    // dropped while a window still holds it
    function monitorOf(screen) {
        return Hyprland.monitors.values.find(m => m.name === screen?.name) ?? null;
    }
}
