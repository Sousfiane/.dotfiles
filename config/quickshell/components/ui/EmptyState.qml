import QtQuick
import QtQuick.Layouts

// the centered message a panel shows instead of an empty list; with `fill`, in the middle of the place the list
// would take (ScrollList)
Txt {
    property bool fill: false

    Layout.fillWidth: true
    Layout.fillHeight: fill
    Layout.topMargin: 8
    Layout.bottomMargin: 8
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
    wrapMode: Text.Wrap
    variant: "dim"
}
