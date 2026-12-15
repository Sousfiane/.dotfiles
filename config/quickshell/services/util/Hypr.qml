pragma Singleton
import Quickshell
import Quickshell.Hyprland
import QtQuick

// What the shell asks of Hyprland: the Lua of hypr/actions, over its socket (a `hyprctl` is a process each time, and its
// errors go unseen: Quickshell logs these). Hyprland's own API (hl.dsp…) is only named there: its plain dispatchers are
// hypr/actions/commands.lua.
Singleton {
    id: root

    // `lua` is called on hypr/actions/<module>.lua: call("displays", "keep()")
    function call(module, lua) {
        Hyprland.dispatch(`function() require("actions.${module}").${lua} end`);
    }

    // a value as Lua writes it: text quoted (JSON's quoting is Lua's for these), numbers and booleans as they are
    function lua(value) {
        return typeof value === "string" ? JSON.stringify(value) : String(value);
    }

    // a function of hypr/actions/commands.lua, with its arguments
    function command(name, ...args) {
        call("commands", `${name}(${args.map(lua).join(", ")})`);
    }

    function focusWindow(address) {
        command("focus_window", address);
    }
    function closeWindow(address) {
        command("close_window", address);
    }

    function focusWorkspace(id) {
        command("focus_workspace", id);
    }
    // the first one without a window
    function focusEmptyWorkspace() {
        command("focus_empty_workspace");
    }
    function moveWorkspace(id, monitor) {
        command("move_workspace", id, monitor);
    }

    // a message to the scrolling layout
    function layout(message) {
        command("layout", message);
    }

    function dpms(on) {
        command("dpms", on);
    }
}
