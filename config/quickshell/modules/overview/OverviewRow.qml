import Quickshell
import Quickshell.Widgets
import QtQuick
import qs.config
import qs.services.appearance
import qs.services.desktop
import qs.components.ui

// A workspace in the overview: its number, its strip at one scale (smaller when it wouldn't fit), and a frame round
// what's on screen. On the workspace shown, the windows come from where they are on screen (`progress`, 0 to 1).
Item {
    id: root

    required property var workspace
    required property var panel             // the OverviewPanel's window
    required property var viewport          // the monitor's area, in layout coordinates
    property real progress: 1
    property bool shown: false              // the workspace its monitor shows
    property point at: Qt.point(0, 0)       // its place in the layer, as the tiles' own is in it

    readonly property var windows: Overview.windows(workspace.id)

    // the strip and the screen together
    readonly property real minX: Math.min(viewport.x, ...windows.map(t => t.lastIpcObject.at[0]))
    readonly property real maxX: Math.max(viewport.x + viewport.w, ...windows.map(t => t.lastIpcObject.at[0] + t.lastIpcObject.size[0]))
    readonly property int labelWidth: 56
    readonly property real k: viewport.h > 0 ? Math.min(height / viewport.h, (width - 2 * labelWidth) / Math.max(1, maxX - minX)) : 0
    readonly property real stripX: (width - (maxX - minX) * k) / 2
    readonly property real stripY: (height - viewport.h * k) / 2
    readonly property bool target: Overview.dropWs === workspace.id && !Overview.dropOn && Overview.drag !== null && Overview.drag.lastIpcObject.workspace.id !== workspace.id

    function px(x) {
        return stripX + (x - minX) * k;
    }
    function py(y) {
        return stripY + (y - viewport.y) * k;
    }
    // from `a`, where it is on screen, to `b`
    function mix(a, b) {
        return shown ? a + (b - a) * progress : b;
    }

    // the tiled window of this row at (x, y) and which part of it: { on, where }, or null. The gaps between columns
    // count as the sides of the windows there
    function placeAt(x, y) {
        const slack = 6;
        for (let i = 0; i < tiles.count; i++) {
            const t = tiles.itemAt(i);
            if (!t || t.geo.floating || t.geo.fullscreen > 0 || x < t.x - slack || x >= t.x + t.width + slack || y < t.y || y >= t.y + t.height)
                continue;
            const f = (x - t.x) / t.width;
            return {
                on: t.toplevel,
                where: f < 0.3 ? "left" : f > 0.7 ? "right" : y < t.y + t.height / 2 ? "above" : "below"
            };
        }
        return null;
    }

    // the row: a click on its empty part goes there
    Rectangle {
        anchors {
            fill: parent
            margins: -8
        }
        radius: Theme.radiusLarge + 4
        opacity: root.progress * (Overview.dragWs === root.workspace.id ? 0.4 : 1)
        color: root.target ? Theme.withAlpha(Theme.accent, 0.18) : rowMouse.containsMouse ? Theme.withAlpha(Theme.overlay, 0.35) : Theme.withAlpha(Theme.overlay, 0.18)
        border.width: root.shown ? 1 : 0
        border.color: Theme.withAlpha(Theme.accent, 0.5)
        Behavior on color {
            CAnim {}
        }

        MouseArea {
            id: rowMouse
            anchors.fill: parent
            hoverEnabled: true
            preventStealing: true
            cursorShape: Overview.dragWs === root.workspace.id ? Qt.ClosedHandCursor : Qt.PointingHandCursor

            // dragged: the whole workspace, for another monitor
            property point pressAt
            property bool wasDrag: false

            onPressed: m => {
                pressAt = Qt.point(m.x, m.y);
                wasDrag = false;
            }
            onPositionChanged: m => {
                if (!pressed)
                    return;
                if (Overview.dragWs < 0) {
                    if (Math.hypot(m.x - pressAt.x, m.y - pressAt.y) < 8)
                        return;
                    Overview.dragWs = root.workspace.id;
                    wasDrag = true;
                }
                const p = mapToItem(null, m.x, m.y);
                Overview.dragX = root.panel.screen.x + p.x;
                Overview.dragY = root.panel.screen.y + p.y;
            }
            onReleased: if (Overview.dragWs >= 0)
                Overview.endDrag()
            onCanceled: Overview.dragWs = -1
            onClicked: if (!wasDrag)
                Overview.goToWorkspace(root.workspace.id)
        }
    }

    Txt {
        x: 8
        anchors.verticalCenter: parent.verticalCenter
        variant: "title"
        color: root.shown ? Theme.accent : Theme.dim
        opacity: root.progress
        text: root.workspace.name
    }

    // what's on screen: the wallpaper in its frame
    ClippingRectangle {
        x: root.px(root.viewport.x)
        y: root.py(root.viewport.y)
        width: root.viewport.w * root.k
        height: root.viewport.h * root.k
        radius: Theme.radius
        color: "transparent"
        opacity: root.progress * (root.windows.length > 0 ? 0.6 : 0.9)

        Image {
            anchors.fill: parent
            source: Wallpapers.currentUrl
            sourceSize.width: 960
            asynchronous: true
            fillMode: Image.PreserveAspectCrop
        }
    }

    Rectangle {
        x: root.px(root.viewport.x) - 3
        y: root.py(root.viewport.y) - 3
        width: root.viewport.w * root.k + 6
        height: root.viewport.h * root.k + 6
        radius: Theme.radius + 3
        color: "transparent"
        border.width: 2
        border.color: Theme.withAlpha(Theme.fg, root.windows.length > 0 ? 0.3 : 0.12)
        opacity: root.progress
    }

    Repeater {
        id: tiles
        model: ScriptModel {
            values: root.windows
        }

        delegate: OverviewTile {
            required property var modelData
            readonly property var geo: modelData.lastIpcObject

            toplevel: modelData
            panel: root.panel
            live: root.shown
            progress: root.progress
            z: chosen ? 2 : geo.floating ? 1 : 0

            x: root.mix(geo.at[0] - root.viewport.x - root.at.x, root.px(geo.at[0]))
            y: root.mix(geo.at[1] - root.viewport.y - root.at.y, root.py(geo.at[1]))
            width: root.mix(geo.size[0], geo.size[0] * root.k)
            height: root.mix(geo.size[1], geo.size[1] * root.k)
        }
    }
}
