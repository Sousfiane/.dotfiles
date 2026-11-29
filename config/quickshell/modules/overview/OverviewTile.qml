import Quickshell.Wayland
import Quickshell.Widgets
import QtQuick
import qs.config
import qs.services
import qs.components.ui

// A window in the overview: its live picture, its app's icon and, pointed at or chosen, its title and a × to close it.
Item {
    id: root

    required property var toplevel
    required property var panel             // the OverviewPanel's window, for the cursor's place
    property bool live: false
    property real progress: 1               // the overview's, 0 to 1

    readonly property string address: Windows.address(toplevel)
    readonly property bool chosen: Overview.selected === address
    readonly property bool faded: !Overview.found.includes(toplevel)
    readonly property bool dragged: Overview.drag === toplevel
    readonly property bool target: Overview.dropOn === toplevel

    opacity: dragged ? 0.35 : faded ? 0.2 : 1
    Behavior on opacity {
        Anim {
            duration: Motion.fast
        }
    }

    ClippingRectangle {
        anchors.fill: parent
        radius: Theme.radius
        // see-through until the picture is there: the window itself shows, under the overview's first frames
        color: Theme.withAlpha(Theme.surfaceSolid, picture.hasContent ? 1 : root.progress)

        ScreencopyView {
            id: picture
            anchors.fill: parent
            captureSource: again.off ? null : (root.toplevel.wayland ?? null)
            live: root.live
        }
    }

    // a window resized (a column joined, left) ends the capture: it's begun again
    Timer {
        id: again
        property bool off: false
        interval: off ? 30 : 250
        repeat: true
        running: Overview.open && (off || !picture.hasContent)
        onTriggered: off = !off
    }

    Rectangle {
        anchors.fill: parent
        radius: Theme.radius
        color: "transparent"
        border.width: root.chosen && !Overview.dragging ? 2 : 1
        border.color: root.chosen && !Overview.dragging ? Theme.accent : Theme.withAlpha(Theme.fg, 0.15)
    }

    // where the window dragged would go: a bar beside the column, or the half of this one it would take
    Rectangle {
        readonly property string where: root.target ? Overview.dropWhere : ""
        readonly property bool beside: where === "left" || where === "right"

        visible: where !== ""
        z: 3
        x: where === "left" ? -width - 1 : where === "right" ? root.width + 1 : 0
        y: where === "below" ? root.height / 2 : 0
        width: beside ? 4 : root.width
        height: beside ? root.height : root.height / 2
        radius: beside ? 2 : Theme.radius
        color: Theme.withAlpha(Theme.accent, beside ? 1 : 0.4)
    }

    // the app, over the bottom edge
    AppIcon {
        id: icon
        anchors {
            horizontalCenter: parent.horizontalCenter
            bottom: parent.bottom
            bottomMargin: -implicitSize / 3
        }
        opacity: root.progress
        implicitSize: Math.max(18, Math.min(36, root.height * 0.22))
        source: Icons.source(Apps.entryForWindow(root.toplevel)?.icon ?? Windows.appClass(root.toplevel).toLowerCase(), "application-x-executable")
    }

    MotionArea {
        id: mouse
        anchors.fill: parent
        preventStealing: true
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        cursorShape: root.dragged ? Qt.ClosedHandCursor : Qt.PointingHandCursor

        property point pressAt

        // chosen by moving over it, not by opening under a resting pointer
        onMoved: if (!Overview.dragging)
            Overview.selected = root.address
        onPressed: m => pressAt = Qt.point(m.x, m.y)
        onPositionChanged: m => {
            if (!(pressedButtons & Qt.LeftButton))
                return;
            if (!root.dragged) {
                if (Math.hypot(m.x - pressAt.x, m.y - pressAt.y) < 8)
                    return;
                // not a fullscreen one, whose place is the screen
                if (root.toplevel.lastIpcObject.fullscreen > 0)
                    return;
                Overview.drag = root.toplevel;
            }
            // global: the pointer stays with this monitor's layer, even over another
            const p = mapToItem(null, m.x, m.y);
            Overview.dragX = root.panel.screen.x + p.x;
            Overview.dragY = root.panel.screen.y + p.y;
        }
        onReleased: m => {
            if (root.dragged)
                Overview.endDrag();
            else if (m.button === Qt.MiddleButton)
                Windows.close(root.toplevel);
            else if (containsMouse)
                Overview.goToWindow(root.toplevel);
        }
        onCanceled: if (root.dragged)
            Overview.drag = null
    }

    // close
    Rectangle {
        visible: mouse.containsMouse && !Overview.dragging || closeMouse.containsMouse
        anchors {
            right: parent.right
            top: parent.top
            margins: -7
        }
        width: 20
        height: 20
        radius: 10
        color: closeMouse.containsMouse ? Theme.urgent : Theme.bgSolid
        border.width: 1
        border.color: Theme.withAlpha(Theme.fg, 0.3)

        Txt {
            anchors.centerIn: parent
            text: "×"
            color: closeMouse.containsMouse ? Theme.bgSolid : Theme.fg
        }

        MouseArea {
            id: closeMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: Windows.close(root.toplevel)
        }
    }

    // its title, on the chosen one
    Rectangle {
        visible: root.chosen && !Overview.dragging
        anchors {
            horizontalCenter: parent.horizontalCenter
            top: icon.bottom
            topMargin: 4
        }
        width: Math.min(title.implicitWidth, 320) + 16
        height: 22
        radius: height / 2
        color: Theme.bgSolid
        border.width: 1
        border.color: Theme.withAlpha(Theme.fg, 0.15)

        Txt {
            id: title
            anchors {
                fill: parent
                leftMargin: 8
                rightMargin: 8
            }
            verticalAlignment: Text.AlignVCenter
            horizontalAlignment: Text.AlignHCenter
            variant: "small"
            color: Theme.fg
            text: root.toplevel.title ?? ""
            elide: Text.ElideRight
        }
    }
}
