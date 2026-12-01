import QtQuick
import QtQuick.Shapes
import qs.config

// A ring filled to `fraction` (0..1), what's inside it in the middle; `busy`, a part of it turns instead.
Item {
    id: root

    property real fraction: 0
    property bool busy: false
    property color color: Theme.accent
    property real thickness: 6

    default property alias content: middle.data

    implicitWidth: 96
    implicitHeight: 96

    property real shown: fraction
    Behavior on shown {
        Anim {
            duration: Motion.slow
            curve: Motion.enter
        }
    }
    property real turn: 0
    NumberAnimation on turn {
        running: root.busy && root.visible
        from: 0
        to: 360
        duration: 1400
        loops: Animation.Infinite
    }

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            fillColor: "transparent"
            strokeColor: Theme.surface
            strokeWidth: root.thickness
            capStyle: ShapePath.RoundCap

            PathAngleArc {
                centerX: root.width / 2
                centerY: root.height / 2
                radiusX: (root.width - root.thickness) / 2
                radiusY: radiusX
                startAngle: 0
                sweepAngle: 360
            }
        }

        ShapePath {
            fillColor: "transparent"
            strokeColor: root.busy || root.shown > 0.002 ? root.color : "transparent"
            strokeWidth: root.thickness
            capStyle: ShapePath.RoundCap

            PathAngleArc {
                centerX: root.width / 2
                centerY: root.height / 2
                radiusX: (root.width - root.thickness) / 2
                radiusY: radiusX
                startAngle: (root.busy ? root.turn : 0) - 90
                sweepAngle: root.busy ? 80 : 360 * Math.max(0, Math.min(1, root.shown))
            }
        }
    }

    Item {
        id: middle
        anchors.fill: parent
    }
}
