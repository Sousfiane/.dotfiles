import QtQuick
import qs.config

// A line of a diff (a list's modelData), coloured like git's.
Rectangle {
    id: line
    required property string modelData

    readonly property string kind: modelData.startsWith("+") ? "add" : modelData.startsWith("-") ? "del" : modelData.startsWith("@@") ? "hunk" : "ctx"

    width: ListView.view.rowWidth
    height: lineText.implicitHeight + (kind === "hunk" ? 8 : 0)
    color: kind === "add" ? Theme.withAlpha(Theme.foam, 0.10) : kind === "del" ? Theme.withAlpha(Theme.love, 0.10) : "transparent"

    Txt {
        id: lineText
        anchors {
            left: parent.left
            right: parent.right
            verticalCenter: parent.verticalCenter
            leftMargin: 6
            rightMargin: 6
        }
        text: line.modelData === "" ? " " : line.modelData
        wrapMode: Text.WrapAnywhere
        font.pixelSize: Theme.fontSize - 2
        color: line.kind === "add" ? Theme.foam : line.kind === "del" ? Theme.love : line.kind === "hunk" ? Theme.iris : Theme.subtle
    }
}
