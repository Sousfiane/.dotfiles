pragma Singleton
import Quickshell
import QtQuick

// What the hub shows: "home", one of its tools, or a page of its settings (SettingsPages). Most of these are also a
// panel of their own, by the same name.
Singleton {
    property string tab: "home"
    readonly property var tools: ["launcher", "clipboard", "screenshot"]

    // the settings' pages (SettingsPages, told by the hub), for the launcher
    property var pages: []

    // the settings' page shown last: what they open on
    property string lastPage: "theme"
    onTabChanged: if (tab !== "home" && !tools.includes(tab))
        lastPage = tab

    // opens the hub on that page
    function show(id) {
        tab = id;
        Panels.show("hub");
    }
}
