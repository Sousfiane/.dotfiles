import QtQuick
import QtQuick.Layouts
import qs.components.ui

// A named figure without a bar, in a box of the hub's System tab: "Gateway      192.168.1.254 · 0.2 ms". Gone
// without a text.
RowLayout {
    id: root

    property string name
    property string text: ""

    visible: text !== ""
    Layout.fillWidth: true
    spacing: 8

    Txt {
        variant: "small"
        text: root.name
    }

    Txt {
        Layout.fillWidth: true
        horizontalAlignment: Text.AlignRight
        variant: "small"
        text: root.text
        elide: Text.ElideMiddle
    }
}
