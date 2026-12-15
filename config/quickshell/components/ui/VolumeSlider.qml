import QtQuick
import qs.config

// A volume slider (the mixer's rows, the hub's now playing): a click or a drag sets it, the wheel moves it by 5%. Goes
// past 100% up to `max`, with a mark at 100% and the fill in the urgent colour past it; dim while muted.
Item {
    id: root

    property real value: 0
    property real max: 1.5
    property bool muted: false
    property real thickness: 8        // the bar's; the place to click stays 18 high

    signal moved(real value)         // where it was clicked or dragged to, 0..max
    signal stepped(real delta)       // the wheel: +0.05 or -0.05
    signal pressed

    implicitHeight: 18

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: root.thickness
        radius: height / 2
        color: Theme.surface

        Rectangle {
            width: parent.width * Math.min(root.value / root.max, 1)
            height: parent.height
            radius: height / 2
            color: root.muted ? Theme.dim : (root.value > 1 ? Theme.urgent : Theme.accent)
        }

        // 100% marker
        Rectangle {
            visible: root.max > 1
            x: parent.width / root.max - 1
            y: -2
            width: 2
            height: parent.height + 4
            color: Theme.dim
            opacity: 0.6
        }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        // keep the drag until release, even when the pointer leaves the slider:
        // otherwise a list around it takes it over as a flick once the pointer drifts vertically
        preventStealing: true

        function setFrom(x) {
            root.moved(Math.max(0, Math.min(1, x / width)) * root.max);
        }

        onPressed: mouse => {
            root.pressed();
            setFrom(mouse.x);
        }
        onPositionChanged: mouse => {
            if (pressed)
                setFrom(mouse.x);
        }
        onWheel: wheel => root.stepped(wheel.angleDelta.y > 0 ? 0.05 : -0.05)
    }
}
