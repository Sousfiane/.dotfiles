pragma Singleton
import Quickshell
import Quickshell.Hyprland
import QtQuick
import qs.config
import qs.services.util

// Hyprland windows: what app a window is, and acting on one (the dock, the workspace cards, the
// notifications and the tray going to their app).
Singleton {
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

    // the most recently focused window of the app going by one of `names`, or by its desktop entry's, or null
    function windowFor(names, entry) {
        const all = [...names, entry?.id, entry?.startupClass].map(s => (s ?? "").toLowerCase()).filter(s => s !== "");
        const matches = Hyprland.toplevels.values.filter(w => {
            const cls = windowClass(w).toLowerCase();
            return cls !== "" && all.some(n => cls === n || cls.endsWith("." + n) || n.endsWith("." + cls));
        });
        matches.sort((a, b) => (a.lastIpcObject?.focusHistoryID ?? 1e9) - (b.lastIpcObject?.focusHistoryID ?? 1e9));
        return matches[0] ?? null;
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
