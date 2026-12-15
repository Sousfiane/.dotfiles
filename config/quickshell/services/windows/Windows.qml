pragma Singleton
import Quickshell
import Quickshell.Hyprland
import QtQuick
import qs.config
import qs.services.util

// Hyprland windows: what app a window is, and acting on one (the dock, the workspace cards, the
// notifications and the tray going to their app).
Singleton {
    id: root

    // the windows by the last time they had the focus, most recent first (addresses), followed here as it changes:
    // Hyprland's focusHistoryID is only as fresh as the shell's last refreshToplevels
    property var focusOrder: []
    Connections {
        target: Hyprland
        function onActiveToplevelChanged() {
            const a = Hyprland.activeToplevel?.address;
            if (a)
                root.focusOrder = [a, ...root.focusOrder.filter(x => x !== a)].slice(0, 300);
        }
    }

    // how long ago `w` had the focus, as a rank: those focused since the shell started first, then Hyprland's order
    function recency(w) {
        const i = focusOrder.indexOf(w.address);
        return i >= 0 ? i : 1000 + (w.lastIpcObject?.focusHistoryID ?? 1e6);
    }

    // a window's app id (Wayland) or class (XWayland), "" when unknown
    function windowClass(w) {
        return w.wayland?.appId || w.lastIpcObject?.class || "";
    }

    // the class a window is shown as: floating terminals carry a custom class for Hyprland's rules, they are the terminal
    function appClass(w) {
        const c = windowClass(w);
        return c === Config.floatingClass ? Config.terminal : c;
    }

    // the "0x..." address Hyprland's selectors take
    function address(w) {
        return "0x" + String(w.address).replace(/^0x/, "");
    }

    // the windows of the app going by one of `names`, or by its desktop entry's, most recently focused first
    function windowsFor(names, entry) {
        const all = [...names, entry?.id, entry?.startupClass].map(s => (s ?? "").toLowerCase()).filter(s => s !== "");
        const matches = Hyprland.toplevels.values.filter(w => {
            const cls = windowClass(w).toLowerCase();
            return cls !== "" && all.some(n => cls === n || cls.endsWith("." + n) || n.endsWith("." + cls));
        });
        return matches.sort((a, b) => recency(a) - recency(b));
    }

    // the most recently focused of them, or null
    function windowFor(names, entry) {
        return windowsFor(names, entry)[0] ?? null;
    }

    function focus(w) {
        Hypr.focusWindow(address(w));
    }

    // the same with the cursor left where it is: for a click in the dock
    function focusStill(w) {
        Hypr.call("focus", `still("${address(w)}")`);
    }

    function close(w) {
        Hypr.closeWindow(address(w));
    }
}
