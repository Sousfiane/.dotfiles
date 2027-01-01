pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick
import qs.config
import qs.services.shell
import qs.services.util

// lockscreen state. Lock from anywhere with Lock.lock() or `qs ipc call lock lock`;
// only a correct password (modules/lock) unlocks it.
// Each screen is captured first, so the lockscreen can fade in over the desktop and back out to it.
//
// Locked survives the shell restarting (a crash, `systemctl --user restart quickshell`, a reload): while
// locked, $XDG_RUNTIME_DIR/qs-locked exists, and a shell that starts and finds it locks again at once. In
// between, Hyprland keeps the session locked by itself and lets the new shell take the lock over
// (misc.allow_session_lock_restore, hypr/config/misc.lua). The runtime dir is emptied at logout, so a new session
// never starts locked.
Singleton {
    id: root

    property bool locked: false
    property bool capturing: false

    // the lockscreen is on every screen, its fade over: only then may the computer sleep, or it would wake up on the
    // desktop's screenshot, still fading (local/bin/session-guard). By screen name, told by modules/lock
    property var drawn: ({})
    readonly property bool shown: locked && Screens.real.every(s => drawn[s.name] === true)

    function setDrawn(screenName, is) {
        drawn = Object.assign({}, drawn, {
            [screenName]: is
        });
    }

    function lock() {
        if (locked || capturing)
            return;
        capturing = true;
        // an open dropdown slides away first, so it is not in the screenshot
        Panels.closeThen(capture);
    }

    function shotPath(screenName) {
        return Quickshell.env("XDG_RUNTIME_DIR") + "/qs-lock-" + screenName + ".png";
    }

    function capture() {
        shot.command = ["sh", "-c", 'for o; do grim -l 0 -o "$o" "$XDG_RUNTIME_DIR/qs-lock-$o.png" & done; wait', "sh", ...Screens.real.map(s => s.name)];
        shot.running = true;
        guard.restart();
    }

    function finishCapture() {
        if (!capturing)
            return;
        capturing = false;
        guard.stop();
        locked = true;
    }

    readonly property string markerPath: Quickshell.env("XDG_RUNTIME_DIR") + "/qs-locked"

    // the marker follows the lock; the screenshots are only needed while locked (kept through a restart, so
    // the lockscreen comes back as it was)
    onLockedChanged: {
        if (locked)
            Quickshell.execDetached(["touch", markerPath]);
        else
            Quickshell.execDetached(["sh", "-c", 'rm -f "$XDG_RUNTIME_DIR"/qs-locked "$XDG_RUNTIME_DIR"/qs-lock-*.png']);
    }

    // started while the session was locked: locked again, straight away (no new screenshot: the desktop is
    // already hidden)
    Process {
        running: true
        command: ["test", "-e", root.markerPath]
        onExited: code => {
            if (code === 0)
                root.locked = true;
        }
    }

    Process {
        id: shot
        onExited: root.finishCapture()
    }

    // never let a stuck screenshot delay the lock
    Timer {
        id: guard
        interval: 1500
        onTriggered: root.finishCapture()
    }

    BindTarget {
        target: "lock"

        function lock(): void {
            root.lock();
        }
        function isLocked(): bool {
            return root.locked;
        }
        function isShown(): bool {
            return root.shown;
        }
        // the computer woke up (local/bin/session-guard)
        function awake(): void {
            Clock.refresh();
        }
    }
}
