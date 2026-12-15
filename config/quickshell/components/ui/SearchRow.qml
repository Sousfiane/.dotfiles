import Quickshell.Widgets
import QtQuick
import QtQuick.Layouts
import qs.config

// A row of a SearchList: something on the left (a picture, an app's icon or a glyph), the name, a badge, a detail on
// the right. Moving the pointer over it makes it current, a click is `clicked`.
Rectangle {
    id: row

    required property int index

    property string text: ""
    property int elide: Text.ElideRight
    property int lines: 1                     // more: a long name wraps onto them, the row grows with it
    property string detail: ""
    property string image: ""                 // a picture (a wallpaper, a copied image), cropped to the slot
    property string iconSource: ""            // an app's icon
    property string glyph: ""                 // when there's neither
    property color glyphColor: Theme.dim
    property real glyphSize: Theme.fontSize + 4
    property real leadWidth: 24               // the left slot: wider for pictures
    property real leadHeight: 24              // and taller: the row grows with it
    property string badge: ""                 // a glyph after the name (pinned, the current one)
    property color badgeColor: Theme.dim
    property alias acceptedButtons: mouse.acceptedButtons

    signal clicked(var mouse)

    width: ListView.view.rowWidth
    height: Math.max(36, leadHeight + 12, label.implicitHeight + 16)
    radius: Theme.radius
    color: ListView.isCurrentItem ? Theme.surface : Theme.surfaceClear
    Behavior on color {
        CAnim {}
    }

    MotionArea {
        id: mouse
        anchors.fill: parent
        onMoved: row.ListView.view.currentIndex = row.index
        onClicked: m => row.clicked(m)
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 8
        anchors.rightMargin: 10
        spacing: 10

        Item {
            Layout.preferredWidth: row.leadWidth
            Layout.preferredHeight: row.leadHeight

            ClippingRectangle {
                anchors.fill: parent
                visible: row.image !== ""
                radius: Theme.radiusSmall
                color: Theme.bgSolid

                Image {
                    anchors.fill: parent
                    source: row.image
                    sourceSize.width: 2 * row.leadWidth      // decoded at thumbnail size, not full resolution
                    asynchronous: true
                    cache: true
                    fillMode: Image.PreserveAspectCrop
                }
            }

            AppIcon {
                anchors.centerIn: parent
                visible: row.image === "" && row.iconSource !== ""
                implicitSize: 24
                source: row.image === "" ? row.iconSource : ""
            }

            Txt {
                anchors.centerIn: parent
                visible: row.image === "" && row.iconSource === ""
                text: row.glyph
                color: row.glyphColor
                font.pixelSize: row.glyphSize
            }
        }

        Txt {
            id: label
            Layout.fillWidth: true
            text: row.text
            elide: row.elide
            wrapMode: row.lines > 1 ? Text.WrapAtWordBoundaryOrAnywhere : Text.NoWrap
            maximumLineCount: row.lines
        }

        Txt {
            visible: row.badge !== ""
            variant: "dim"
            color: row.badgeColor
            text: row.badge
        }

        Txt {
            Layout.maximumWidth: row.width * 0.4
            visible: text !== ""
            variant: "dim"
            text: row.detail
            elide: Text.ElideRight
        }
    }
}
