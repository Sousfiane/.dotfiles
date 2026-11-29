import QtQuick
import QtQuick.Layouts
import qs.config
import qs.components.ui

// One setting in the displays panel: its name and its choices as pills, the chosen one filled.
SelectableCard {
    id: root

    property string label: ""
    property var options: []        // [{ label, value }]
    property var value

    signal picked(var value)

    Layout.fillWidth: true
    implicitHeight: pills.implicitHeight + 14

    Txt {
        anchors {
            left: parent.left
            leftMargin: 10
            top: parent.top
            topMargin: 7
        }
        height: 24
        verticalAlignment: Text.AlignVCenter
        variant: "dim"
        color: root.selected ? Theme.fg : Theme.dim
        text: root.label
    }

    Flow {
        id: pills
        anchors {
            left: parent.left
            leftMargin: 104
            right: parent.right
            rightMargin: 10
            top: parent.top
            topMargin: 7
        }
        spacing: 6

        Repeater {
            model: root.options

            delegate: Pill {
                required property var modelData

                text: modelData.label
                active: modelData.value === root.value
                onClicked: {
                    root.selectRequested();
                    root.picked(modelData.value);
                }
            }
        }
    }
}
