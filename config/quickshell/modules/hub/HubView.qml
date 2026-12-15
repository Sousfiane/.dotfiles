import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.config
import qs.services.shell
import qs.components.ui
import qs.modules.hub.home
import qs.modules.pickers

// The hub's content, as macOS's System Settings: the pages in a sidebar with a search field, the one on show on
// the right. Only that one exists, so the others read nothing; Home alone stays, hidden. Hub.tab says which.
//
// Keys: a page's own come first; then Tab / Shift+Tab, and Ctrl+Tab / Ctrl+J K everywhere, go through the pages,
// Ctrl+F searches, Alt+Left goes Home. On Home, a picker's letter (Pickers) opens its page, a comma the settings.
RowLayout {
    id: root
    spacing: 16

    readonly property var page: HubPages.find(Hub.tab) ?? HubPages.all[0]
    readonly property bool onHome: page.id === "home"

    // a closed hub is back on Home
    Component.onDestruction: Hub.tab = "home"

    onOnHomeChanged: if (onHome) {
        flick.contentY = 0;
        focusPage();
        homeFade.restart();
    }

    // what the search leaves, grouped; all of them without one
    readonly property var groups: {
        const words = search.text.trim().toLowerCase().split(/\s+/).filter(w => w !== "");
        return HubPages.groups.map(g => g.filter(p => {
                const hay = (p.label + " " + p.words).toLowerCase().split(/\s+/);
                return words.every(w => hay.some(h => h.startsWith(w)));
            })).filter(g => g.length > 0);
    }

    function show(id) {
        Hub.tab = id;
    }

    function step(d) {
        const all = HubPages.all;
        const i = all.findIndex(p => p.id === page.id);
        show(all[(i + d + all.length) % all.length].id);
    }

    // the keyboard to the page, or to its own search box: that one has the focus in the loader. In a moment: opening
    // on a page, the panel takes the keyboard itself once everything is there
    function focusPage() {
        Qt.callLater(() => {
            if (!root)               // gone already when the change came from closing
                return;
            if (onHome)
                root.forceActiveFocus();
            else if (pane.item)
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
        } else if (onHome && !search.activeFocus) {
            event.accepted = homeKey(event);
        }
    }

    function homeKey(event) {
        const letter = event.text.toLowerCase();
        const picker = Pickers.all.find(p => p.key === letter);
        if (letter === ",")
            show(Hub.lastPage);
        else if (picker)
            show(picker.id);
        else
            return home.handleKey(event.key);
        return true;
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
        enabled: !root.onHome
        sequence: "Alt+Left"
        onActivated: root.show("home")
    }
    Shortcut {
        sequence: "Ctrl+F"
        onActivated: search.forceActiveFocus()
    }

    // ---------- the sidebar ----------
    Rectangle {
        Layout.preferredWidth: 192
        Layout.fillHeight: true
        radius: Theme.radiusLarge
        color: Theme.card

        ColumnLayout {
            anchors {
                fill: parent
                margins: 8
            }
            spacing: 8

            InputField {
                id: search
                placeholder: "Search"
                implicitHeight: 28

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

            Flickable {
                id: sidebar
                Layout.fillWidth: true
                Layout.fillHeight: true

                // a row kept on screen, when the sidebar is taller than the card. Called later as it is, not from a
                // function of the row's: a search replaces the rows, which may be gone by then
                function reveal(row) {
                    if (!row)
                        return;
                    const y = row.mapToItem(contentItem, 0, 0).y;
                    contentY = Math.max(0, y + row.height - height, Math.min(contentY, y));
                }

                contentHeight: rows.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                // taller than the card: the lists' bar, as the page's, in a gutter while it can scroll
                readonly property real gutter: contentHeight > height ? sidebarBar.width + 4 : 0
                ScrollBar.vertical: Scroller {
                    id: sidebarBar
                }

                ColumnLayout {
                    id: rows
                    width: sidebar.width - sidebar.gutter
                    spacing: 10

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
                                    id: row
                                    required property var modelData

                                    page: modelData
                                    current: root.page.id === modelData.id
                                    onClicked: root.show(modelData.id)
                                    onCurrentChanged: if (current)
                                        Qt.callLater(sidebar.reveal, row)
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
        contentHeight: root.onHome ? home.height : pane.height
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        interactive: contentHeight > height

        // a page taller than the hub (Window Rules) scrolls with the lists' bar, beside it: a gutter while it can
        readonly property real gutter: contentHeight > height ? pageBar.width + 6 : 0
        ScrollBar.vertical: Scroller {
            id: pageBar
        }

        HubHome {
            id: home
            visible: root.onHome
            width: flick.width - flick.gutter
            height: Math.max(flick.height, implicitHeight)
            onPicked: id => root.show(id)

            Anim {
                id: homeFade
                target: home
                property: "opacity"
                from: 0
                to: 1
                curve: Motion.enter
            }
        }

        Loader {
            id: pane
            width: flick.width - flick.gutter
            height: root.page.fill ? flick.height : (item?.implicitHeight ?? 0)
            asynchronous: root.page.async ?? false
            sourceComponent: root.page.view ?? null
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
