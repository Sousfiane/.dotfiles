import QtQuick
import QtQuick.Layouts
import qs.config

// The name of a part of a panel, the same everywhere (a settings group, a list's group, Network's connections):
// small, bold and dim, a little in from the edge, with its actions (pills) on the right when it has some.
RowLayout {
    id: root

    property string text: ""

    // children (pills...) are placed on the right
    default property alias actions: actionRow.data

    Layout.fillWidth: true
    spacing: 8

    Txt {
        Layout.fillWidth: true
        Layout.leftMargin: 8
        variant: "dim"
        font.bold: true
        elide: Text.ElideRight
        text: root.text
    }

    RowLayout {
        id: actionRow
        spacing: 6
    }
}
