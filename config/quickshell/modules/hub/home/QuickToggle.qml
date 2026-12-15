import QtQuick
import QtQuick.Layouts
import qs.config
import qs.components.ui

// A quick toggle in the hub, as macOS's Control Center draws one: its icon in a circle, filled with the accent while
// it is on, then its name over its state.
Rectangle {
    id: root

    property string icon: ""
    property string label: ""
    property string status: active ? "On" : "Off"   // under the name: "On", a network's name...
    property bool active: false
    property bool available: true     // false: dimmed and does nothing (no Wi-Fi card, no Bluetooth adapter)

    signal clicked
    signal detail                    // right click: its page in the settings

    readonly property bool hovered: mouse.containsMouse && available

    Layout.fillWidth: true
    Layout.preferredWidth: 1
    implicitHeight: 56
    radius: Theme.radiusLarge
    opacity: available ? 1 : 0.4
    color: Theme.withAlpha(active ? Theme.accent : Theme.overlay, active ? (hovered ? 0.3 : 0.2) : (hovered ? 0.6 : 0.35))
    Behavior on color {
        CAnim {}
    }

    Rectangle {
        id: badge
        anchors {
            left: parent.left
            leftMargin: 12
            verticalCenter: parent.verticalCenter
        }
        width: 32
        height: 32
        radius: height / 2
        color: root.active ? Theme.accent : Theme.surface
        Behavior on color {
            CAnim {}
        }

        Txt {
            anchors.centerIn: parent
            text: root.icon
            color: root.active ? Theme.bgSolid : Theme.fg
            font.pixelSize: Theme.fontSize + 3
        }
    }

    Column {
        anchors {
            left: badge.right
            leftMargin: 10
            right: parent.right
            rightMargin: 10
            verticalCenter: parent.verticalCenter
        }
        spacing: 1

        Txt {
            width: parent.width
            variant: "row"
            font.bold: true
            elide: Text.ElideRight
            text: root.label
        }

        Txt {
            width: parent.width
            variant: "small"
            elide: Text.ElideRight
            color: root.active ? Theme.accent : Theme.dim
            text: root.status
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: root.available ? Qt.PointingHandCursor : Qt.ArrowCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton)
                root.detail();
            else if (root.available)
                root.clicked();
        }
    }
}
