import QtQuick
import QtQuick.Layouts
import qs.config
import qs.components.ui

// A page's row in the settings' sidebar, as macOS's: its glyph on a small tinted tile, its name, and a count
// when it has one. Filled with the accent while its page shows.
Rectangle {
    id: root

    required property var page
    property bool current: false

    signal clicked

    Layout.fillWidth: true
    implicitHeight: 30
    radius: Theme.radius
    color: current ? Theme.accent : mouse.containsMouse ? Theme.surface : Theme.surfaceClear
    Behavior on color {
        CAnim {}
    }

    RowLayout {
        anchors {
            fill: parent
            leftMargin: 6
            rightMargin: 8
        }
        spacing: 8

        Rectangle {
            implicitWidth: 20
            implicitHeight: 20
            radius: 5
            color: root.page.tint

            InkGlyph {
                anchors.fill: parent
                icon: root.page.icon
                size: Theme.fontSize
                color: Theme.bgSolid
            }
        }

        Txt {
            Layout.fillWidth: true
            variant: "row"
            color: root.current ? Theme.bgSolid : Theme.fg
            text: root.page.label
            elide: Text.ElideRight
        }

        Rectangle {
            visible: (root.page.badge ?? 0) > 0
            implicitWidth: Math.max(height, count.implicitWidth + 10)
            implicitHeight: 16
            radius: height / 2
            color: root.current ? Theme.bgSolid : Theme.surfaceSolid

            Txt {
                id: count
                anchors.centerIn: parent
                variant: "small"
                color: Theme.fg
                text: root.page.badge ?? ""
            }
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
