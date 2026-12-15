import QtQuick
import QtQuick.Layouts
import qs.config
import qs.components.ui

// one line of the dock's right-click menu: a clickable ListRow
ListRow {
    id: root

    property string text: ""
    property bool active: false       // the focused window: shown in the accent
    property bool danger: false       // closes something: turns red on hover

    implicitHeight: 28
    clickable: true

    Txt {
        Layout.fillWidth: true
        variant: "row"
        text: root.text
        elide: Text.ElideRight
        color: root.danger && root.hovered ? Theme.urgent : root.active ? Theme.accent : Theme.fg
    }
}
