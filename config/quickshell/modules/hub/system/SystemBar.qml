import QtQuick
import QtQuick.Layouts
import qs.components.ui

// A named bar with its figure, in a box of the hub's System tab: "Swap ▬▬▬▬▬ 0.0 / 8.0 GB".
RowLayout {
    id: root

    property string name
    property string text: ""
    property real fraction: 0

    Layout.fillWidth: true
    spacing: 8

    Txt {
        Layout.preferredWidth: 64
        variant: "small"
        text: root.name
        elide: Text.ElideMiddle
    }

    Meter {
        Layout.fillWidth: true
        fraction: root.fraction
    }

    Txt {
        Layout.preferredWidth: 104
        horizontalAlignment: Text.AlignRight
        variant: "small"
        text: root.text
    }
}
