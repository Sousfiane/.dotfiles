pragma Singleton
import Quickshell
import QtQuick
import qs.config
import qs.services.shell
import qs.services.software

// The power menu's actions, each with its letter, icon and what it runs.
Singleton {
    readonly property bool open: Panels.isOpen("power")

    function toggle() {
        Panels.toggle("power");
    }

    readonly property var actions: [
        {
            key: "L",
            label: "Lock",
            icon: Icons.lock,
            run: () => Lock.lock()
        },
        {
            key: "S",
            label: "Suspend",
            icon: Icons.suspend,
            command: ["systemctl", "suspend"]
        },
        {
            key: "O",
            label: "Log out",
            icon: Icons.logout,
            command: ["uwsm", "stop"]
        },
        {
            key: "R",
            label: "Reboot",
            icon: Icons.reboot,
            command: ["systemctl", "reboot"]
        },
        {
            key: "P",
            label: "Shutdown",
            icon: Icons.shutdown,
            command: ["systemctl", "poweroff"]
        }
    ]

    function run(action) {
        Panels.hide("power");
        if (action.run)
            action.run();
        // not in the middle of an update: shown instead
        else if (Updates.updating)
            Panels.show("updates");
        else
            Quickshell.execDetached(action.command);
    }
}
