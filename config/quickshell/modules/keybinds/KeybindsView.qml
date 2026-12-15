import Quickshell
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services.software
import qs.components.ui

// Keybinds: the Hyprland shortcuts, under the section headers of hypr/config/binds/, filtered as you type (by what
// they do or by their keys: "shift", "tab"). Read from Hyprland each time it opens, so it shows what's
// really bound. Opened from the hub (?).
// Shown in its own panel and as a page of the hub's settings.
ColumnLayout {
    id: view

    // read from Hyprland each time it appears
    Component.onCompleted: Keybinds.refresh()

    property string filter: ""
    readonly property var shown: {
        const words = filter.trim().toLowerCase().split(/\s+/).filter(w => w !== "");
        if (words.length === 0)
            return Keybinds.binds;
        // every word must be in the description, the section or the keys
        return Keybinds.binds.filter(b => {
            const hay = (b.description + " " + b.section + " " + b.keys.map(k => k.join(" ")).join(" ")).toLowerCase();
            return words.every(w => hay.includes(w));
        });
    }

    spacing: Theme.sectionGap

    PanelHeader {
        icon: Icons.keyboard
        title: "Keybinds"
        subtitle: Keybinds.error !== "" ? Keybinds.error : Keybinds.loading && Keybinds.binds.length === 0 ? "reading…" : Fmt.plural(Keybinds.binds.length, "shortcut")
        subtitleColor: Keybinds.error !== "" ? Theme.urgent : Theme.dim
    }

    SearchBox {
        placeholder: "What it does, or its keys..."

        onTextChanged: {
            view.filter = text;
            list.positionViewAtBeginning();
        }
        // nothing to run: the arrows scroll
        onMoved: direction => {
            if (direction === "down")
                list.flick(0, -800);
            else if (direction === "up")
                list.flick(0, 800);
        }
    }

    EmptyState {
        visible: list.count === 0 && !Keybinds.loading
        text: "No shortcut matches"
    }

    RowList {
        id: list
        Layout.fillWidth: true
        Layout.fillHeight: true
        spacing: 2
        boundsBehavior: Flickable.StopAtBounds
        model: ScriptModel {
            values: view.shown
        }

        // each row, with its section's name above it when it's the first of the section
        delegate: Column {
            id: entry

            required property var modelData
            required property int index

            readonly property bool firstOfSection: index === 0 || view.shown[index - 1]?.section !== modelData.section

            width: ListView.view.rowWidth

            // in a Column: its height holds the gap above it
            Item {
                visible: entry.firstOfSection
                width: parent.width
                height: label.implicitHeight + (entry.index === 0 ? 2 : 12) + 4

                SectionLabel {
                    id: label
                    anchors {
                        left: parent.left
                        right: parent.right
                        bottom: parent.bottom
                        bottomMargin: 4
                    }
                    text: entry.modelData.section
                }
            }

            ListRow {
                id: row

                readonly property var modelData: entry.modelData

                width: parent.width
                implicitHeight: 32

                Txt {
                    Layout.fillWidth: true
                    variant: "row"
                    text: row.modelData.description
                    elide: Text.ElideRight
                }

                // each key combination: its keys side by side in small frames; several combos joined by "or"
                Repeater {
                    model: row.modelData.keys

                    delegate: RowLayout {
                        id: combo

                        required property var modelData
                        required property int index

                        spacing: 4

                        Txt {
                            visible: combo.index > 0
                            Layout.leftMargin: 4
                            Layout.rightMargin: 4
                            variant: "small"
                            text: "or"
                        }

                        Repeater {
                            model: combo.modelData

                            delegate: KeyBadge {
                                required property string modelData

                                implicitHeight: 20
                                radius: Theme.radiusSmall
                                textColor: Theme.fg
                                text: modelData
                            }
                        }
                    }
                }
            }
        }
    }

    Hint {
        keys: "Type to filter • ↑ ↓ scroll • Esc close"
    }
}
