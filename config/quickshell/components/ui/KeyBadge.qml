import QtQuick
import qs.config

// a key of the keyboard, or a shortcut letter, in a small frame
Rectangle {
    property alias text: label.text
    property alias textColor: label.color

    implicitWidth: Math.max(22, label.implicitWidth + 12)
    implicitHeight: 22
    radius: Theme.radius
    color: Theme.surface
    border.width: 1
    border.color: Theme.border

    Txt {
        id: label
        anchors.centerIn: parent
        variant: "small"
    }
}
