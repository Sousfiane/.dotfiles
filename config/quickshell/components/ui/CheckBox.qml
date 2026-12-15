import QtQuick
import qs.config

// A small square box: full when `checked`, a bar when `partial`, in `tint`; outlined in the accent under the pointer,
// which reaches a little past it (6 px) so it's easy to hit.
Rectangle {
    id: root

    property bool checked: false
    property bool partial: false        // part of it: a bar instead of a square (a file half staged)
    property color tint: Theme.foam

    signal toggled

    implicitWidth: 14
    implicitHeight: 14
    radius: Theme.radiusSmall
    color: "transparent"
    border.width: 1
    border.color: mouse.containsMouse ? Theme.accent : checked ? tint : Theme.line
    Behavior on border.color {
        CAnim {}
    }

    Rectangle {
        visible: root.checked
        anchors.centerIn: parent
        width: root.partial ? 6 : 8
        height: root.partial ? 2 : 8
        radius: 1
        color: root.tint
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        anchors.margins: -6
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.toggled()
    }
}
