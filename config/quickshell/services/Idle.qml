pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// When the screens go off and the session locks, for the hub's Power page. hypridle does it (hypr/hypridle.conf): the
// times picked here are in a file it reads, made with the defaults when it's missing, and it's restarted to take them.
Singleton {
    id: root

    readonly property int never: 4000000        // seconds: hypridle has no "never"

    property int screensOff: 600
    property int lockAfter: never

    FileView {
        id: file
        path: Quickshell.env("HOME") + "/.local/state/hypr/idle.conf"
        blockLoading: true
        printErrors: false
        // written by hand, or not there yet
        onLoaded: root.read()
        onLoadFailed: root.write()
    }

    function read() {
        const number = (name, or) => Number(file.text().match(new RegExp("^\\$" + name + "\\s*=\\s*(\\d+)", "m"))?.[1] ?? or);
        screensOff = number("screens_off", 600);
        lockAfter = number("lock_after", never);
    }

    function write() {
        file.setText(`# written by Quickshell (services/Idle.qml): the hub's Power page\n$screens_off = ${screensOff}\n$lock_after = ${lockAfter}\n`);
    }

    function set(what, seconds) {
        root[what] = seconds;
        write();
        restart.restart();
    }

    // once the file is there
    Timer {
        id: restart
        interval: 300
        onTriggered: Quickshell.execDetached(["systemctl", "--user", "restart", "hypridle"])
    }
}
