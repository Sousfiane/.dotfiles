pragma Singleton
import Quickshell
import Quickshell.Hyprland
import QtQuick

// A window being dragged (hypr/actions/snap.lua): the strips along the screens' edges that put it into the tiled
// layout, told as the drag starts ("snapzones,X,Y,W,H,...", "snapzones,none" as it ends), and the place it would
// take there, told as it goes ("snap,X,Y,W,H", "snap,none" when it's on none). In layout coordinates; both drawn by
// workspaces/SnapPreview.qml.
Singleton {
    id: root

    property var box: null              // { x, y, w, h }, null when the window wouldn't go into the layout
    property var zones: []              // [{ x, y, w, h }], empty when no window is dragged

    Connections {
        target: Hyprland

        function onRawEvent(event) {
            // a reload forgets the drag on Hyprland's side
            if (event.name === "configreloaded") {
                root.box = null;
                root.zones = [];
            }
            if (event.name === "custom" && event.data.startsWith("snapzones,")) {
                const n = event.data.split(",").slice(1).map(Number);
                const out = [];
                for (let i = 0; i + 3 < n.length; i += 4)
                    out.push({
                        x: n[i],
                        y: n[i + 1],
                        w: n[i + 2],
                        h: n[i + 3]
                    });
                root.zones = out;
                return;
            }
            if (event.name !== "custom" || !event.data.startsWith("snap,"))
                return;
            const [x, y, w, h] = event.data.split(",").slice(1).map(Number);
            root.box = isNaN(h) ? null : {
                x: x,
                y: y,
                w: w,
                h: h
            };
        }
    }
}
