import Quickshell.Io
import QtQuick

// Functions that Hyprland's binds run (Binds), and scripts too: `qs ipc call <target> <function>`.
IpcHandler {
    id: root

    Component.onCompleted: Binds.add(root)
    // (Binds may already be gone: the whole shell reloading)
    Component.onDestruction: Binds?.remove(root)
}
