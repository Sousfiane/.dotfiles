import Quickshell.Wayland
import Quickshell.Widgets
import QtQuick
import qs.config

// A window's live picture in a rounded frame, ringed when chosen.
Item {
    id: root

    property alias source: picture.captureSource        // its Wayland toplevel, null for none

    property real ratio: 0                              // its height for a width of 1, 0 = the frame's own
    property real radius: Theme.radius
    property bool chosen: false

    ClippingRectangle {
        anchors.fill: parent
        radius: root.radius
        color: Theme.surfaceSolid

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
        border.color: root.chosen ? Theme.accent : Theme.withAlpha(Theme.fg, 0.15)
    }
}
