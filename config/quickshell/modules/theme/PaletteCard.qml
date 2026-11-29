import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services
import qs.components.ui

// One palette in the theme picker, as macOS's appearances: a small desktop in its colours (the bar, a window,
// its accents) over its name, ringed with the accent on the current one. A click applies it.
Item {
    id: root

    required property var modelData         // a Themes.palettes entry
    required property int index
    property bool selected: false           // by the keyboard or the pointer

    readonly property bool current: modelData.id === Themes.current
    readonly property var colors: modelData.colors

    signal pointed                          // the mouse is over it: the keyboard selection follows

    implicitHeight: preview.height + 10 + name.implicitHeight + 2

    // the ring, around the preview with a gap
    Rectangle {
        anchors {
            fill: preview
            margins: -4
        }
        radius: Theme.radiusLarge + 4
        color: "transparent"
        border.width: 2
        border.color: root.current ? Theme.accent : root.selected ? Theme.line : Theme.accentClear
        Behavior on border.color {
            CAnim {}
        }
    }

    Rectangle {
        id: preview
        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
            margins: 4
        }
        height: Math.round(width * 0.58)
        radius: Theme.radiusLarge
        color: root.colors.overlay

        // the bar
        Rectangle {
            anchors {
                top: parent.top
                left: parent.left
                right: parent.right
            }
            height: 10
            topLeftRadius: preview.radius
            topRightRadius: preview.radius
            color: root.colors.base

            Rectangle {
                anchors.centerIn: parent
                width: 24
                height: 3
                radius: 1.5
                color: root.colors.subtle
            }
        }

        // a window: its dots, some text, its accents
        Rectangle {
            anchors {
                fill: parent
                leftMargin: parent.width * 0.12
                rightMargin: parent.width * 0.12
                topMargin: 10 + parent.height * 0.12
                bottomMargin: parent.height * 0.12
            }
            radius: Theme.radius
            color: root.colors.base
            border.width: 1
            border.color: root.colors.muted
            clip: true

            Column {
                anchors {
                    fill: parent
                    margins: 8
                }
                spacing: 5

                Row {
                    spacing: 3

                    Repeater {
                        model: ["love", "gold", "pine"]

                        delegate: Rectangle {
                            required property string modelData
                            width: 5
                            height: 5
                            radius: 2.5
                            color: root.colors[modelData]
                        }
                    }
                }

                Rectangle {
                    width: parent.width * 0.7
                    height: 3
                    radius: 1.5
                    color: root.colors.text
                }

                Rectangle {
                    width: parent.width * 0.45
                    height: 3
                    radius: 1.5
                    color: root.colors.subtle
                }

                Row {
                    spacing: 4

                    Repeater {
                        model: ["rose", "foam", "iris"]

                        delegate: Rectangle {
                            required property string modelData
                            width: 16
                            height: 5
                            radius: 2.5
                            color: root.colors[modelData]
                        }
                    }
                }
            }
        }
    }

    Txt {
        id: name
        anchors {
            top: preview.bottom
            topMargin: 8
            left: parent.left
            right: parent.right
        }
        horizontalAlignment: Text.AlignHCenter
        variant: "dim"
        color: root.current ? Theme.fg : Theme.dim
        font.bold: root.current
        text: root.modelData.name
        elide: Text.ElideRight
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onEntered: root.pointed()
        onClicked: Themes.set(root.modelData.id)
    }
}
