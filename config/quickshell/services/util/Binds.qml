pragma Singleton
import Quickshell
import Quickshell.Hyprland
import QtQuick

// Hyprland's binds (hypr/config/bindings.lua) as they reach the shell: a custom event, "qs,<target>,<function>" and its
// arguments, runs that function of that target (BindTarget). At once and in order, where a `qs ipc call` starts a
// Quickshell each time: 25 ms of CPU, and two quick keys could arrive swapped.
Singleton {
    id: root

    property var targets: []          // changed in place: nothing binds to it

    function add(target) {
        targets.push(target);
    }
    function remove(target) {
        targets = targets.filter(t => t !== target);
    }

    function run(name, what, args) {
        const found = targets.find(t => t.enabled && t.target === name);
        if (typeof found?.[what] === "function")
            found[what](...args);
        else
            console.warn("No function for the bind:", name, what);
    }

    Connections {
        target: Hyprland

        function onRawEvent(event) {
            if (event.name !== "custom" || !event.data.startsWith("qs,"))
                return;
            const [, name, what, ...args] = event.data.split(",");
            root.run(name, what, args);
        }
    }
}
