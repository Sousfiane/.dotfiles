import QtQuick
import qs.config
import qs.components.ui

// A figure of a process list (ProcessList.qml), or its column's name in the header.
Txt {
    property bool header: false
    property color ink: Theme.fg

    horizontalAlignment: Text.AlignRight
    variant: "small"
    font.bold: header
    color: header ? Theme.accent : ink
    elide: Text.ElideRight
}
