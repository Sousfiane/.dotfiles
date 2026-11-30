import Quickshell.Widgets
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services.notifications
import qs.components.ui

// What a notification's card shows, in the toasts and the center: its picture, the app, summary and body.
// Children go at the end of the app's line (the center's time and ×).
RowLayout {
    id: root

    required property Notif notif
    property int imageSize: 64            // a real image: a rounded thumbnail
    property int iconSize: 40             // a plain app icon stays small
    property int bodyLines: 0             // 0 = all of them
    property real pictureTop: 0

    default property alias extras: header.data

    readonly property bool isImage: notif.image !== ""

    // hidden if it doesn't load (a file gone since, an image never saved)
    ClippingRectangle {
        readonly property int size: root.isImage ? root.imageSize : root.iconSize

        visible: (root.isImage || root.notif.iconSource !== "") && pic.status !== Image.Error
        Layout.alignment: Qt.AlignTop
        Layout.topMargin: root.pictureTop
        Layout.preferredWidth: size
        Layout.preferredHeight: size
        radius: root.isImage ? Theme.radius : 0
        color: "transparent"

        AppIcon {
            id: pic
            anchors.fill: parent
            source: root.isImage ? root.notif.image : root.notif.iconSource
            fillMode: root.isImage ? Image.PreserveAspectCrop : Image.PreserveAspectFit
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        Layout.alignment: Qt.AlignTop
        spacing: 2

        RowLayout {
            id: header
            Layout.fillWidth: true
            spacing: 8

            Txt {
                Layout.fillWidth: true
                variant: "dim"
                text: root.notif.appName
                elide: Text.ElideRight
            }
        }

        Txt {
            Layout.fillWidth: true
            font.bold: true
            text: root.notif.summary
            wrapMode: Text.Wrap
        }

        Txt {
            Layout.fillWidth: true
            visible: root.notif.body !== ""
            variant: "row"
            textFormat: Text.StyledText
            linkColor: Theme.accent
            text: root.notif.styledBody
            wrapMode: Text.Wrap
            maximumLineCount: root.bodyLines > 0 ? root.bodyLines : 2147483647
            elide: root.bodyLines > 0 ? Text.ElideRight : Text.ElideNone
        }
    }
}
