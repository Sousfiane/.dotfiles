import QtQuick
import QtQuick.Layouts
import qs.config
import qs.components.ui

// A box of the hub's System tab, in the cards' colour: a title, a figure next to it and details on the right, then its content. Its
// graph takes the room left, so every box in a grid is the same size with its bars at the bottom.
Rectangle {
    id: box

    property string title
    property string value: ""
    property string detail: ""
    property bool switchable: false        // the title is a button: `switched` on a click

    signal switched
    default property alias content: inner.data

    Layout.fillWidth: true
    Layout.fillHeight: true
    implicitHeight: inner.implicitHeight + 24
    radius: Theme.radiusLarge
    color: Theme.card

    ColumnLayout {
        id: inner
        anchors {
            fill: parent
            margins: 12
        }
        spacing: 6

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Txt {
                font.bold: true
                text: box.title
                color: titleMouse.containsMouse ? Theme.hovered(Theme.accent) : Theme.accent
                Behavior on color {
                    CAnim {}
                }

                MouseArea {
                    id: titleMouse
                    anchors.fill: parent
                    enabled: box.switchable
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: box.switched()
                }
            }

            Txt {
                font.bold: true
                text: box.value
            }

            Item {
                Layout.fillWidth: true
            }

            Txt {
                variant: "small"
                text: box.detail
            }
        }
    }
}
