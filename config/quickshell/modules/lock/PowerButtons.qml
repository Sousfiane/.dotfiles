import Quickshell
import QtQuick
import qs.config

// Restart and shut down, in the corner of the login screen and of the lock screen. With `confirm` (the lock screen's: a
// session is open behind it, and anyone can click) a button asks for a second click, for 3 s. The theme is given, as
// LockFace's. In test mode (the login screen's) they only quit.
Row {
    id: root

    required property var colors
    required property string font
    required property int fontSize
    required property real panelAlpha
    required property real controlAlpha
    property bool confirm: false
    property bool testing: false

    property int armed: -1                  // the button waiting for its second click

    function press(index, command) {
        if (confirm && armed !== index) {
            armed = index;
            disarm.restart();
            return;
        }
        armed = -1;
        if (testing)
            Qt.quit();
        else
            Quickshell.execDetached(command);
    }

    spacing: 10
    opacity: enabled ? 1 : 0.4

    Timer {
        id: disarm
        interval: 3000
        onTriggered: root.armed = -1
    }

    Repeater {
        model: [
            {
                glyph: Icons.reboot,
                label: "Restart",
                command: ["systemctl", "reboot"]
            },
            {
                glyph: Icons.shutdown,
                label: "Shut down",
                command: ["systemctl", "poweroff"]
            }
        ]

        delegate: Rectangle {
            id: power
            required property var modelData
            required property int index
            readonly property bool armed: root.armed === index

            implicitWidth: row.implicitWidth + 28
            implicitHeight: 40
            radius: height / 2
            // the bar's fill, and its rows' on hover
            color: mouse.containsMouse ? Colors.alpha(root.colors.overlay, root.controlAlpha) : Colors.alpha(root.colors.base, root.panelAlpha)
            border.width: 1
            border.color: power.armed ? root.colors.love : mouse.containsMouse ? root.colors.iris : Colors.alpha(root.colors.text, 0.12)

            Row {
                id: row
                anchors.centerIn: parent
                spacing: 8

                Text {
                    text: power.modelData.glyph
                    color: root.colors.text
                    font.family: root.font
                    font.pixelSize: root.fontSize + 3
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: power.armed ? power.modelData.label + "? Click again" : power.modelData.label
                    color: root.colors.text
                    font.family: root.font
                    font.pixelSize: root.fontSize
                }
            }

            MouseArea {
                id: mouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.press(power.index, power.modelData.command)
            }
        }
    }
}
