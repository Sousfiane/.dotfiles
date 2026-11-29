import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Widgets
import QtQuick
import qs.config
import qs.services
import qs.components.ui

// The live previews of an app's windows, over its dock icon: a click goes to one, × or a middle click closes it.
// Shown while dock.previewItem is set; AppDock places it.
Rectangle {
    id: root

    required property var dock              // the AppDock window
    readonly property var item: dock.previewItem
    readonly property var windows: item ? (Dock.windowsByApp[item.key] ?? []).slice(0, 6) : []
    readonly property int tileHeight: 112

    visible: opacity > 0
    opacity: windows.length > 0 ? 1 : 0
    width: row.implicitWidth + 20
    height: row.implicitHeight + 20
    radius: Theme.radiusLarge
    color: Theme.bg
    border.width: 1
    border.color: Theme.line

    Behavior on opacity {
        Anim {
            duration: Motion.fast
        }
    }

    // their sizes
    onItemChanged: if (item)
        Hyprland.refreshToplevels()

    // the last window but one closed
    onWindowsChanged: if (item && windows.length === 0)
        dock.previewItem = null

    Row {
        id: row
        x: 10
        y: 10
        spacing: 10

        Repeater {
            model: ScriptModel {
                values: root.windows
            }

            delegate: Column {
                id: tile

                required property var modelData
                readonly property var size: modelData.lastIpcObject?.size ?? [16, 9]

                width: Math.max(96, Math.min(220, root.tileHeight * size[0] / Math.max(1, size[1])))
                spacing: 6

                Item {
                    width: parent.width
                    height: root.tileHeight

                    ClippingRectangle {
                        anchors.fill: parent
                        radius: Theme.radius
                        color: Theme.surfaceSolid

                        ScreencopyView {
                            anchors.centerIn: parent
                            width: parent.width
                            height: Math.min(parent.height, parent.width * tile.size[1] / Math.max(1, tile.size[0]))
                            captureSource: tile.modelData.wayland ?? null
                            live: true
                        }
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: Theme.radius
                        color: "transparent"
                        border.width: mouse.containsMouse ? 2 : 1
                        border.color: mouse.containsMouse ? Theme.accent : Theme.withAlpha(Theme.fg, 0.15)
                    }

                    MouseArea {
                        id: mouse
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                        cursorShape: Qt.PointingHandCursor
                        onClicked: m => {
                            if (m.button === Qt.MiddleButton) {
                                Windows.close(tile.modelData);
                                return;
                            }
                            root.dock.previewItem = null;
                            Windows.focus(tile.modelData);
                        }
                    }

                    IconButton {
                        visible: mouse.containsMouse || hovered
                        anchors {
                            right: parent.right
                            top: parent.top
                            margins: 2
                        }
                        icon: "×"
                        hoverColor: Theme.urgent
                        onClicked: Windows.close(tile.modelData)
                    }
                }

                Txt {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    variant: "small"
                    color: Theme.fg
                    text: tile.modelData.title ?? ""
                    elide: Text.ElideRight
                }
            }
        }
    }
}
