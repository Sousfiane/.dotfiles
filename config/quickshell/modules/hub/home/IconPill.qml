import QtQuick
import qs.config
import qs.components.ui

// A round button holding one glyph (the hub's tools).
Rectangle {
    id: root

    property string icon: ""

    signal clicked

    implicitWidth: 34
    implicitHeight: 28
    radius: height / 2
    color: mouse.containsMouse ? Theme.surfaceSolid : Theme.surface
    Behavior on color {
        CAnim {}
    }

    InkGlyph {
        anchors.fill: parent
        icon: root.icon
        color: mouse.containsMouse ? Theme.accent : Theme.fg
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
