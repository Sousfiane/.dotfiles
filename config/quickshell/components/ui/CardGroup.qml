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

    Card {
        Layout.fillWidth: true
        padding: root.padding

        ColumnLayout {
            id: rows
            anchors.fill: parent
            spacing: 2
        }
    }
}
