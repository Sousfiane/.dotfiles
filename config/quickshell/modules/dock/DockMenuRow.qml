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
    property bool checked: false      // a setting that is on: a check mark on the right

    implicitHeight: 28
    clickable: true

    Txt {
        Layout.fillWidth: true
        variant: "row"
        text: root.text
        elide: Text.ElideRight
        color: root.danger && root.hovered ? Theme.urgent : root.active ? Theme.accent : Theme.fg
    }

    Txt {
        visible: root.checked
        variant: "row"
        text: Icons.check
        color: Theme.accent
    }
}
