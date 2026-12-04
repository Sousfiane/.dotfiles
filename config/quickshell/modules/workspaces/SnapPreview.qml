import Quickshell
import Quickshell.Wayland
import QtQuick
import qs.config
import qs.services.shell
import qs.services.windows
import qs.components.ui

// While a floating window is dragged to an edge of the screen, the half or quarter of it the window would take if
// let go there (services/windows/Snap.qml): a pane in the accent, in the place and with the corners of a tiled window.
// One click-through overlay per screen, made the first time a box comes and kept: each draws the box when it's on
// its screen, and moves it from one to the next as the cursor goes along the edge.
Variants {
    model: Screens.real

    Scope {
        id: slot
        required property var modelData

        property bool used: false       // set by the first box, and kept: the next drag needs no new window

        Connections {
            target: Snap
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
                Component.onCompleted: keep()   // made for the first box: no change of it comes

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
