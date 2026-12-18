pragma Singleton
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import qs.services.hardware
import qs.services.software
import qs.services.util

// The screens going off, the session locking a while after them (GNOME's and macOS's grace: woken within it, no
// password) and suspending when idle, with the times of the hub's Power page (kept with the shell's state), the battery's
// its own. Not while kept awake, nor while something asks for it: over Wayland
// (Hyprland doesn't count the time then), or over D-Bus (local/bin/session-guard, which also locks before sleep).
Singleton {
    id: root

    readonly property int never: 0

    // seconds
    property int screensOff: 600
    property int suspendAfter: never
    // the same, on battery
    property int screensOffBattery: 300
    property int suspendAfterBattery: 900
    // the ones that count now
    readonly property int screensOffNow: Battery.onBattery ? screensOffBattery : screensOff
    readonly property int suspendAfterNow: Battery.onBattery ? suspendAfterBattery : suspendAfter
    // after the screens went off for being idle: 0 at once, lockNever not at all (nor without the screens going off)
    readonly property int lockNever: -1
    property int lockDelay: 0

    // the hub's toggle: the screens stay on and nothing locks. Doesn't survive a restart of the shell
    property bool keepAwake: false

    readonly property bool inhibited: keepAwake || asked.text().trim() !== ""

    // ---------- what it does ----------

    // turned off here: the monitor then stays on whatever is asked, to see the input that turns them on again
    property bool off: false

    function screens(on) {
        off = !on;
        Hypr.dpms(on);
    }

    // Quickshell's monitor (0.3.2) keeps its first timeout, whatever it's changed to, until it's enabled again: each is
    // turned off and on at a change. Enabled again, it counts from there. (Written out twice: an inline component of
    // it doesn't survive the shell's reloads)
    IdleMonitor {
        property bool changing: false

        enabled: !changing && (root.off || (root.screensOffNow !== root.never && !root.inhibited))
        timeout: Math.max(1, root.screensOffNow)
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

        enabled: !changing && root.screensOffNow !== root.never && root.lockDelay !== root.lockNever && !root.inhibited
        timeout: Math.max(1, root.screensOffNow + root.lockDelay)
        onTimeoutChanged: {
            changing = true;
            changing = false;
        }
        onIsIdleChanged: if (isIdle)
            Lock.lock()
    }

    IdleMonitor {
        property bool changing: false

        enabled: !changing && root.suspendAfterNow !== root.never && !root.inhibited
        timeout: Math.max(1, root.suspendAfterNow)
        onTimeoutChanged: {
            changing = true;
            changing = false;
        }
        // the session guard locks before it sleeps; not in the middle of an update
        onIsIdleChanged: if (isIdle && !Updates.updating)
            Quickshell.execDetached(["systemctl", "suspend"])
    }

    // ---------- the times ----------

    JsonFile {
        id: file
        path: Quickshell.statePath("idle.json")
    }

    Component.onCompleted: {
        const times = file.load({}) ?? {};
        const seconds = (value, or) => Number.isInteger(value) && value >= 0 ? value : or;
        screensOff = seconds(times.screensOff, screensOff);
        suspendAfter = seconds(times.suspendAfter, suspendAfter);
        screensOffBattery = seconds(times.screensOffBattery, screensOffBattery);
        suspendAfterBattery = seconds(times.suspendAfterBattery, suspendAfterBattery);
        if (Number.isInteger(times.lockDelay) && times.lockDelay >= lockNever)
            lockDelay = times.lockDelay;
        // before the delay, a time of its own: what's left of it after the screens
        else if (Number.isInteger(times.lockAfter))
            lockDelay = times.lockAfter > 0 ? Math.max(0, times.lockAfter - screensOff) : lockNever;
    }

    function set(what, value) {
        root[what] = value;
        file.save({
            screensOff: screensOff,
            suspendAfter: suspendAfter,
            screensOffBattery: screensOffBattery,
            suspendAfterBattery: suspendAfterBattery,
            lockDelay: lockDelay
        });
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
