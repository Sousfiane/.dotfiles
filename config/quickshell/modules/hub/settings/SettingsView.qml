import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services
import qs.components.ui

// The hub's settings, as macOS's System Settings: the pages in a sidebar with a search field, the one on show
// on the right. Only that one exists, so the others read nothing. Panels.hubTab says which.
//
// Keys: a page's own come first; then Tab / Shift+Tab, and Ctrl+Tab / Ctrl+J K everywhere, go through the pages,
// Ctrl+F searches, Alt+Left goes Home.
RowLayout {
    id: root
    spacing: 16

    readonly property var page: SettingsPages.find(Panels.hubTab) ?? SettingsPages.all[0]

    // what the search leaves, grouped; all of them without one
    readonly property var groups: {
        const words = search.text.trim().toLowerCase().split(/\s+/).filter(w => w !== "");
        return SettingsPages.groups.map(g => g.filter(p => {
                const hay = (p.label + " " + p.words).toLowerCase().split(/\s+/);
                return words.every(w => hay.some(h => h.startsWith(w)));
            })).filter(g => g.length > 0);
    }

    function show(id) {
        Panels.hubTab = id;
    }

    function step(d) {
        const all = SettingsPages.all;
        const i = all.findIndex(p => p.id === page.id);
        show(all[(i + d + all.length) % all.length].id);
    }

    // the keyboard to the page, or to its own search box: that one has the focus in the loader. In a moment: opening
    // on a page, the panel takes the keyboard itself once everything is there
    function focusPage() {
        Qt.callLater(() => {
            if (pane?.item)
                (page.ownFocus ? pane : pane.item).forceActiveFocus();
        });
    }

    Keys.onPressed: event => {
        if (page.id === "system" && pane.item?.handleKey(event)) {
            event.accepted = true;
            return;
        }
        if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
            step(event.key === Qt.Key_Tab ? 1 : -1);
            event.accepted = true;
        }
    }

    Shortcut {
        sequences: ["Ctrl+Tab", "Ctrl+J"]
        onActivated: root.step(1)
    }
    Shortcut {
        sequences: ["Ctrl+Shift+Tab", "Ctrl+K"]
        onActivated: root.step(-1)
    }
    Shortcut {
        sequence: "Ctrl+F"
        onActivated: search.forceActiveFocus()
    }

    // ---------- the sidebar ----------
    Rectangle {
        Layout.preferredWidth: 204
        Layout.fillHeight: true
        radius: Theme.radiusLarge
        color: Theme.withAlpha(Theme.overlay, 0.35)

        ColumnLayout {
            anchors {
                fill: parent
                margins: 8
            }
            spacing: 8

            RowLayout {
                Layout.fillWidth: true
                spacing: 4

                IconButton {
                    icon: Icons.chevronLeft
                    color: Theme.dim
                    hoverColor: Theme.accent
                    onClicked: root.show("home")
                }

                InputField {
                    id: search
                    placeholder: "Search"
                    implicitHeight: 28
                    borderWidth: activeFocus ? 1 : 0

                    // Enter: the first page found
                    onAccepted: {
                        const first = root.groups[0]?.[0];
                        if (!first)
                            return;
                        const same = first.id === root.page.id;
                        text = "";
                        root.show(first.id);
                        if (same)
                            root.focusPage();
                    }
                    onCancelled: {
                        text = "";
                        root.focusPage();
                    }
                }
            }

            Flickable {
                Layout.fillWidth: true
                Layout.fillHeight: true
                contentHeight: rows.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                ColumnLayout {
                    id: rows
                    width: parent.width
                    spacing: 12

                    Repeater {
                        model: root.groups

                        delegate: ColumnLayout {
                            id: group
                            required property var modelData

                            Layout.fillWidth: true
                            spacing: 1

                            Repeater {
                                model: group.modelData

                                delegate: SidebarRow {
                                    required property var modelData

                                    page: modelData
                                    current: root.page.id === modelData.id
                                    onClicked: root.show(modelData.id)
                                }
                            }
                        }
                    }

                    EmptyState {
                        visible: root.groups.length === 0
                        text: "Nothing found"
                    }
                }
            }
        }
    }

    // ---------- the page ----------
    Flickable {
        id: flick
        Layout.fillWidth: true
        Layout.fillHeight: true
        contentHeight: pane.height
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        interactive: contentHeight > height

        Loader {
            id: pane
            width: flick.width
            height: root.page.fill ? flick.height : (item?.implicitHeight ?? 0)
            asynchronous: root.page.async ?? false
            sourceComponent: root.page.view
            onLoaded: {
                flick.contentY = 0;
                root.focusPage();
                fadeIn.restart();
            }

            Anim {
                id: fadeIn
                target: pane
                property: "opacity"
                from: 0
                to: 1
                curve: Motion.enter
            }
        }
    }
}
