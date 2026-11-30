pragma Singleton
import Quickshell
import Quickshell.Hyprland
import QtQuick

// What the shell asks of Hyprland: its dispatchers, and the Lua of hypr/actions. All over its socket (a `hyprctl` is a
// process each time, and its errors go unseen: Quickshell logs these).
Singleton {
    // `lua` is called on hypr/actions/<module>.lua: call("tv", "toggle()")
    function call(module, lua) {
        Hyprland.dispatch(`function() require("actions.${module}").${lua} end`);
    }

    function focusWindow(address) {
        Hyprland.dispatch(`hl.dsp.focus({ window = "address:${address}" })`);
    }
    function closeWindow(address) {
        Hyprland.dispatch(`hl.dsp.window.close({ window = "address:${address}" })`);
    }
    // the workspace shown stays
    function moveWindow(address, workspace) {
        Hyprland.dispatch(`hl.dsp.window.move({ workspace = ${workspace}, window = "address:${address}", follow = false })`);
    }

    function focusWorkspace(id) {
        Hyprland.dispatch(`hl.dsp.focus({ workspace = ${id} })`);
    }
    // the first one without a window, skipping those kept for another screen (hypr/config/monitors.lua)
    function focusEmptyWorkspace() {
        Hyprland.dispatch('hl.dsp.focus({ workspace = "emptym" })');
    }
    function moveWorkspace(id, monitor) {
        Hyprland.dispatch(`hl.dsp.workspace.move({ workspace = ${id}, monitor = "${monitor}" })`);
    }
    function focusMonitor(name) {
        Hyprland.dispatch(`hl.dsp.focus({ monitor = "${name}" })`);
    }

    // a message to the scrolling layout
    function layout(message) {
        Hyprland.dispatch(`hl.dsp.layout("${message}")`);
    }

    function dpms(on) {
        Hyprland.dispatch(`hl.dsp.dpms({ action = "${on ? "on" : "off"}" })`);
    }
}
