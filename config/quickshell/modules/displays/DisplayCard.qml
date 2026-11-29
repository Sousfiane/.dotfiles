import QtQuick
import QtQuick.Layouts
import qs.config
import qs.components.ui

// A screen in the displays panel: its name, what it shows, and its switch.
SelectableCard {
    id: root

    required property var display
    property bool canToggle: true

    signal toggled

    Layout.fillWidth: true
    implicitHeight: 52

    RowLayout {
        anchors {
            fill: parent
            leftMargin: 10
            rightMargin: 10
        }
        spacing: 10

        Txt {
            Layout.preferredWidth: 26
            horizontalAlignment: Text.AlignHCenter
            text: Icons.shotMonitor
            color: !root.display.on ? Theme.dim : root.selected ? Theme.accent : Theme.fg
            font.pixelSize: Theme.fontSize + 6
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0

            Txt {
                Layout.fillWidth: true
                variant: "row"
                font.bold: root.selected
                text: root.display.title
                elide: Text.ElideRight
            }

            Txt {
                Layout.fillWidth: true
                variant: "small"
                text: root.display.name + " • " + (root.display.on ? `${root.display.width}×${root.display.height} • ${Math.round(root.display.rate)} Hz` + (root.display.scale !== 1 ? ` • ${Math.round(root.display.scale * 100)}%` : "") : "off")
                elide: Text.ElideRight
            }
        }

        Toggle {
            enabled: root.canToggle
            opacity: root.canToggle ? 1 : 0.4
            checked: root.display.on
            onToggled: root.toggled()
        }
    }
}
