pragma Singleton
import Quickshell
import Quickshell.Hyprland
import QtQuick
import qs.config

// The workspace dots' shared state: which card is shown (hovering a dot), a dot being dragged to another
// monitor's bar, and a window being dragged onto a dot.
Singleton {
    id: root

    // the first number nobody has: the workspace a plus makes (the bar's, the overview's)
    readonly property int newId: {
        const used = Hyprland.workspaces.values.map(w => w.id);
        let id = 1;
        while (used.includes(id))
            id++;
        return id;
    }

    property string screenName: ""      // monitor whose panel is shown
    property int wsId: -1               // workspace being shown

    property bool hoverBar: false       // mouse over a workspace dot
    property bool hoverCard: false      // mouse over the card
    property bool hovered: false        // debounced version of the two above

    // ---------- dragging a dot to another monitor's bar ----------
    // the bar the drag started on keeps the pointer until release, so it reports the cursor here
    // and the other bars read it to show where the workspace would land
    property int dragId: -1             // workspace being dragged, -1 when none
    property string dragFrom: ""        // monitor it is on
    property string dragTo: ""          // another monitor whose bar is under the cursor, "" when none
    readonly property bool dragging: dragId >= 0
    property real dragX: 0              // cursor, global (layout) coordinates
    property real dragY: 0

    readonly property bool open: screenName !== "" && hovered && !dragging && !winDragging

    readonly property bool hoverNow: hoverBar || hoverCard
    onHoverNowChanged: {
        if (hoverNow) {
            hoverTimer.stop();
            hovered = true;
        } else {
            hoverTimer.restart();   // short grace period while moving between dot and card
        }
    }

    // make sure window data is fresh whenever the panel opens
    onOpenChanged: if (open)
        Hyprland.refreshToplevels()

    function enterBar(screen, id) {
        screenName = screen;
        wsId = id;
        hoverBar = true;
    }

    // adjacent dots can report the new dot's enter before the old dot's exit:
    // only the dot currently shown may clear the hover
    function leaveBar(screen, id) {
        if (screen === screenName && id === wsId)
            hoverBar = false;
    }

    function startDrag(screen, id) {
        dragFrom = screen;
        dragTo = "";
        dragId = id;
    }

    // gx, gy: the cursor in global (layout) coordinates. A bar counts a little below its own
    // height, so the drop doesn't need a pixel-exact aim.
    function moveDrag(gx, gy) {
        dragX = gx;
        dragY = gy;
        const s = Screens.real.find(s => gx >= s.x && gx < s.x + s.width && gy >= s.y && gy < s.y + Theme.barHeight + 24);
        dragTo = s && s.name !== dragFrom ? s.name : "";
    }

    // the dropped workspace moves to the new monitor and takes the focus there
    function endDrag() {
        if (dragging && dragTo !== "") {
            Hyprland.dispatch(`hl.dsp.workspace.move({ workspace = ${dragId}, monitor = "${dragTo}" })`);
            Hyprland.dispatch(`hl.dsp.focus({ workspace = ${dragId} })`);
        }
        dragId = -1;
        dragFrom = "";
        dragTo = "";
    }

    // ---------- dragging a window onto a dot ----------
    // Hyprland keeps the pointer during the drag, and tells where it is (hypr/actions/windrag.lua). The dots
    // of the bar being approached grow into targets, and the one under the cursor takes the window.
    readonly property int nearBy: 160   // px from the screen's top: the dots grow

    property bool winDragging: false
    property point winAt: Qt.point(0, 0)    // cursor, global (layout) coordinates
    property string winNear: ""             // monitor whose dots are grown, "" when none
    property string winOver: ""             // monitor whose bar is under the cursor, "" when none
    property int winTarget: -1              // workspace that would take the window (set by its bar's dots), -1 when none
    property string winTargetScreen: ""     // the bar that set it

    function moveWindow(gx, gy) {
        const s = Screens.real.find(s => gx >= s.x && gx < s.x + s.width && gy >= s.y && gy < s.y + s.height);
        const y = s ? gy - s.y : Infinity;
        // once grown they stay so a little further out, so they don't flutter at the limit. The bar takes
        // only its own height (and a hair): the title bars of the tiled windows start right under it
        winNear = y < nearBy + (s?.name === winNear ? 60 : 0) ? s.name : "";
        winOver = y < Theme.barHeight + 3 ? s.name : "";
        winAt = Qt.point(gx, gy);
        winDragging = true;
    }

    // the bars report their dot under the cursor; only the one that set it may clear it
    function setWinTarget(screen, id) {
        if (id < 0 && screen !== winTargetScreen)
            return;
        winTarget = id;
        winTargetScreen = id < 0 ? "" : screen;
    }

    function dropWindow() {
        if (winTarget > 0)
            Hyprland.dispatch(`function() require("actions.windrag").drop(${winTarget}, "${winTargetScreen}") end`);
        cancelWindow();
    }

    function cancelWindow() {
        winDragging = false;
        winNear = "";
        winOver = "";
        winTarget = -1;
        winTargetScreen = "";
    }

    Connections {
        target: Hyprland

        function onRawEvent(event) {
            // a reload forgets the drag on Hyprland's side
            if (event.name === "configreloaded" && root.winDragging)
                root.cancelWindow();
            if (event.name !== "custom" || !event.data.startsWith("windrag,"))
                return;
            const [, what, x, y] = event.data.split(",");
            if (what === "cancel") {
                root.cancelWindow();
                return;
            }
            root.moveWindow(Number(x), Number(y));
            if (what === "end")
                root.dropWindow();
        }
    }

    Timer {
        id: hoverTimer
        interval: 180
        onTriggered: root.hovered = false
    }
}
