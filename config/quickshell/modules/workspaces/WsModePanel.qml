import QtQuick
import QtQuick.Layouts
import qs.services.windows
import qs.components.panel
import qs.components.ui

// The menu of the glyph after the workspace dots: the workspace's mode, tiled (a main window and the stack) or floating
// (services/windows/WsMode.qml), each with its number. It opens on the one it has.
DropdownPanel {
    name: "wsmode"
    ipc: false                            // opened from the bar, for its workspace
    edge: "left"
    cardWidth: 280

    ColumnLayout {
        spacing: 12

        Selection {
            id: nav
            count: WsMode.options.length
        }

        // the row of the mode it has, at each opening
        Connections {
            target: WsMode

            function onOpenChanged() {
                if (WsMode.open)
                    nav.select(WsMode.options.indexOf(WsMode.option(WsMode.menuWs)));
            }
        }

        Keys.onPressed: event => {
            if (nav.navigate(event))
                return;
            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                WsMode.choose(WsMode.options[nav.index].mode);
            else {
                const o = WsMode.options.find(x => x.key === event.text);
                if (!o)
                    return;
                WsMode.choose(o.mode);
            }
            event.accepted = true;
        }

        PanelHeader {
            icon: WsMode.option(WsMode.menuWs).icon
            title: "Workspace " + WsMode.menuWs
            subtitle: WsMode.option(WsMode.menuWs).label
        }

        Divider {}

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 4

            Repeater {
                model: WsMode.options

                delegate: MenuRow {
                    required property var modelData
                    required property int index

                    icon: modelData.icon
                    label: modelData.label
                    key: modelData.key
                    selected: nav.index === index
                    onEntered: nav.select(index)
                    onClicked: WsMode.choose(modelData.mode)
                }
            }
        }

        Hint {
            text: "j k select • Enter set • Esc close"
        }
    }
}
