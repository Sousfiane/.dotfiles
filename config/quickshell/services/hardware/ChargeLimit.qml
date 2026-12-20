pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// Charging stopped before full, to spare a battery that's often plugged in: through UPower, which lets the session do it
// without root and remembers it. Where it stops is the firmware's. Not present where the battery can't (or without one).
Singleton {
    id: root

    property var paths: []                       // the batteries that can, as UPower names them
    property bool enabled: false
    readonly property bool present: paths.length > 0

    function set(on) {
        if (!present || writer.running)
            return;
        enabled = on;
        writer.running = true;
    }

    function refresh() {
        if (!writer.running)
            reader.running = true;
    }

    Component.onCompleted: refresh()

    // a line for each battery that can: its path, then true or false
    Process {
        id: reader
        command: ["sh", "-c", 'get() { busctl get-property org.freedesktop.UPower "$1" org.freedesktop.UPower.Device "$2"; }; for p in $(upower -e | grep /battery_); do [ "$(get "$p" ChargeThresholdSupported)" = "b true" ] && echo "$p $(get "$p" ChargeThresholdEnabled | cut -d" " -f2)"; done']
        stdout: StdioCollector {
            onStreamFinished: {
                if (writer.running)
                    return;
                const found = text.trim().split("\n").filter(l => l !== "").map(l => l.split(" "));
                root.paths = found.map(f => f[0]);
                root.enabled = found.length > 0 && found.every(f => f[1] === "true");
            }
        }
    }

    // Off, UPower leaves it charging at the standard speed: fast again, where it can. Read again after, so the switch goes
    // back if it was refused.
    Process {
        id: writer
        command: ["sh", "-c", 'on=$1; shift; for p; do busctl call org.freedesktop.UPower "$p" org.freedesktop.UPower.Device EnableChargeThreshold b "$on" && [ "$on" = false ] && busctl call org.freedesktop.UPower "$p" org.freedesktop.UPower.Device SetChargeStrategy s Fast 2>/dev/null; done', "sh", String(root.enabled), ...root.paths]
        onExited: Qt.callLater(root.refresh)
    }
}
