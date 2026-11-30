import Quickshell.Wayland
import Quickshell.Widgets
import QtQuick
import qs.config

// A window's live picture in a rounded frame, ringed when chosen.
Item {
    id: root

    property alias source: picture.captureSource        // its Wayland toplevel, null for none
    property alias live: picture.live
    readonly property bool hasContent: picture.hasContent

    property real ratio: 0                              // its height for a width of 1, 0 = the frame's own
    property real radius: Theme.radius
    property color background: Theme.surfaceSolid
    property bool chosen: false
    property real outline: 0.15                         // the frame's opacity while it isn't

    ClippingRectangle {
        anchors.fill: parent
        radius: root.radius
        color: root.background

        ScreencopyView {
            id: picture
            anchors.centerIn: parent
            width: parent.width
            height: root.ratio > 0 ? Math.min(parent.height, parent.width * root.ratio) : parent.height
            live: true
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: root.radius
        color: "transparent"
        border.width: root.chosen ? 2 : 1
        border.color: root.chosen ? Theme.accent : Theme.withAlpha(Theme.fg, root.outline)
    }
}
