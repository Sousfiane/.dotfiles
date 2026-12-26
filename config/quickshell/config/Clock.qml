pragma Singleton
import Quickshell
import QtQuick

// The time, to the minute, for every clock: the bar's, the hub's, the lock screen's and the login screen's.
//
// SystemClock waits for the next minute with a timer that stands still while the computer sleeps: awake again, it would show
// the time it went to sleep at for up to a minute. So the session guard (local/bin/session-guard) has it read again then
// (services/session/Lock.qml).
Singleton {
    readonly property date date: clock.date

    // turned on, it reads the time
    function refresh() {
        clock.enabled = false;
        clock.enabled = true;
    }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }
}
