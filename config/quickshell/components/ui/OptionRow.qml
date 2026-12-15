import QtQuick
import QtQuick.Layouts
import qs.config

// One setting: its name and its choices as pills, the chosen one filled (the displays panel, the settings' pages), or
// with `toggle` a switch (its options Off and On, false and true, which h and l still step through).
SelectableCard {
    id: root

    property string label: ""
    property var options: []        // [{ label, value }]
    property var value
    property int labelWidth: 94
    property bool toggle: false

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
            leftMargin: root.labelWidth + 10
            right: parent.right
            rightMargin: 10
            top: parent.top
            topMargin: 7
        }
        spacing: 6

        Toggle {
            visible: root.toggle
            y: 1
            checked: root.value === true
            onToggled: {
                root.selectRequested();
                root.picked(!checked);
            }
        }

        Repeater {
            model: root.toggle ? [] : root.options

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
