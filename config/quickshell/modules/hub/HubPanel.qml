import QtQuick
import qs.services.shell
import qs.services.util
import qs.components.panel
import qs.modules.hub.settings

// The hub (SUPER + ALT + Space, or the clock), after macOS's System Settings: a sidebar and its pages (HubPages),
// Home first, then the tools (the apps, the clipboard, a screenshot) and the settings (SUPER + ,). It opens on Home
// unless a page is asked for (Hub.show), and is the same size for every page.
DropdownPanel {
    id: panel
    name: "hub"
    edge: "center"
    ipc: false
    cardWidth: 940
    cardHeight: 800          // the whole sidebar

    readonly property var pages: SettingsPages.all
    onPagesChanged: Hub.pages = pages
    Component.onCompleted: Hub.pages = pages

    // `qs ipc call hub page displays`: that page, "" for the settings' last one
    // (a property: a child would be the panel's content)
    readonly property BindTarget handler: BindTarget {
        target: "hub"

        function toggle(): void {
            panel.toggle();
        }
        function close(): void {
            panel.close();
        }
        function page(id: string): void {
            const wanted = id || Hub.lastPage;
            if (Panels.isShown("hub") && Hub.tab === wanted)
                panel.close();
            else if (HubPages.find(wanted))
                Hub.show(wanted);
        }
    }

    HubView {}
}
