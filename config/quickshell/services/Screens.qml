pragma Singleton
import Quickshell
import QtQuick

// The monitors to draw on: Quickshell.screens without the placeholder Qt puts in when there are none at all
// (every monitor asleep or unplugged at once: a screen with no name and no size). A window put on it has no
// output (the compositor picks one, "Layershell screen does not correspond to a real screen") and is left
// as a dangling screen when the monitors come back. Every window made per monitor takes its list from here.
Singleton {
    readonly property var real: Quickshell.screens.filter(s => s.name !== "" && s.width > 0)
}
