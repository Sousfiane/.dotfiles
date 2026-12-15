import Quickshell
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.components.ui

// What the Install and Remove pickers are: a search box over a list of packages, one picked with Enter or a
// click.
ColumnLayout {
    id: view

    property alias icon: header.icon
    property alias title: header.title
    property alias subtitle: header.subtitle
    property alias placeholder: search.placeholder
    property alias hint: hintLine.keys
    property string emptyText: ""             // "" = nothing said about an empty list

    property var packages: []
    property var tagsOf: p => []              // [{ text, color }]
    property string query: ""                 // what the box starts with

    signal searched(string text)
    signal picked(var pkg)

    spacing: Theme.sectionGap

    PanelHeader {
        id: header
    }

    SearchBox {
        id: search

        Component.onCompleted: text = view.query
        onTextChanged: {
            view.searched(text);
            list.reset();
        }
        onMoved: direction => list.step(direction)
        onAccepted: {
            const pkg = view.packages[list.currentIndex];
            if (pkg)
                view.picked(pkg);
        }
    }

    EmptyState {
        visible: list.count === 0 && view.emptyText !== ""
        text: view.emptyText
    }

    RowList {
        id: list
        Layout.fillWidth: true
        Layout.fillHeight: true
        spacing: 2
        model: ScriptModel {
            values: view.packages
        }
        currentIndex: 0

        delegate: PackageRow {
            required property var modelData
            required property int index

            width: ListView.view.rowWidth
            current: ListView.isCurrentItem
            name: modelData.name
            version: modelData.version
            description: modelData.description ?? ""
            tags: view.tagsOf(modelData)

            onMoved: list.currentIndex = index
            onClicked: view.picked(modelData)
        }
    }

    Hint {
        id: hintLine
    }
}
