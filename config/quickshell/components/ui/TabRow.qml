import QtQuick
import QtQuick.Layouts
import qs.config

// A panel's tabs, side by side, each with how many things it holds: each as wide as its label needs in bold (the
// chosen one's), so none is cut and none changes width when chosen, the room left shared between them.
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
            id: tab
            required property string modelData
            required property int index

            readonly property int count: root.counts[index] ?? 0

            TextMetrics {
                id: boldLabel
                font.family: Theme.font
                font.pixelSize: Theme.fontSize - 2
                font.bold: true
                text: tab.text
            }

            Layout.fillWidth: true
            Layout.minimumWidth: boldLabel.width + 18
            Layout.preferredWidth: boldLabel.width + 18
            fontSize: Theme.fontSize - 2
            active: root.current === index
            bold: active
            text: modelData + (count > 0 ? "  " + count : "")
            onClicked: root.picked(index)
        }
    }
}
