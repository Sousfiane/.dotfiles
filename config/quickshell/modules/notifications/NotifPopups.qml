import Quickshell
import Quickshell.Wayland
import QtQuick
import qs.config
import qs.services.notifications
import qs.components.ui

// The toasts: new notifications stacked in the top right corner, sliding out when they expire or are
// swiped away.
PanelWindow {
    anchors {
        top: true
        right: true
    }
    margins {
        top: 8
        right: 8
    }
    implicitWidth: 360
    // taller than the stack, so cards sliding around are never cut off by the window resizing;
    // only the cards themselves take clicks
    implicitHeight: Math.max(1, (screen?.height ?? 1080) - 16 - Theme.barHeight)
    mask: Region {
        item: list
    }
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "qs-toasts"

    // stays up a moment after the last toast goes, so it can slide out
    readonly property bool any: Notifs.popups.length > 0
    onAnyChanged: if (!any)
        linger.restart()
    visible: any || linger.running

    Timer {
        id: linger
        interval: Motion.out + 20
    }

    ListView {
        id: list
        width: parent.width
        height: contentHeight
        interactive: false
        spacing: 8

        model: ScriptModel {
            values: Notifs.popups
        }

        // new toasts slide in from the screen edge, gone ones slide back out to it,
        // and the rest move to their new place
        add: Transition {
            Anim {
                property: "x"
                from: list.width
                to: 0
                curve: Motion.enter
            }
            Anim {
                property: "opacity"
                from: 0
                to: 1
                curve: Motion.enter
            }
        }
        remove: Transition {
            Anim {
                property: "x"
                to: list.width
                duration: Motion.out
                curve: Motion.exit
            }
            Anim {
                property: "opacity"
                to: 0
                duration: Motion.out
                curve: Motion.exit
            }
        }
        displaced: Transition {
            Anim {
                property: "y"
            }
            // one moved while still coming in: this takes over from its add transition, so it finishes it
            Anim {
                property: "x"
                to: 0
            }
            Anim {
                property: "opacity"
                to: 1
            }
        }

        delegate: Rectangle {
            id: card
            required property Notif modelData
            readonly property Notif notif: modelData

            width: ListView.view.width
            implicitHeight: content.implicitHeight + 24
            radius: Theme.radiusLarge          // a surface, like the dropdowns and windows
            color: Theme.bg
            border.width: 2
            border.color: notif.critical ? Theme.urgent : Theme.border

            // click: go to the app that sent it. Its time is paused while the pointer is on it
            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onContainsMouseChanged: card.notif.hovered = containsMouse
                onClicked: Notifs.activate(card.notif)
            }

            NotifContent {
                id: content
                anchors {
                    left: parent.left
                    right: parent.right
                    top: parent.top
                    margins: 12
                }
                spacing: 12
                notif: card.notif
            }
        }
    }
}
