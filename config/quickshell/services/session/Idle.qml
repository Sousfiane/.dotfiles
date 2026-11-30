pragma Singleton
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import QtQuick

// The screens going off and the session locking when idle, with the times of the hub's Power page (kept in
// ~/.local/state/hypr/idle.json). Not while kept awake, nor while something asks for it: over Wayland
// (Hyprland doesn't count the time then), or over D-Bus (local/bin/session-guard, which also locks before sleep).
Singleton {
    id: root

    readonly property int never: 0

    // seconds
    property int screensOff: 600
    property int lockAfter: never

    // the hub's toggle: the screens stay on and nothing locks. Doesn't survive a restart of the shell
    property bool keepAwake: false

    readonly property bool inhibited: keepAwake || asked.text().trim() !== ""

    // ---------- what it does ----------

    // turned off here: the monitor then stays on whatever is asked, to see the input that turns them on again
    property bool off: false

    function screens(on) {
        off = !on;
        Hyprland.dispatch(`hl.dsp.dpms({ action = "${on ? "on" : "off"}" })`);
    }

    // Quickshell's monitor (0.3.2) keeps its first timeout, whatever it's changed to, until it's enabled again: each is
    // turned off and on at a change. Enabled again, it counts from there. (Written out twice: an inline component of
    // it doesn't survive the shell's reloads)
    IdleMonitor {
        property bool changing: false

        enabled: !changing && (root.off || (root.screensOff !== root.never && !root.inhibited))
        timeout: Math.max(1, root.screensOff)
        onTimeoutChanged: {
            changing = true;
            changing = false;
        }
        onIsIdleChanged: {
            if (isIdle)
                root.screens(false);
            else if (root.off)
                root.screens(true);
        }
    }

    IdleMonitor {
        property bool changing: false

        enabled: !changing && root.lockAfter !== root.never && !root.inhibited
        timeout: Math.max(1, root.lockAfter)
        onTimeoutChanged: {
            changing = true;
            changing = false;
        }
        onIsIdleChanged: if (isIdle)
            Lock.lock()
    }

    // ---------- the times ----------

    FileView {
        id: file
        path: Quickshell.env("HOME") + "/.local/state/hypr/idle.json"
        blockLoading: true
        printErrors: false
        // written by hand, or not there yet
        onLoaded: root.read()
        onLoadFailed: root.write()
    }

    function read() {
        let times = {};
        try {
            times = JSON.parse(file.text()) ?? {};
        } catch (e) {
            console.warn("idle.json can't be read, the defaults are used:", e);
        }
        const seconds = (value, or) => Number.isInteger(value) && value >= 0 ? value : or;
        screensOff = seconds(times.screensOff, 600);
        lockAfter = seconds(times.lockAfter, never);
    }

    function write() {
        file.setText(JSON.stringify({
            screensOff: screensOff,
            lockAfter: lockAfter
        }, null, 4) + "\n");
    }

    function set(what, seconds) {
        root[what] = seconds;
        write();
    }

    // ---------- what the session guard was asked ----------

    // a line per reason, empty without any
    FileView {
        id: asked
        path: Quickshell.env("XDG_RUNTIME_DIR") + "/idle-inhibited"
        blockLoading: true
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
    }

    // a file that doesn't exist can't be watched: it's made first, if the guard hasn't yet
    Process {
        running: true
        command: ["sh", "-c", ': >>"$1"', "sh", asked.path]
        onExited: asked.reload()
    }
}
