import Quickshell
import Quickshell.Wayland
import QtQuick
import qs.config
import qs.services.desktop
import qs.services.shell
import qs.components.ui

// The app switcher on screen (services/desktop/Switcher.qml: what it lists and does): a card on the focused monitor,
// the apps' icons, the chosen one's name under them.
Scope {
    // ---------- drawing, on the focused monitor ----------

    Variants {
        model: Screens.real

        delegate: PanelWindow {
            id: win

            required property ShellScreen modelData
            readonly property bool here: Switcher.open && Switcher.screenName === (modelData?.name ?? "")

            screen: modelData
            visible: here
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "qs-switcher"
            WlrLayershell.keyboardFocus: here ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            // modelData goes null for a moment as a monitor goes away (the TV turned off), before the window does
            implicitWidth: modelData ? Math.min(modelData.width - 80, card.implicitWidth) : card.implicitWidth
            implicitHeight: card.implicitHeight

            onHereChanged: if (here)
                keys.forceActiveFocus()

            Item {
                id: keys
                focus: true
                Keys.onPressed: event => {
                    const k = event.key;
                    if (k === Qt.Key_Escape)
                        Switcher.close();
                    else if (k === Qt.Key_Return || k === Qt.Key_Enter)
                        Switcher.commit();
                    else if (k === Qt.Key_L || k === Qt.Key_Right)
                        Switcher.step(1);
                    else if (k === Qt.Key_H || k === Qt.Key_Left)
                        Switcher.step(-1);
                    else if (k === Qt.Key_Q)
                        Switcher.quitChosen();
                    else
                        return;
                    event.accepted = true;
                }
                // ALT let go while the keyboard is here (Hyprland's release bind does it too)
                Keys.onReleased: event => {
                    if (event.key === Qt.Key_Alt || event.key === Qt.Key_AltGr)
                        Switcher.commit();
                }
            }

            Rectangle {
                id: card

                readonly property int pad: 14

                anchors.centerIn: parent
                implicitWidth: appRow.implicitWidth + 2 * pad
                implicitHeight: appRow.implicitHeight + label.implicitHeight + 3 * pad
                radius: Theme.radiusLarge + 6
                color: Theme.bg
                border.width: 1
                border.color: Theme.border
                opacity: Switcher.uiShown ? 1 : 0
                scale: Switcher.uiShown ? 1 : 0.96

                Behavior on opacity {
                    Anim {
                        duration: Motion.fast
                    }
                }
                Behavior on scale {
                    Anim {
                        curve: Motion.enter
                        duration: Motion.fast
                    }
                }

                // the apps: their icons, the chosen one on a plate
                Row {
                    id: appRow

                    x: card.pad
                    y: card.pad
                    spacing: 6

                    Repeater {
                        model: Switcher.apps

                        delegate: Item {
                            id: app

                            required property var modelData
                            required property int index
                            readonly property bool chosen: index === Switcher.index

                            width: 92
                            height: 92

                            Rectangle {
                                anchors.fill: parent
                                radius: Theme.radiusLarge + 2
                                color: app.chosen ? Theme.surface : "transparent"
                                border.width: app.chosen ? 1 : 0
                                border.color: Theme.withAlpha(Theme.fg, 0.12)
                            }

                            AppIcon {
                                anchors.centerIn: parent
                                implicitSize: 64
                                source: app.modelData.icon
                            }

                            // how many windows it has, when more than one
                            Rectangle {
                                visible: app.modelData.windows.length > 1
                                anchors {
                                    right: parent.right
                                    top: parent.top
                                    margins: 6
                                }
                                width: Math.max(height, n.implicitWidth + 8)
                                height: 18
                                radius: height / 2
                                color: Theme.accent

                                Txt {
                                    id: n
                                    anchors.centerIn: parent
                                    variant: "small"
                                    font.bold: true
                                    color: Theme.bgSolid
                                    text: app.modelData.windows.length
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                onEntered: Switcher.index = app.index
                                onClicked: Switcher.commit()
                            }
                        }
                    }
                }

                // the chosen app's name
                Txt {
                    id: label
                    anchors {
                        horizontalCenter: parent.horizontalCenter
                        bottom: parent.bottom
                        bottomMargin: card.pad
                    }
                    width: card.width - 2 * card.pad
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    variant: "body"
                    text: Switcher.apps[Switcher.index]?.name ?? ""
                }
            }
        }
    }
}
