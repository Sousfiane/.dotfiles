import Quickshell
import Quickshell.Hyprland
import QtQuick

// Runs something once one of our layers is gone. A layer that holds the keyboard makes Hyprland refuse the focus, and
// as it goes Hyprland focuses the old window again: what moves the focus waits for that.
Scope {
    id: root

    required property string layer          // its namespace
    property int limit: 400                 // ms: run anyway (a quick close may never have had a layer)
    property int settle: 0                  // ms after it closed, for one on every monitor: after the last

    property var pending: null

    function run(fn) {
        pending = fn;
        timer.interval = limit;
        timer.restart();
    }

    function cancel() {
        timer.stop();
        pending = null;
    }

    function go() {
        const fn = pending;
        cancel();
        if (fn)
            fn();
    }

    Timer {
        id: timer
        onTriggered: root.go()
    }

    Connections {
        target: Hyprland

        function onRawEvent(event) {
            if (event.name !== "closelayer" || event.data !== root.layer || !root.pending)
                return;
            if (root.settle > 0) {
                timer.interval = root.settle;
                timer.restart();
            } else {
                root.go();
            }
        }
    }
}
