import Quickshell
import QtQuick
import qs.config
import qs.components.ui

// What the Install and Remove pickers are: a search box over a list of packages, one picked with Enter or a
// click.
SearchList {
    id: view

    property var packages: []
    property var tagsOf: p => []              // [{ text, color }]
    property string query: ""                 // what the box starts with

    signal picked(var pkg)

    Component.onCompleted: text = query
    rowSpacing: 2
    model: ScriptModel {
        values: view.packages
    }

    onAccepted: index => {
        const pkg = view.packages[index];
        if (pkg)
            view.picked(pkg);
    }

    delegate: PackageRow {
        required property var modelData
        required property int index

        width: ListView.view.rowWidth
        current: ListView.isCurrentItem
        name: modelData.name
        version: modelData.version
        description: modelData.description ?? ""
        tags: view.tagsOf(modelData)

        onMoved: view.list.currentIndex = index
        onClicked: view.picked(modelData)
    }
}
