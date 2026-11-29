import QtQuick
import QtQuick.Layouts
import qs.config

// A titled box of related rows, as macOS's settings group them: a small title over a filled rounded card.
ColumnLayout {
    id: root

    property string title: ""
    property real padding: 6

    default property alias content: rows.data

    Layout.fillWidth: true
    spacing: 6

    Txt {
        visible: root.title !== ""
        Layout.leftMargin: 8
        variant: "dim"
        font.bold: true
        text: root.title
    }

    Rectangle {
        Layout.fillWidth: true
        implicitHeight: rows.implicitHeight + 2 * root.padding
        radius: Theme.radiusLarge
        color: Theme.withAlpha(Theme.overlay, 0.35)

        ColumnLayout {
            id: rows
            anchors {
                fill: parent
                margins: root.padding
            }
            spacing: 2
        }
    }
}
