import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services.info
import qs.components.ui

// icon + temperature, description, high/low and place (hub header, lockscreen)
ColumnLayout {
    id: root

    property int iconSize: Theme.fontSize + 14
    property int tempSize: Theme.fontSize + 10
    property int descSize: Theme.fontSize - 2
    property int smallSize: Theme.fontSize - 3
    property int descWidth: 150         // the description elides past this

    visible: Weather.ready
    spacing: 0

    RowLayout {
        Layout.alignment: Qt.AlignRight
        spacing: 6

        Txt {
            text: Weather.icon
            font.pixelSize: root.iconSize
        }

        Txt {
            text: Weather.temp + "°"
            font.pixelSize: root.tempSize
            font.bold: true
        }
    }

    Txt {
        Layout.alignment: Qt.AlignRight
        Layout.maximumWidth: root.descWidth
        variant: "dim"
        font.pixelSize: root.descSize
        horizontalAlignment: Text.AlignRight
        elide: Text.ElideRight
        text: Weather.desc
    }

    Txt {
        Layout.alignment: Qt.AlignRight
        variant: "small"
        font.pixelSize: root.smallSize
        text: "↑" + Weather.high + "° ↓" + Weather.low + "°  " + Weather.area
    }
}
