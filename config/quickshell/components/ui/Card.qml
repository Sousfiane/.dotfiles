import QtQuick
import qs.config

// A section's box, the same everywhere (Home, the settings' groups, System): filled, rounded, no outline, around one
// item that fills it (anchors.fill: parent) and as tall as that item wants.
Rectangle {
    id: root

    property real padding: 14

    default property alias content: inner.data
    readonly property Item body: inner.children.length > 0 ? inner.children[0] : null

    implicitHeight: (body?.implicitHeight ?? 0) + 2 * padding
    radius: Theme.radiusLarge
    color: Theme.card

    Item {
        id: inner
        anchors {
            fill: parent
            margins: root.padding
        }
    }
}
