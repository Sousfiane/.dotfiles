pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// The one motion vocabulary, theme.json's (config/theme), which Hyprland's animations read too
// (hypr/config/animations.lua): the same curves and durations for the panels as for the windows.
//
//   move   something going from A to B, both on screen   (windows, workspaces, the ws pill)
//   enter  something arriving: fast start, soft landing  (panels, bar, popups)
//   exit   something leaving: soft start, gone fast      (always a bit shorter than enter)
//
// Read from the merged theme here rather than through Theme: the login screen uses it, which reads no theme of the
// shell's (its own home has none: ThemeDefaults then).
Singleton {
    id: root

    FileView {
        id: file
        path: Quickshell.env("HOME") + "/.local/state/theme/current.json"
        blockLoading: true
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
    }

    readonly property var motion: {
        let parsed = null;
        try {
            parsed = JSON.parse(file.text());
        } catch (e) {}
        return ThemeDefaults.fill(parsed).motion;
    }

    // a curve as Easing.BezierSpline takes it: its two control points, then the end
    function spline(c) {
        return [...c, 1, 1];
    }

    // ---------- curves (cubic bezier, for Easing.BezierSpline) ----------
    readonly property var move: spline(motion.curves.move)      // easeInOutQuart
    readonly property var enter: spline(motion.curves.enter)    // easeOutExpo-ish
    readonly property var exit: spline(motion.curves.exit)      // easeInQuart

    // ---------- durations (ms) ----------
    readonly property int fast: motion.durations.fast         // hover, colour, toggles, small state changes
    readonly property int normal: motion.durations.normal     // moves and entrances
    readonly property int out: motion.durations.out           // exits
    readonly property int resize: motion.durations.resize     // a panel growing or shrinking around its content
    readonly property int slow: motion.durations.slow         // full-screen fades (lock screen, wallpaper)
    readonly property int barIn: motion.durations.barIn       // the bar sliding in: snappier than a panel
    readonly property int barOut: motion.durations.barOut     // the bar sliding out
}
