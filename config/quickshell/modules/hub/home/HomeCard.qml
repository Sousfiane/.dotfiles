import QtQuick
import qs.config

// A card of the hub's Home: a filled rounded box, the colour of the settings pages' groups (CardGroup), around one
// item that fills it (anchors.fill: parent) and as tall as that item wants.
Rectangle {
    id: root

    property real padding: 14

    default property alias content: inner.data
    readonly property Item body: inner.children.length > 0 ? inner.children[0] : null

    implicitHeight: (body?.implicitHeight ?? 0) + 2 * padding
    radius: Theme.radiusLarge
    color: Theme.withAlpha(Theme.overlay, 0.35)

    Item {
        id: inner
        anchors {
            fill: parent
            margins: root.padding
        }
    }
}
