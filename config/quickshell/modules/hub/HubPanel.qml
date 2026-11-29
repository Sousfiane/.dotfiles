import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services
import qs.components.panel
import qs.components.ui
import qs.modules.hub.home
import qs.modules.hub.settings
import qs.modules.pickers

// The hub (SUPER + ALT + Space, or the clock), after macOS: Home is its Control Center, the settings
// (SUPER + ,) its System Settings.
//   Home      one column: date and weather, what's playing, the quick toggles, the calendar and the selected
//             day's events, then the tools and the way to the settings
//   a tool    a picker that isn't a setting (the apps, the clipboard, a screenshot), as in its own panel
//   settings  a sidebar and its pages (SettingsPages)
// Panels.hubTab says what shows: "home", a tool's name or a page's. Only Home stays while something else shows, so
// the rest reads nothing otherwise. It opens on Home unless a page is asked for (Panels.showHub); the card grows
// and shrinks from one to the other, and is the same size for every page.
DropdownPanel {
    id: panel
    name: "hub"
    edge: "center"
    ipc: false
    cardWidth: tool ? tool.size[0] : Panels.hubTab === "home" ? 420 : 940

    readonly property var tool: Panels.tools.includes(Panels.hubTab) ? Pickers.all.find(p => p.id === Panels.hubTab) : null

    readonly property var pages: SettingsPages.all
    onPagesChanged: Panels.pages = pages
    Component.onCompleted: Panels.pages = pages

    // `qs ipc call hub page displays`: that page, "" for the last one
    // (a property: a child would be the panel's content)
    readonly property IpcHandler handler: IpcHandler {
        target: "hub"

        function toggle(): void {
            panel.toggle();
        }
        function close(): void {
            panel.close();
        }
        function page(id: string): void {
            const wanted = id || Panels.lastPage;
            if (Panels.isShown("hub") && Panels.hubTab === wanted)
                panel.close();
            else if (SettingsPages.find(wanted))
                Panels.showHub(wanted);
        }
    }

    ColumnLayout {
        id: hub
        spacing: 12

        readonly property bool onHome: Panels.hubTab === "home"
        readonly property bool onSettings: !onHome && !panel.tool

        // a closed hub is back on Home
        Component.onDestruction: Panels.hubTab = "home"

        // back on Home: the hub takes the keys again
        onOnHomeChanged: if (onHome)
            Qt.callLater(() => {
                if (hub)               // gone already when the change came from closing
                    hub.forceActiveFocus();
            })

        function show(id) {
            Panels.hubTab = id;
        }

        Shortcut {
            enabled: !hub.onHome
            sequence: "Alt+Left"
            onActivated: hub.show("home")
        }

        Keys.onPressed: event => {
            if (!hub.onHome)
                return;
            const letter = event.text.toLowerCase();
            const picker = Pickers.all.find(p => p.key === letter);
            if (event.key === Qt.Key_Tab || letter === ",")
                hub.show(Panels.lastPage);
            else if (picker)
                hub.show(picker.id);
            else if (!home.handleKey(event.key))
                return;
            event.accepted = true;
        }

        // ---------- Home ----------
        HubHome {
            id: home
            // hidden, not removed, while something else shows: the calendar keeps its month and day
            visible: hub.onHome
            Layout.fillWidth: true
            onPicked: id => hub.show(id)
        }

        // ---------- a tool ----------
        RowLayout {
            visible: panel.tool !== null
            Layout.fillWidth: true
            spacing: 4

            IconButton {
                icon: Icons.chevronLeft
                color: Theme.dim
                hoverColor: Theme.accent
                onClicked: hub.show("home")
            }
            Txt {
                variant: "dim"
                text: "Home"
            }
        }

        Loader {
            readonly property var size: panel.tool?.size ?? [0, 0]

            active: panel.tool !== null
            visible: active
            Layout.fillWidth: true
            Layout.preferredHeight: size[1] > 0 ? size[1] - 2 * panel.padding : (item?.implicitHeight ?? 0)
            sourceComponent: panel.tool?.view ?? null
            onLoaded: if (panel.tool.takesKeys)
                item.forceActiveFocus()
        }

        // ---------- the settings ----------
        Loader {
            active: hub.onSettings
            visible: active
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.preferredHeight: 620
            Layout.minimumHeight: 0
            sourceComponent: SettingsView {}
        }
    }
}
