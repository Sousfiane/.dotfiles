import QtQuick
import qs.config

// A thin bar filled to `fraction` (0..1): the accent, the urgent colour past `warnAt` (the System tab's 85 %; 2 =
// never). `lit` brightens it as the pointer does everything else (Theme.hovered): a bar that can be clicked.
Rectangle {
    id: root

    property real fraction: 0
    property real warnAt: 0.85
    property bool lit: false
    property bool animated: true          // false for a fill that moves on its own (a track playing)

    readonly property color fill: fraction > warnAt ? Theme.urgent : Theme.accent

    implicitHeight: 4
    radius: height / 2
    color: lit ? Theme.hovered(Theme.surface) : Theme.surface

    Rectangle {
        height: parent.height
        radius: parent.radius
        width: parent.width * Math.max(0, Math.min(1, root.fraction))
        color: root.lit ? Theme.hovered(root.fill) : root.fill
        Behavior on width {
            enabled: root.animated
            Anim {}
        }
    }
}
