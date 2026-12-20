import QtQuick
import QtQuick.Layouts

// A name over a smaller line about it (a window's title, a screen's mode), both cut short to their place; no second
// line without a `detail`.
ColumnLayout {
    id: root

    property string title: ""
    property string detail: ""
    property string detailVariant: "small"      // a Txt variant
    property bool bold: true

    Layout.fillWidth: true
    spacing: 0

    Txt {
        Layout.fillWidth: true
        variant: "row"
        font.bold: root.bold
        text: root.title
        elide: Text.ElideRight
    }

    Txt {
        Layout.fillWidth: true
        visible: root.detail !== ""
        variant: root.detailVariant
        text: root.detail
        elide: Text.ElideRight
    }
}
