import QtQuick
import qs.config
import qs.components.ui

// A thin bar filled to `fraction` (0..1): the accent, the urgent colour past 85%.
Rectangle {
    id: root

    property real fraction: 0

    implicitHeight: 4
    radius: height / 2
    color: Theme.surface

    Rectangle {
        height: parent.height
        radius: parent.radius
        width: parent.width * Math.max(0, Math.min(1, root.fraction))
        color: root.fraction > 0.85 ? Theme.urgent : Theme.accent
        Behavior on width {
            Anim {}
        }
    }
}
