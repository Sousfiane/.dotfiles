import QtQuick
import QtQuick.Layouts
import qs.config
import qs.components.ui

// A box of the hub's System tab: a title, a figure next to it and details on the right, then its content. Its
// graph takes the room left, so every box in a grid is the same size with its bars at the bottom.
Rectangle {
    id: box

    property string title
    property string value: ""
    property string detail: ""
    default property alias content: inner.data

    Layout.fillWidth: true
    Layout.fillHeight: true
    implicitHeight: inner.implicitHeight + 20
    radius: Theme.radius
    color: Theme.surfaceClear
    border.width: 1
    border.color: Theme.border

    ColumnLayout {
        id: inner
        anchors {
            fill: parent
            margins: 10
        }
        spacing: 6

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Txt {
                font.bold: true
                text: box.title
                color: Theme.accent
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
