import QtQuick
import QtQuick.Layouts
import qs.config

// A keyboard menu (power, screenshot): a header, then one MenuRow per action, run with Enter, a click or its own key.
//   actions   [{ key, label, icon }]
ColumnLayout {
    id: root

    property alias icon: header.icon
    property alias title: header.title
    property alias subtitle: header.subtitle
    property alias hint: hintLine.keys
    property var actions: []
    property int rowHeight: 44

    signal picked(var action)

    spacing: Theme.sectionGap

    Selection {
        id: nav
        count: root.actions.length
    }

    Keys.onPressed: event => {
        if (nav.navigate(event))
            return;
        const enter = event.key === Qt.Key_Return || event.key === Qt.Key_Enter;
        const action = enter ? actions[nav.index] : actions.find(a => a.key === event.text.toUpperCase());
        if (!action)
            return;
        picked(action);
        event.accepted = true;
    }

    PanelHeader {
        id: header
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 4

        Repeater {
            model: root.actions

            delegate: MenuRow {
                required property var modelData
                required property int index

                implicitHeight: root.rowHeight
                icon: modelData.icon
                label: modelData.label
                key: modelData.key
                selected: nav.index === index
                onPointed: nav.select(index)
                onSelectRequested: root.picked(modelData)
            }
        }
    }

    Hint {
        id: hintLine
    }
}
