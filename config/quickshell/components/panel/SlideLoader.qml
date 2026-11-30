import Quickshell
import QtQuick
import qs.services.shell

// Loads a window that slides in and out (a dropdown's, the overview's) when it opens and keeps it until its way out
// is over (Panels.closeMs), so closing never cuts the animation short.
LazyLoader {
    id: root

    property bool open: false

    property bool alive: false
    active: alive

    onOpenChanged: {
        if (open) {
            unloadTimer.stop();
            alive = true;
        } else {
            unloadTimer.restart();
        }
    }

    Component.onCompleted: if (open)
        alive = true

    property Timer unloadTimer: Timer {
        interval: Panels.closeMs
        onTriggered: root.alive = false
    }
}
