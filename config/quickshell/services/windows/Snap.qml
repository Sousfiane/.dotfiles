pragma Singleton
import Quickshell
import Quickshell.Hyprland
import QtQuick

// The place master would tile a dragged window in, let go where the cursor is (hypr/actions/snap.lua), shown under
// it by workspaces/SnapPreview.qml. Hyprland tells it as the drag goes, as a custom event: "snap,X,Y,W,H" in layout
// coordinates, "snap,none" when there's none.
Singleton {
    id: root

    property var box: null              // { x, y, w, h }, null when the window wouldn't snap

    Connections {
        target: Hyprland

        function onRawEvent(event) {
            // a reload forgets the drag on Hyprland's side
            if (event.name === "configreloaded")
                root.box = null;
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
