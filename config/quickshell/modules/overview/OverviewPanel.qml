import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import qs.config
import qs.services
import qs.components.ui

// The overview on screen (services/Overview.qml: what it lists and does): a layer over each monitor, with its
// workspaces as rows and a last one for a new workspace. It exists only while it shows.
Variants {
    model: Screens.real

    LazyLoader {
        id: loader
        required property var modelData

        // stays for the way out
        property bool alive: false
        active: alive
        readonly property bool wanted: Overview.open
        onWantedChanged: {
            if (wanted) {
                gone.stop();
                alive = true;
            } else {
                gone.restart();
            }
        }
        property Timer gone: Timer {
            interval: Motion.out + 30
            onTriggered: loader.alive = false
        }

        PanelWindow {
            id: win

            readonly property string name: loader.modelData?.name ?? ""
            readonly property var monitor: Screens.monitorOf(loader.modelData)
            readonly property var viewport: Strip.viewport(monitor)
            readonly property bool keyed: Overview.open && Overview.screenName === name && Overview.placing === ""

            screen: loader.modelData
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "qs-overview"
            WlrLayershell.keyboardFocus: keyed ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            mask: Overview.open ? null : nothing

            Region {
                id: nothing
            }

            // 0 as on screen, 1 laid out
            property real progress: Overview.open && ready ? 1 : 0
            // once the windows' pictures are there
            property bool ready: false
            Timer {
                running: true
                interval: 60
                onTriggered: win.ready = true
            }
            Component.onCompleted: keys.forceActiveFocus()
            Behavior on progress {
                Anim {
                    duration: Overview.open ? Motion.normal + 60 : Motion.out
                    curve: Overview.open ? Motion.enter : Motion.exit
                }
            }

            // ---------- the keyboard ----------
            Item {
                id: keys
                focus: true
                Keys.onPressed: event => {
                    switch (event.key) {
                    case Qt.Key_Escape:
                        if (Overview.filter !== "")
                            Overview.filter = "";
                        else
                            Overview.close();
                        break;
                    case Qt.Key_Return:
                    case Qt.Key_Enter:
                        Overview.goToSelected();
                        break;
                    case Qt.Key_Left:
                        Overview.step(-1, 0);
                        break;
                    case Qt.Key_Right:
                        Overview.step(1, 0);
                        break;
                    case Qt.Key_Up:
                        Overview.step(0, -1);
                        break;
                    case Qt.Key_Down:
                        Overview.step(0, 1);
                        break;
                    case Qt.Key_Backspace:
                        Overview.filter = Overview.filter.slice(0, -1);
                        break;
                    default:
                        if (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier) || event.text === "" || event.text < " ")
                            return;
                        Overview.filter += event.text;
                    }
                    event.accepted = true;
                }
            }

            Rectangle {
                anchors.fill: parent
                color: Theme.withAlpha(Theme.base, 0.82)
                opacity: win.progress
            }

            MouseArea {
                anchors.fill: parent
                onClicked: Overview.close()
            }

            // ---------- what's typed ----------
            Rectangle {
                anchors {
                    horizontalCenter: parent.horizontalCenter
                    top: parent.top
                    topMargin: 20
                }
                visible: win.keyed
                opacity: win.progress
                width: 320
                height: 34
                radius: height / 2
                color: Theme.surface
                border.width: 1
                border.color: Overview.filter !== "" ? Theme.accent : Theme.withAlpha(Theme.fg, 0.12)

                Txt {
                    anchors.centerIn: parent
                    width: Math.min(implicitWidth, parent.width - 28)
                    elide: Text.ElideLeft
                    variant: Overview.filter !== "" ? "body" : "dim"
                    text: Overview.filter !== "" ? Overview.filter : "Type to find a window"
                }
            }

            // ---------- the rows ----------
            Column {
                id: rows

                readonly property var list: Overview.workspaces(win.name)
                readonly property int gap: 30
                readonly property int newHeight: 44
                readonly property real room: win.height - 2 * 76 - newHeight - gap * list.length
                readonly property real rowHeight: Math.max(60, Math.min(win.viewport.h * 0.42, room / Math.max(1, list.length)))

                anchors {
                    left: parent.left
                    right: parent.right
                    leftMargin: 48
                    rightMargin: 48
                    verticalCenter: parent.verticalCenter
                    verticalCenterOffset: 14
                }
                spacing: gap

                // what's under (x, y): { id (the row's workspace), on, where }, or null
                function dropAt(x, y) {
                    // a workspace: this monitor takes it, wherever
                    if (Overview.dragWs >= 0)
                        return {
                            id: Overview.dragWs
                        };
                    for (let i = 0; i < repeater.count; i++) {
                        const row = repeater.itemAt(i);
                        const p = row.mapFromItem(null, x, y);
                        if (p.y >= -gap / 2 && p.y < row.height + gap / 2) {
                            const place = row.placeAt(p.x, p.y);
                            return Object.assign({
                                id: row.workspace.id
                            }, place && place.on !== Overview.drag ? place : {});
                        }
                    }
                    const p = add.mapFromItem(null, x, y);
                    return p.y >= -gap / 2 && p.y < add.height + gap ? {
                        id: Overview.newId
                    } : null;
                }

                Repeater {
                    id: repeater
                    model: ScriptModel {
                        values: rows.list
                    }

                    delegate: OverviewRow {
                        required property var modelData

                        workspace: modelData
                        panel: win
                        viewport: win.viewport
                        width: rows.width
                        height: rows.rowHeight
                        progress: win.progress
                        shown: win.monitor?.activeWorkspace?.id === modelData.id
                        at: Qt.point(rows.x + x, rows.y + y)
                        // the chosen window's title hangs over the next row
                        z: windows.some(t => Windows.address(t) === Overview.selected) || windows.includes(Overview.dropOn) ? 2 : shown ? 1 : 0
                        opacity: shown ? 1 : win.progress
                    }
                }

                // a new workspace
                Rectangle {
                    id: add

                    readonly property bool target: Overview.drag !== null && Overview.dropScreen === win.name && Overview.dropWs === Overview.newId

                    width: parent.width
                    height: rows.newHeight
                    radius: Theme.radiusLarge
                    opacity: win.progress
                    color: target ? Theme.withAlpha(Theme.accent, 0.18) : addMouse.containsMouse ? Theme.withAlpha(Theme.overlay, 0.35) : "transparent"
                    border.width: 1
                    border.color: target ? Theme.accent : Theme.withAlpha(Theme.fg, 0.15)

                    Txt {
                        anchors.centerIn: parent
                        variant: "dim"
                        text: "+  New workspace"
                    }

                    MouseArea {
                        id: addMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Overview.goTo(() => {
                            Hyprland.dispatch(`hl.dsp.focus({ monitor = "${win.name}" })`);
                            Hyprland.dispatch(`hl.dsp.focus({ workspace = ${Overview.newId} })`);
                        })
                    }
                }
            }

            // ---------- a window or a workspace dragged ----------

            readonly property bool dragHere: Overview.dragging && Overview.dragX >= screen.x && Overview.dragX < screen.x + width && Overview.dragY >= screen.y && Overview.dragY < screen.y + height
            readonly property real dragAtX: Overview.dragX - (screen?.x ?? 0)
            readonly property real dragAtY: Overview.dragY - (screen?.y ?? 0)

            function follow() {
                Overview.setDrop(name, dragHere ? rows.dropAt(dragAtX, dragAtY) : null);
            }
            onDragHereChanged: if (Overview.dragging)
                follow()
            onDragAtXChanged: if (dragHere)
                follow()
            onDragAtYChanged: if (dragHere)
                follow()

            // this monitor would take the workspace
            Rectangle {
                anchors {
                    fill: parent
                    margins: 8
                }
                visible: Overview.dragWs >= 0 && win.dragHere && !rows.list.some(w => w.id === Overview.dragWs)
                radius: Theme.radiusLarge + 8
                color: Theme.withAlpha(Theme.accent, 0.1)
                border.width: 2
                border.color: Theme.accent
            }

            // its icon and title ride with the cursor
            Rectangle {
                visible: win.dragHere
                x: win.dragAtX + 12
                y: win.dragAtY + 14
                width: chip.implicitWidth + 20
                height: 34
                radius: height / 2
                color: Theme.bgSolid
                border.width: 1
                border.color: Overview.dropWs > 0 ? Theme.accent : Theme.line

                Row {
                    id: chip
                    anchors.centerIn: parent
                    spacing: 8

                    AppIcon {
                        visible: Overview.drag !== null
                        anchors.verticalCenter: parent.verticalCenter
                        implicitSize: 20
                        source: Overview.drag ? Icons.source(Apps.entryForWindow(Overview.drag)?.icon ?? Windows.appClass(Overview.drag).toLowerCase(), "application-x-executable") : ""
                    }

                    Txt {
                        anchors.verticalCenter: parent.verticalCenter
                        variant: "row"
                        text: {
                            if (Overview.dragWs >= 0)
                                return "Workspace " + Overview.dragWs;
                            const title = Overview.drag?.title ?? "";
                            return title.length > 40 ? title.slice(0, 39) + "…" : title;
                        }
                    }
                }
            }
        }
    }
}
