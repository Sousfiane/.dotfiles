import QtQuick
import QtQuick.Layouts
import qs.config

// A panel's tabs, side by side and as wide as each other, each with how many things it holds.
RowLayout {
    id: root

    property var labels: []
    property var counts: []         // by tab; 0 or none: no figure
    property int current: 0

    signal picked(int index)

    Layout.fillWidth: true
    spacing: 6

    Repeater {
        model: root.labels

        delegate: Pill {
            required property string modelData
            required property int index

            readonly property int count: root.counts[index] ?? 0

            Layout.fillWidth: true
            Layout.preferredWidth: 1
            fontSize: Theme.fontSize - 2
            active: root.current === index
            bold: active
            text: modelData + (count > 0 ? "  " + count : "")
            onClicked: root.picked(index)
        }
    }
}
