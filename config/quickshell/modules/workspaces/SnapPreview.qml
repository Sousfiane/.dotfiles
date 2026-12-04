import Quickshell
import Quickshell.Wayland
import QtQuick
import qs.config
import qs.services.shell
import qs.services.windows
import qs.components.ui

// While a window is dragged (services/windows/Snap.qml): faintly, the strips along the screens' edges that put it into
// the tiled layout, the one under the cursor brighter; and on one, the place the window would take there, a pane in
// the accent with the corners of a tiled window.
// One click-through overlay per screen, made the first time a drag comes and kept: each draws the strips and the
// place that are on its screen, and moves the place from one to the next as the cursor goes from strip to strip.
Variants {
    model: Screens.real

    Scope {
        id: slot
        required property var modelData

        property bool used: false       // set by the first drag, and kept: the next one needs no new window

        Connections {
            target: Snap
            function onZonesChanged() {
                if (Snap.zones.length > 0)
                    slot.used = true;
            }
            function onBoxChanged() {
                if (Snap.box !== null)
                    slot.used = true;
            }
        }

        LazyLoader {
            active: slot.used

            PanelWindow {
                id: win
                screen: slot.modelData

                readonly property var box: Snap.box
                readonly property var area: slot.modelData
                readonly property bool here: inside(box)
                property var last: ({ x: 0, y: 0, w: 0, h: 0 })   // kept while it fades out

                function inside(b) {
                    return b !== null && b.x >= area.x && b.x < area.x + area.width
                        && b.y >= area.y && b.y < area.y + area.height;
                }
                // from the box itself: `here` may not have caught up yet when it changes
                function keep() {
                    if (inside(Snap.box))
                        last = Snap.box;
                }
                onBoxChanged: keep()


                anchors {
                    top: true
                    bottom: true
                    left: true
                    right: true
                }
                color: "transparent"
                exclusionMode: ExclusionMode.Ignore
                WlrLayershell.layer: WlrLayer.Top
                WlrLayershell.namespace: "qs-snap"
                mask: Region {}   // click-through

                // the strips on this screen, kept while they fade out
                property var strips: []
                function keepStrips() {
                    const here = Snap.zones.filter(z => inside(z));
                    if (here.length > 0)
                        strips = here;
                }
                Connections {
                    target: Snap
                    function onZonesChanged() {
                        win.keepStrips();
                    }
                }
                Component.onCompleted: {   // made for the first drag: no change comes for what's already there
                    keep();
                    keepStrips();
                }

                Item {
                    anchors.fill: parent
                    opacity: Snap.zones.length > 0 ? 1 : 0

                    Behavior on opacity {
                        Anim {
                            duration: Motion.fast
                        }
                    }

                    Repeater {
                        model: win.strips

                        delegate: Rectangle {
                            required property var modelData
                            readonly property var at: Ws.winAt
                            readonly property bool hovered: at.x >= modelData.x && at.x < modelData.x + modelData.w
                                && at.y >= modelData.y && at.y < modelData.y + modelData.h

                            x: modelData.x - win.area.x
                            y: modelData.y - win.area.y
                            width: modelData.w
                            height: modelData.h
                            radius: Theme.radiusSmall
                            color: Theme.withAlpha(Theme.accent, hovered ? 0.35 : 0.1)
                            border.width: 1
                            border.color: Theme.withAlpha(Theme.accent, hovered ? 0.8 : 0.3)

                            Behavior on color {
                                CAnim {}
                            }
                        }
                    }
                }

                Rectangle {
                    x: win.last.x - win.area.x
                    y: win.last.y - win.area.y
                    width: win.last.w
                    height: win.last.h
                    radius: Theme.radiusLarge
                    color: Theme.withAlpha(Theme.accent, 0.18)
                    border.width: 2
                    border.color: Theme.withAlpha(Theme.accent, 0.7)
                    opacity: win.here ? 1 : 0

                    Behavior on x {
                        enabled: win.here
                        Anim {}
                    }
                    Behavior on y {
                        enabled: win.here
                        Anim {}
                    }
                    Behavior on width {
                        enabled: win.here
                        Anim {}
                    }
                    Behavior on height {
                        enabled: win.here
                        Anim {}
                    }
                    Behavior on opacity {
                        Anim {
                            duration: Motion.fast
                        }
                    }
                }
            }
        }
    }
}
