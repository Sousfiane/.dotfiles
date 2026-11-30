#!/bin/sh
# Locks the session before it sleeps, and for loginctl lock-session (local/bin/session-guard), whatever state Quickshell is in.
# Its lock screen is asked to lock; if it isn't locked about 2 s later (not running, stuck, its QML broken: the call's
# own status says nothing), it's started again with the marker that makes it lock as it starts (services/session/Lock.qml).
# logind waits 5 s for the lock before sleeping.

marker="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/qs-locked"

# a call that gets no answer (124) is a stuck shell: no point in asking again
timeout 1 qs ipc call lock lock >/dev/null 2>&1
answer=$?
tries=0
while [ "$answer" -ne 124 ] && [ "$tries" -lt 18 ]; do
    locked=$(timeout 1 qs ipc call lock isLocked 2>/dev/null)
    answer=$?
    [ "$locked" = true ] && exit 0
    sleep 0.1
    tries=$((tries + 1))
done

touch "$marker"
# killed first: a stuck one would take its time to stop. reset-failed: one that crashed too often can start again
systemctl --user kill -s KILL quickshell 2>/dev/null
systemctl --user reset-failed quickshell 2>/dev/null
systemctl --user --no-block restart quickshell
