import Quickshell
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services.software
import qs.services.system
import qs.components.ui

// The pending updates, around yay: what each one changes (an AUR package's build files as a diff), which ones to
// hold back, and the update itself. Three views share the card: the list, one package's details, and the update as
// it runs (UpdatesRun). Above them, Hyprland's plugins when they need rebuilding after a Hyprland upgrade (Plugins).
// Shown in its own panel and as a page of the hub's settings.
ColumnLayout {
    id: menu
    spacing: Theme.sectionGap

    Selection {
        id: nav
        count: Updates.count
        view: list
    }
    readonly property int count: Updates.count
    readonly property var selPkg: Updates.packages[nav.index] ?? null
    // a check makes the packages again: what's shown is only loaded again for another one, or another version
    readonly property string selKey: selPkg ? selPkg.name + " " + selPkg.from + " " + selPkg.to : ""

    property bool detailsOpen: false

    Component.onCompleted: Plugins.check()
    readonly property bool runOpen: Updates.run.state !== null
    onRunOpenChanged: {
        if (runOpen)
            closeDetails();
        menu.forceActiveFocus();
    }

    onSelKeyChanged: if (detailsOpen)
        Updates.loadDetails(selPkg)
    onCountChanged: if (count === 0 && detailsOpen)
        closeDetails()

    function openDetails() {
        if (!selPkg)
            return;
        detailsOpen = true;
        Updates.loadDetails(selPkg);
    }

    function closeDetails() {
        detailsOpen = false;
        Updates.loadDetails(null);
    }

    Keys.onPressed: event => {
        const shift = event.modifiers & Qt.ShiftModifier;
        const ctrl = event.modifiers & Qt.ControlModifier;

        if (runOpen) {
            if (!runView.key(event))
                return;
        } else if (detailsOpen) {
            switch (event.key) {
            case Qt.Key_J:
            case Qt.Key_Down:
                if (shift)
                    nav.move(1);
                else
                    details.scrollBy(40);
                break;
            case Qt.Key_K:
            case Qt.Key_Up:
                if (shift)
                    nav.move(-1);
                else
                    details.scrollBy(-40);
                break;
            case Qt.Key_D:
            case Qt.Key_PageDown:
                if (event.key === Qt.Key_D && !ctrl)
                    return;
                details.scrollPage(1);
                break;
            case Qt.Key_U:
            case Qt.Key_PageUp:
                if (event.key === Qt.Key_U && !ctrl)
                    return;
                details.scrollPage(-1);
                break;
            case Qt.Key_G:
                if (shift)
                    details.toEnd();
                else
                    details.toStart();
                break;
            case Qt.Key_Space:
            case Qt.Key_S:
                Updates.toggleHeld(selPkg);
                break;
            case Qt.Key_R:
                Updates.loadDetails(selPkg);
                break;
            case Qt.Key_H:
            case Qt.Key_Left:
            case Qt.Key_Backspace:
            case Qt.Key_Escape:
                closeDetails();
                break;
            default:
                return;
            }
        } else {
            if (nav.navigate(event))
                return;
            switch (event.key) {
            case Qt.Key_G:
                nav.select(shift ? count - 1 : 0);
                break;
            case Qt.Key_Space:
            case Qt.Key_S:
                Updates.toggleHeld(selPkg);
                break;
            case Qt.Key_A:
                Updates.toggleHeldAll();
                break;
            case Qt.Key_Return:
            case Qt.Key_Enter:
            case Qt.Key_L:
            case Qt.Key_Right:
                openDetails();
                break;
            case Qt.Key_U:
                Updates.runUpdate();
                break;
            case Qt.Key_P:
                if (!Plugins.stale || Plugins.rebuilding)
                    return;
                Plugins.rebuild();
                break;
            case Qt.Key_R:
                Updates.refresh();
                break;
            default:
                return;
            }
        }
        event.accepted = true;
    }

    // ---------- header ----------
    PanelHeader {
        visible: !menu.runOpen
        icon: Icons.update
        iconColor: Updates.failed ? Theme.urgent : Updates.count > 0 ? Theme.accent : Theme.dim
        title: "Updates"
        subtitleColor: Updates.failed ? Theme.urgent : Theme.dim
        subtitle: {
            if (Updates.failed)
                return "Could not check for updates";
            if (Updates.count === 0)
                return Updates.checking ? "Checking…" : "System is up to date";
            return [(Updates.heldCount > 0 ? Updates.picked.length + " of " : "") + Fmt.plural(Updates.count, "update"), Updates.aurCount > 0 ? Updates.aurCount + " AUR" : "", Updates.downloadSize > 0 ? SysMon.bytes(Updates.downloadSize) : ""].filter(s => s !== "").join(" · ");
        }

        Pill {
            text: Updates.checking ? "Checking…" : "Refresh"
            active: Updates.checking
            minWidth: 64
            onClicked: Updates.refresh()
        }

        Pill {
            visible: Updates.picked.length > 0
            text: Updates.heldCount > 0 ? "Update " + Updates.picked.length : "Update"
            primary: true
            minWidth: 64
            onClicked: Updates.runUpdate()
        }
    }

    // ---------- Hyprland's plugins, after a Hyprland upgrade ----------
    Rectangle {
        Layout.fillWidth: true
        visible: !menu.runOpen && !menu.detailsOpen && Plugins.stale
        implicitHeight: pluginRow.implicitHeight + 16
        radius: Theme.radius
        color: Theme.surface

        RowLayout {
            id: pluginRow
            anchors {
                fill: parent
                leftMargin: 12
                rightMargin: 10
            }
            spacing: 10

            Txt {
                text: Icons.plugin
                color: Theme.gold
                font.pixelSize: Theme.fontSize + 4
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0

                Txt {
                    Layout.fillWidth: true
                    variant: "row"
                    font.bold: true
                    text: "Hyprland's plugins need rebuilding"
                    elide: Text.ElideRight
                }

                Txt {
                    Layout.fillWidth: true
                    variant: "small"
                    text: Plugins.rebuilding ? "In the terminal: it asks for your password" : "The title bars and the CS2 fix  ·  " + Plugins.reason
                    elide: Text.ElideRight
                }
            }

            Pill {
                text: Plugins.rebuilding ? "Rebuilding…" : "Rebuild"
                primary: !Plugins.rebuilding
                active: Plugins.rebuilding
                minWidth: 64
                onClicked: if (!Plugins.rebuilding)
                    Plugins.rebuild()
            }
        }
    }

    // ---------- the list ----------
    ScrollList {
        id: list
        fill: true
        visible: !menu.runOpen && !menu.detailsOpen && Updates.count > 0
        // keyed by name, so a check only touches the rows that changed
        model: ScriptModel {
            values: Updates.packages.map(p => p.name)
        }

        delegate: UpdatesRow {
            selected: index === nav.index
            onHoldClicked: {
                nav.select(index);
                Updates.toggleHeld(pkg);
            }
            onNameClicked: {
                nav.select(index);
                menu.openDetails();
            }
        }
    }

    EmptyState {
        fill: true
        visible: !menu.runOpen && !menu.detailsOpen && Updates.count === 0
        text: Updates.failed ? "Check your network, then press r to retry" : Updates.checking ? "Checking for updates…" : "Nothing to update"
    }

    // ---------- one package ----------
    UpdatesDetails {
        id: details
        visible: !menu.runOpen && menu.detailsOpen
        Layout.fillWidth: true
        Layout.fillHeight: true
        pkg: menu.selPkg
        onBack: menu.closeDetails()
    }

    // ---------- the update ----------
    UpdatesRun {
        id: runView
        visible: menu.runOpen
        Layout.fillWidth: true
        Layout.fillHeight: true
        onAnswered: menu.forceActiveFocus()
    }

    // what holding back means
    Txt {
        Layout.fillWidth: true
        visible: !menu.runOpen && Updates.partial
        variant: "small"
        wrapMode: Text.Wrap
        text: "Some of the repositories' packages without the others is a partial upgrade: one may break until the rest follows"
        color: Theme.gold
    }

    Hint {
        keys: menu.runOpen ? runView.hint : menu.detailsOpen ? "j k scroll • J K next / prev package • Space hold back • h back • q close" : "j k select • Space hold back • a all • Enter details • u update" + (Plugins.stale ? " • p plugins" : "") + " • r refresh • Esc close"
    }
}
