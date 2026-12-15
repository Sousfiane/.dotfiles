import QtQuick
import QtQuick.Layouts
import qs.config

// The top of a panel: icon, title and subtitle on the left, its actions (pills, switches) on the right.
RowLayout {
    id: root

    property string icon: ""
    property string iconSource: ""        // an image (an app's icon) instead of the glyph
    property color iconColor: Theme.accent
    property string title: ""
    property string subtitle: ""
    property string titleVariant: "title"   // a Txt variant, always bold: "body" in a small card
    property color subtitleColor: Theme.dim
    property int subtitleElide: Text.ElideRight   // ElideLeft keeps the end of a path in sight

    // children (pills, switches...) are placed on the right
    default property alias actions: actionRow.data

    Layout.fillWidth: true
    spacing: 10

    AppIcon {
        visible: root.iconSource !== ""
        implicitSize: 22
        source: root.iconSource
    }

    Txt {
        visible: root.icon !== "" && root.iconSource === ""
        text: root.icon
        color: root.iconColor
        Behavior on color {
            CAnim {}
        }
        font.pixelSize: Theme.fontSize + 6
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 0

        Txt {
            Layout.fillWidth: true
            elide: Text.ElideRight
            text: root.title
            variant: root.titleVariant
            font.bold: true
        }

        Txt {
            Layout.fillWidth: true
            visible: root.subtitle !== ""
            variant: "small"
            color: root.subtitleColor
            elide: root.subtitleElide
            text: root.subtitle
        }
    }

    RowLayout {
        id: actionRow
        spacing: 8
    }
}
