import QtQuick
import QtQuick.Layouts
import qs.config

// A simple row of a list: content laid out in a row, highlighted when hovered or selected. `clickable`: a click
// anywhere on it, margins included, is `clicked`.
Rectangle {
    id: root

    property bool selected: false
    property bool clickable: false

    signal clicked
    readonly property bool hovered: hover.hovered

    default property alias content: row.data

    width: ListView.view ? (ListView.view.rowWidth ?? ListView.view.width) : implicitWidth
    implicitHeight: 30
    radius: Theme.radius
    color: selected || hovered ? Theme.surface : Theme.surfaceClear
    Behavior on color {
        CAnim {}
    }

    HoverHandler {
        id: hover
        cursorShape: root.clickable ? Qt.PointingHandCursor : Qt.ArrowCursor
    }

    TapHandler {
        enabled: root.clickable
        onTapped: root.clicked()
    }

    RowLayout {
        id: row
        anchors {
            fill: parent
            leftMargin: 10
            rightMargin: 10
        }
        spacing: 12
    }
}
