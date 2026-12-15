import QtQuick
import QtQuick.Layouts
import qs.config

// A search box over a list (the launcher, the clipboard, the wallpapers, packages): a header when it has a title, the
// box, the list, a message when the list is empty, the hint. The box keeps the keyboard: up and down move through the
// list, Enter emits `accepted` with the current row. Rows are usually SearchRows.
ColumnLayout {
    id: root

    property alias icon: header.icon
    property alias title: header.title
    property alias subtitle: header.subtitle
    property alias placeholder: search.placeholder
    property alias text: search.text
    property alias model: list.model
    property alias delegate: list.delegate
    property alias rowSpacing: list.spacing
    property string emptyText: ""             // "" = nothing said about an empty list
    property alias hint: hintLine.keys
    readonly property alias list: list

    signal searched(string text)
    signal accepted(int index)

    spacing: Theme.sectionGap

    PanelHeader {
        id: header
        visible: title !== ""
    }

    SearchBox {
        id: search

        onTextChanged: {
            root.searched(text);
            list.reset();
        }
        onMoved: direction => list.step(direction)
        onAccepted: if (list.count > 0)
            root.accepted(list.currentIndex)
    }

    EmptyState {
        visible: list.count === 0 && root.emptyText !== ""
        text: root.emptyText
    }

    RowList {
        id: list
        Layout.fillWidth: true
        Layout.fillHeight: true
        currentIndex: 0

        // rows that come later (a folder read in the background) start on the first one
        onCountChanged: if (currentIndex < 0 || currentIndex >= count)
            currentIndex = count > 0 ? 0 : -1
    }

    Hint {
        id: hintLine
    }
}
