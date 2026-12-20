import Quickshell.Hyprland
import QtQuick
import qs.services.desktop
import qs.services.windows
import qs.services.shell
import qs.components.ui

// An icon's right-click menu: its windows (click one to go to it), its rules (always on a workspace, always floating,
// a game: AppRules), pin / unpin, a new window, close.
// Shown while dock.menuItem is set; AppDock places it above the icon.
DockPopup {
    id: menu

    required property var dock         // the AppDock window: which icon's menu is open
    readonly property var item: dock.menuItem
    readonly property var windows: item ? (Dock.windowsByApp[item.key] ?? []) : []

    // its rules go by its windows' class, as Hyprland's do: only with a window open
    readonly property string windowClass: windows.length > 0 ? Windows.windowClass(windows[0]) : ""
    readonly property var rule: AppRules.ruleFor(windowClass)
    // set for many apps at once (Steam's games): changed on the hub's Window Rules page, not for this one alone
    readonly property bool shared: rule.pattern != null
    // the rule's own key when it has one (its class as written there), else the window's class
    readonly property string ruleKey: rule.key ?? windowClass
    // the workspace it's on, which "always open here" takes (not a special one)
    readonly property int here: windows.length > 0 ? Math.max(0, windows[0].workspace?.id ?? 0) : 0

    shown: item !== null
    width: 220
    height: col.implicitHeight + 12

    function close() {
        dock.menuItem = null;
    }

    // changes its rule, or for one shared with other apps goes to the page where it's set
    function setRule(changes) {
        if (shared)
            Hub.show("rules");
        else
            AppRules.set(ruleKey, changes);
        close();
    }

    // keeps showing the last app while fading out
    property var shownItem: null
    onItemChanged: if (item)
        shownItem = item

    Column {
        id: col
        anchors {
            left: parent.left
            right: parent.right
            top: parent.top
            margins: 6
        }
        spacing: 2

        Txt {
            x: 8
            width: parent.width - 16
            height: 26
            verticalAlignment: Text.AlignVCenter
            variant: "dim"
            text: Dock.nameFor(menu.shownItem)
            elide: Text.ElideRight
        }

        // its windows: click one to go to it
        Repeater {
            model: menu.windows.slice(0, 8)

            delegate: DockMenuRow {
                required property var modelData
                width: col.width
                text: modelData.title || modelData.lastIpcObject?.title || "Window"
                active: modelData === Hyprland.activeToplevel
                onClicked: {
                    Windows.focusStill(modelData);
                    menu.close();
                }
            }
        }

        DockMenuLine {
            visible: menu.windows.length > 0
        }

        // ---------- its rules ----------
        DockMenuRow {
            width: col.width
            visible: menu.windowClass !== "" && (menu.rule.workspace > 0 || menu.here > 0)
            text: menu.rule.workspace > 0 ? "Always on workspace " + menu.rule.workspace + (menu.shared ? " (" + menu.rule.name + ")" : "") : "Always open on workspace " + menu.here
            checked: menu.rule.workspace > 0
            onClicked: menu.setRule({
                workspace: menu.rule.workspace > 0 ? 0 : menu.here
            })
        }

        DockMenuRow {
            width: col.width
            visible: menu.windowClass !== ""
            text: "Always float"
            checked: menu.rule.float
            onClicked: menu.setRule({
                float: !menu.rule.float
            })
        }

        DockMenuRow {
            width: col.width
            visible: menu.windowClass !== ""
            text: "Game: allow tearing"
            checked: menu.rule.game
            onClicked: menu.setRule({
                game: !menu.rule.game
            })
        }

        DockMenuLine {
            visible: menu.windowClass !== ""
        }

        DockMenuRow {
            width: col.width
            visible: menu.shownItem?.entry != null
            text: menu.shownItem && Dock.isPinned(menu.shownItem.key) ? "Unpin from dock" : "Pin to dock"
            onClicked: {
                Dock.togglePin(menu.shownItem.key);
                menu.close();
            }
        }

        DockMenuRow {
            width: col.width
            visible: menu.shownItem?.entry != null
            text: "New window"
            onClicked: {
                Dock.launch(menu.shownItem);
                menu.close();
            }
        }

        DockMenuRow {
            width: col.width
            visible: menu.windows.length > 0
            text: menu.windows.length > 1 ? "Close " + menu.windows.length + " windows" : "Close"
            danger: true
            onClicked: {
                Dock.closeAll(menu.shownItem);
                menu.close();
            }
        }
    }
}
