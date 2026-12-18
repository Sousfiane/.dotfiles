pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick
import qs.services.util

// The laptop's own screen's brightness, for the brightness keys, the OSD and the hub's Power page: read from the kernel,
// set through logind, which lets the session do it without root. A screen on a cable has none here.
Singleton {
    id: root

    property string device: ""
    property int max: 0
    property real value: 0                       // 0..1
    readonly property bool present: device !== "" && max > 0

    readonly property real step: 0.05
    readonly property real min: 0.05             // never all dark

    // the OSD listens to it: the keys only, the page has its slider
    signal changed

    function set(to) {
        if (!present)
            return;
        value = Math.max(min, Math.min(1, Math.round(to * 100) / 100));
        if (writer.running)
            writer.again = true;
        else
            writer.running = true;
    }

    function adjust(delta) {
        set(value + delta);
    }

    function refresh() {
        reader.running = true;
    }

    Component.onCompleted: refresh()

    Process {
        id: reader
        command: ["sh", "-c", 'for d in /sys/class/backlight/*; do [ -e "$d/brightness" ] && echo "${d##*/} $(cat "$d/brightness") $(cat "$d/max_brightness")" && break; done']
        stdout: StdioCollector {
            onStreamFinished: {
                const [name, now, most] = text.trim().split(" ");
                root.max = Number(most) || 0;
                root.device = name ?? "";
                if (root.present && !writer.running)
                    root.value = Math.round(Number(now) / root.max * 100) / 100;
            }
        }
    }

    // one at a time: a drag asks for many, only the last one counts
    Process {
        id: writer
        property bool again: false

        command: ["busctl", "call", "org.freedesktop.login1", "/org/freedesktop/login1/session/auto", "org.freedesktop.login1.Session", "SetBrightness", "ssu", "backlight", root.device, String(Math.round(root.value * root.max))]
        onExited: {
            if (!again)
                return;
            again = false;
            Qt.callLater(() => running = true);
        }
    }

    // the brightness keys (hypr/config/binds/media.lua)
    BindTarget {
        target: "brightness"

        function up(): void {
            root.adjust(root.step);
            if (root.present)
                root.changed();
        }
        function down(): void {
            root.adjust(-root.step);
            if (root.present)
                root.changed();
        }
    }
}
