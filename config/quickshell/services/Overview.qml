pragma Singleton
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import QtQuick

// The overview, as macOS's Mission Control but of strips: on every monitor, its workspaces as rows, each with its
// whole strip, the columns out of view too, and a frame round what's on screen.
//
//   SUPER + A, or the pointer held in a screen's top-left corner, opens and closes it
//   a click, Enter     goes to the window; on a row's empty part, to its workspace
//   drag a window      onto a row: it moves there; onto a window's left or right: a column beside its; onto
//                      its middle: into its column, over or under it
//   drag a row         by its empty part, onto another monitor: the workspace moves there
//   middle click, ×    closes it
//   typing             filters, by title and app
//
// This is its state and what it does; modules/overview draws it.
Singleton {
    id: root

    property bool open: false
    property string screenName: ""        // the monitor with the keyboard
    property string filter: ""
    property string selected: ""          // the chosen window's address

    // ---------- what it lists ----------

    // the workspaces of a monitor, in order
    function workspaces(name) {
        return Hyprland.workspaces.values.filter(w => w.id > 0 && w.monitor?.name === name).sort((a, b) => a.id - b.id);
    }

    // a workspace's windows, left to right, top to bottom
    function windows(id) {
        return all.filter(t => t.lastIpcObject.workspace.id === id);
    }

    readonly property var all: {
        if (!open)
            return [];
        return Hyprland.toplevels.values.filter(t => {
            const o = t.lastIpcObject;
            return o && o.mapped && !o.hidden && o.workspace?.id > 0 && o.at && o.size;
        }).sort((a, b) => {
            const p = a.lastIpcObject, q = b.lastIpcObject;
            return p.workspace.id - q.workspace.id || p.floating - q.floating || p.at[0] - q.at[0] || p.at[1] - q.at[1];
        });
    }

    function matches(t) {
        const hay = ((t.title ?? "") + " " + Windows.appClass(t) + " " + (Apps.entryForWindow(t)?.name ?? "")).toLowerCase();
        return filter.toLowerCase().split(/\s+/).every(w => hay.includes(w));
    }
    readonly property var found: filter.trim() === "" ? all : all.filter(t => matches(t))

    // the filter's first match takes the selection when the chosen one isn't there
    onFoundChanged: if (open && !found.some(t => Windows.address(t) === selected))
        selected = found.length > 0 ? Windows.address(found[0]) : ""

    // the first number nobody has: the workspace the last row makes
    readonly property int newId: {
        const used = Hyprland.workspaces.values.map(w => w.id);
        let id = 1;
        while (used.includes(id))
            id++;
        return id;
    }

    // ---------- opening and closing ----------

    function show() {
        Panels.closeAll();
        Switcher.close();
        cornerArmed = false;
        goTimer.stop();
        going = null;
        Hyprland.refreshToplevels();
        Hyprland.refreshWorkspaces();
        screenName = Hyprland.focusedMonitor?.name ?? "";
        filter = "";
        selected = Hyprland.activeToplevel ? Windows.address(Hyprland.activeToplevel) : "";
        open = true;
    }

    // the hot corner works again once the pointer has been elsewhere on a bar: one left resting in it doesn't
    property bool cornerArmed: false

    function close() {
        open = false;
        drag = null;
        dragWs = -1;
    }

    function toggle() {
        if (open)
            close();
        else
            show();
    }

    // a panel or the switcher opened over it takes its place
    Connections {
        target: Panels
        function onCurrentChanged() {
            if (Panels.current !== "")
                root.close();
        }
    }
    Connections {
        target: Switcher
        function onOpenChanged() {
            if (Switcher.open)
                root.close();
        }
    }

    IpcHandler {
        target: "overview"

        function toggle(): void {
            root.toggle();
        }
        function close(): void {
            root.close();
        }
    }

    // ---------- going somewhere ----------

    // Its layer holds the keyboard, and as it goes Hyprland focuses the old window again: the choice is focused once
    // the layers are closed (or after a moment), as in the switcher
    property var going: null

    function goTo(fn) {
        going = fn;
        close();
        goTimer.interval = 400;
        goTimer.restart();
    }

    function goToWindow(t) {
        goTo(() => Windows.focus(t));
    }

    function goToWorkspace(id) {
        goTo(() => Hyprland.dispatch(`hl.dsp.focus({ workspace = ${id} })`));
    }

    function goToSelected() {
        const t = found.find(t => Windows.address(t) === selected);
        if (t)
            goToWindow(t);
    }

    Timer {
        id: goTimer
        onTriggered: {
            const fn = root.going;
            root.going = null;
            if (fn)
                fn();
        }
    }

    Connections {
        target: Hyprland

        function onRawEvent(event) {
            // every monitor has a layer: a moment after the last
            if (event.name === "closelayer" && event.data === "qs-overview" && root.going) {
                goTimer.interval = 30;
                goTimer.restart();
            }
        }
    }

    // ---------- the selection, by the arrows ----------

    // left and right along its row (and on to the next), up and down to the nearest window of the row there
    function step(dx, dy) {
        const list = found;
        const i = list.findIndex(t => Windows.address(t) === selected);
        if (i < 0)
            return;
        let next = null;
        if (dx !== 0) {
            next = list[i + dx];
        } else {
            const at = t => t.lastIpcObject.at[0] + t.lastIpcObject.size[0] / 2;
            const ids = [...new Set(list.filter(t => t.monitor === list[i].monitor).map(t => t.lastIpcObject.workspace.id))];
            const row = ids[ids.indexOf(list[i].lastIpcObject.workspace.id) + dy];
            next = list.filter(t => t.lastIpcObject.workspace.id === row).sort((a, b) => Math.abs(at(a) - at(list[i])) - Math.abs(at(b) - at(list[i])))[0];
        }
        if (next)
            selected = Windows.address(next);
    }

    // ---------- dragging ----------

    property var drag: null               // the window dragged
    property int dragWs: -1               // the workspace dragged, -1 when none
    readonly property bool dragging: drag !== null || dragWs >= 0
    property real dragX: 0                // cursor, global (layout) coordinates
    property real dragY: 0
    property int dropWs: -1               // the row under it, -1 when none
    property string dropScreen: ""        // the monitor that said so
    property var dropOn: null             // the window under it, to go beside or over
    property string dropWhere: ""         // "left", "right", "above" or "below" it

    // the window's layer says where the cursor is: { id, on, where }, or null when it's over nothing there
    function setDrop(screen, drop) {
        // only the monitor that set it may clear it
        if (!drop && screen !== dropScreen)
            return;
        dropScreen = drop ? screen : "";
        dropWs = drop?.id ?? -1;
        dropOn = drop?.on ?? null;
        dropWhere = drop?.where ?? "";
    }

    function endDrag() {
        const t = drag, ws = dragWs;
        drag = null;
        dragWs = -1;
        if (ws > 0) {
            if (dropScreen !== "" && Hyprland.workspaces.values.find(w => w.id === ws)?.monitor?.name !== dropScreen)
                Hyprland.dispatch(`hl.dsp.workspace.move({ workspace = ${ws}, monitor = "${dropScreen}" })`);
            settle.restart();
        } else if (t && dropWs > 0) {
            const win = `window = "address:${Windows.address(t)}"`;
            if (dropOn) {
                placing = `function() require("actions.place").place("${Windows.address(t)}", "${Windows.address(dropOn)}", "${dropWhere}") end`;
                placeTimer.restart();
            } else if (dropWs !== t.lastIpcObject.workspace.id) {
                Hyprland.dispatch(`hl.dsp.window.move({ workspace = ${dropWs}, ${win}, follow = false })`);
                if (dropWs === newId)
                    Hyprland.dispatch(`hl.dsp.workspace.move({ workspace = ${dropWs}, monitor = "${dropScreen}" })`);
            }
            settle.restart();
        }
        dropWs = -1;
        dropScreen = "";
        dropOn = null;
        dropWhere = "";
    }

    // what puts a window beside another (hypr/actions/place.lua) moves the focus: the keyboard is given up first, and
    // taken back after
    property string placing: ""

    Timer {
        id: placeTimer
        interval: 80
        onTriggered: {
            Hyprland.dispatch(root.placing);
            settle.restart();
            placed.restart();
        }
    }
    Timer {
        id: placed
        interval: 150
        onTriggered: root.placing = ""
    }

    // moving columns sends no event
    Timer {
        id: settle
        interval: 60
        onTriggered: {
            Hyprland.refreshToplevels();
            Hyprland.refreshWorkspaces();
            // a workspace changing monitors takes longer
            interval = interval === 60 ? 350 : 60;
            if (interval === 350)
                restart();
        }
    }
}
