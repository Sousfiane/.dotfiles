import QtQuick
import qs.config
import qs.services.system
import qs.components.ui

// A figure of a process list (ProcessList.qml), or its column's name in the header: with a sortKey, a click
// there orders the list (the GPU's with `gpu`) by it, and an arrow beside the name shows the column that does.
Txt {
    id: cell

    property bool header: false
    property color ink: Theme.fg
    property bool gpu: false
    property string sortKey: ""
    readonly property var sort: gpu ? Processes.gpuSort : Processes.sort
    // this column orders the list: 1 lowest first, -1 highest first
    readonly property int order: header && sortKey !== "" && sort.key === sortKey ? (sort.desc ? -1 : 1) : 0

    horizontalAlignment: Text.AlignRight
    variant: "small"
    font.bold: header
    color: header ? (mouse.containsMouse ? Theme.fg : Theme.accent) : ink
    elide: Text.ElideRight

    // beside the name, on the side away from the column's edge
    Txt {
        visible: cell.order !== 0
        x: cell.horizontalAlignment === Text.AlignRight ? cell.width - cell.contentWidth - width - 2 : cell.contentWidth + 2
        anchors.verticalCenter: parent.verticalCenter
        variant: "small"
        font.bold: true
        color: Theme.accent
        text: cell.order < 0 ? "↓" : "↑"
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        enabled: cell.header && cell.sortKey !== ""
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: Processes.setSort(cell.gpu, cell.sortKey)
    }
}
