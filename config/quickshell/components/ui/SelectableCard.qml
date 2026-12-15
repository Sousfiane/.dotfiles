import QtQuick
import qs.config

// A row box that shows the keyboard selection: filled, with an accent outline, while selected; filled alone under the
// pointer.
// Clicking anywhere on it asks to be selected.
Rectangle {
    id: root

    property bool selected: false

    signal selectRequested

    readonly property bool hovered: hover.hovered

    radius: Theme.radius
    color: selected || hovered ? Theme.surface : Theme.surfaceClear
    border.width: 1
    border.color: selected ? Theme.accent : Theme.accentClear
    Behavior on color {
        CAnim {}
    }
    Behavior on border.color {
        CAnim {}
    }

    // a handler, not the MouseArea's hover: the pointer on a button of the card still counts as on the card
    HoverHandler {
        id: hover
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: root.selectRequested()
    }
}
