import Quickshell
import Quickshell.Hyprland
import QtQuick
import qs.config
import qs.services.shell
import qs.services.util
import qs.components.ui

// Workspace dots. Idle workspaces are small dots; the one this monitor shows stretches into a
// wide pill. Each cell animates its own width, so switching squashes the pill across: the old one
// shrinks while the new one grows and the dots in between slide over.
// Same color rule as the other bar items: urgent > card open > shown > idle.
// A window dragged near the bar turns them into numbered pills to drop it on, the plus included.
Item {
    id: root
    required property ShellScreen screen

    readonly property HyprlandMonitor monitor: Screens.monitorOf(screen)

    // distance from the screen edge: the first cell reaches out to it
    property real edgeGap: 0

    readonly property var mine: Hyprland.workspaces.values.filter(w => w.id > 0 && w.monitor?.name === screen?.name).sort((a, b) => a.id - b.id)

    // a dot dragged from another bar is over this one: a stand-in shows where it would land,
    // drawn as a pill since the drop focuses it there
    readonly property bool dropHere: Ws.dragging && Ws.dragTo === screen.name
    readonly property var cells: dropHere ? mine.concat([
            {
                id: Ws.dragId,
                ghost: true
            }
        ]).sort((a, b) => a.id - b.id) : mine

    // a window is dragged near this bar: the dots are targets for it
    readonly property bool taking: screen !== null && Ws.winNear === screen.name

    // the workspace whose target the dragged window is over, -1 when none. The first target reaches the
    // screen's corner, the plus a little past its end.
    readonly property int target: {
        if (screen === null || Ws.winOver !== screen.name)
            return -1;
        const x = Ws.winAt.x - screen.x - root.x;
        for (let i = 0; i < repeater.count; i++) {
            const cell = repeater.itemAt(i);
            if (cell && x < cell.x + cell.width)
                return cell.modelData.id;
        }
        return x < add.x + add.width + 12 ? Ws.newId : -1;
    }
    onTargetChanged: if (screen !== null)
        Ws.setWinTarget(screen.name, target)

    // the workspace shown on this monitor (focused or not)
    readonly property int activeId: monitor?.activeWorkspace?.id ?? -1
    readonly property bool monitorFocused: (Hyprland.focusedMonitor?.name ?? "") === screen?.name

    readonly property int dotSize: 6
    readonly property int pillWidth: 22
    readonly property int cellPadding: 5     // each side of a dot; also the gap between cells
    readonly property int targetWidth: 40    // the pills a dragged window is dropped on
    readonly property int targetHeight: 22

    implicitWidth: row.implicitWidth
    implicitHeight: Theme.barHeight

    // cells touch, so the whole strip is clickable; the gap between dots is inside each cell.
    // A Row, not a RowLayout: the layout rounds each cell's width on its own, so while the pill
    // squashes across, the shrinking and growing cells stop adding up and everything after them
    // twitches a pixel.
    Row {
        id: row
        anchors.verticalCenter: parent.verticalCenter
        spacing: 0

        Repeater {
            id: repeater
            model: ScriptModel {
                values: root.cells
            }

            delegate: Item {
                id: workspace

                required property var modelData
                required property int index

                readonly property bool ghost: modelData.ghost === true
                // this dot is being dragged away from this bar
                readonly property bool lifted: Ws.dragId === modelData.id && Ws.dragFrom === root.screen.name

                // the stand-in grows in from nothing
                property bool born: !ghost
                Component.onCompleted: born = true

                readonly property bool shown: ghost || modelData.id === root.activeId
                // a dragged window would land here
                readonly property bool aimed: root.target === modelData.id
                readonly property bool cardOpen: Ws.open && Ws.screenName === root.screen.name && Ws.wsId === modelData.id

                // the first cell extends to the screen edge (click area)
                readonly property real reach: index === 0 ? root.edgeGap : 0

                implicitWidth: dot.width + root.cellPadding * 2
                implicitHeight: Theme.barHeight

                Rectangle {
                    id: dot

                    anchors.centerIn: parent
                    anchors.alignWhenCentered: false   // rounding would make the pill's edges jitter as it resizes
                    width: root.taking ? root.targetWidth : workspace.born ? (workspace.shown ? root.pillWidth : root.dotSize) : 0
                    height: root.taking ? root.targetHeight : root.dotSize
                    radius: height / 2
                    // a hovered dot grows by scaling, so its cell keeps its width and the others stay put
                    scale: mouse.containsMouse && !workspace.shown && !root.taking ? (root.dotSize + 2) / root.dotSize : 1

                    color: root.taking ? (workspace.aimed ? Theme.accent : Theme.withAlpha(workspace.shown ? Theme.accent : Theme.fg, workspace.shown ? 0.28 : 0.12)) : workspace.modelData.urgent ? Theme.urgent : workspace.cardOpen || workspace.shown || workspace.ghost ? Theme.accent : Theme.dim
                    // the shown pill dims when another monitor has focus; a dragged dot fades while
                    // it is over another bar, and the stand-in stays half see-through
                    opacity: root.taking ? 1 : workspace.lifted ? (Ws.dragTo !== "" ? 0.25 : 0.6) : workspace.ghost ? 0.5 : workspace.shown && !root.monitorFocused ? 0.5 : 1

                    Behavior on width {
                        Anim {}
                    }
                    Behavior on height {
                        Anim {
                            duration: Motion.fast
                        }
                    }
                    Behavior on scale {
                        Anim {
                            duration: Motion.fast
                        }
                    }
                    Behavior on color {
                        CAnim {}
                    }
                    Behavior on opacity {
                        Anim {
                            duration: Motion.fast
                        }
                    }
                }

                // a named workspace by its name
                Txt {
                    anchors.centerIn: parent
                    width: Math.min(implicitWidth, root.targetWidth - 10)
                    variant: "row"
                    text: workspace.modelData.name ?? workspace.modelData.id
                    elide: Text.ElideRight
                    font.bold: true
                    color: workspace.aimed ? Theme.bgSolid : Theme.fg
                    opacity: root.taking ? 1 : 0
                    visible: opacity > 0

                    Behavior on opacity {
                        Anim {
                            duration: Motion.fast
                        }
                    }
                }

                MouseArea {
                    id: mouse
                    x: -workspace.reach
                    width: parent.width + workspace.reach
                    height: parent.height
                    enabled: !workspace.ghost
                    hoverEnabled: true
                    preventStealing: true
                    cursorShape: dragged ? Qt.ClosedHandCursor : Qt.PointingHandCursor

                    // press and move a few px to drag the workspace to another monitor's bar.
                    // The pointer stays with this bar until release, even over the other screen,
                    // so this area tracks the whole drag and reports it to Ws.
                    property point pressAt
                    property bool dragged: false

                    onPressed: m => {
                        pressAt = Qt.point(m.x, m.y);
                        dragged = false;
                    }
                    onPositionChanged: m => {
                        if (!pressed)
                            return;
                        if (!dragged) {
                            if (Math.hypot(m.x - pressAt.x, m.y - pressAt.y) < 6)
                                return;
                            dragged = true;
                            Ws.startDrag(root.screen.name, workspace.modelData.id);
                        }
                        // the bar spans its screen from the top-left corner: window = screen coordinates
                        const p = mapToItem(null, m.x, m.y);
                        Ws.moveDrag(root.screen.x + p.x, root.screen.y + p.y);
                    }
                    onReleased: if (dragged)
                        Ws.endDrag()
                    onCanceled: {
                        if (dragged) {
                            Ws.dragTo = "";
                            Ws.endDrag();
                        }
                        dragged = false;
                    }

                    onClicked: if (!dragged)
                        workspace.modelData.activate()
                    onEntered: Ws.enterBar(root.screen.name, workspace.modelData.id)
                    onExited: Ws.leaveBar(root.screen.name, workspace.modelData.id)
                }
            }
        }

        // after the dots: a small plus that opens the first empty workspace, same as SUPER + SHIFT + N.
        // Drawn like the dots (dim, grows a little on hover) so it reads as part of the strip.
        Item {
            id: add

            readonly property int arm: root.dotSize + 2 + (addMouse.containsMouse ? 2 : 0)
            readonly property int thickness: 2

            // a dragged window would land on a new workspace
            readonly property bool aimed: root.target === Ws.newId

            implicitWidth: (root.taking ? root.targetWidth : root.dotSize + 2) + root.cellPadding * 2
            implicitHeight: Theme.barHeight

            Behavior on implicitWidth {
                Anim {}
            }

            // as a target, it gets the dots' pill
            Rectangle {
                anchors.centerIn: parent
                width: parent.implicitWidth - root.cellPadding * 2
                height: root.targetHeight
                radius: height / 2
                color: add.aimed ? Theme.accent : Theme.withAlpha(Theme.fg, 0.12)
                opacity: root.taking ? 1 : 0

                Behavior on color {
                    CAnim {}
                }
                Behavior on opacity {
                    Anim {
                        duration: Motion.fast
                    }
                }
            }

            Repeater {
                model: 2     // one horizontal bar, one vertical

                delegate: Rectangle {
                    required property int index

                    anchors.centerIn: parent
                    width: index === 0 ? add.arm : add.thickness
                    height: index === 0 ? add.thickness : add.arm
                    radius: add.thickness / 2
                    color: root.taking ? (add.aimed ? Theme.bgSolid : Theme.fg) : addMouse.containsMouse ? Theme.accent : Theme.dim

                    Behavior on width {
                        Anim {
                            duration: Motion.fast
                        }
                    }
                    Behavior on height {
                        Anim {
                            duration: Motion.fast
                        }
                    }
                    Behavior on color {
                        CAnim {}
                    }
                }
            }

            MouseArea {
                id: addMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor

                onClicked: Hypr.focusEmptyWorkspace()
            }
        }
    }
}
