import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services.software
import qs.components.ui

// One pending package in the updates panel's list: whether it's part of the next update, its name and what it is,
// its versions (what's new in the second one coloured, as yay does) and where it comes from.
// The panel's list makes one per name (modelData), at the package's index in Updates.packages.
ListRow {
    id: row

    required property string modelData
    required property int index

    readonly property var pkg: Updates.packages[index] ?? null
    readonly property bool held: !!Updates.held[modelData]
    readonly property string from: pkg?.from ?? ""
    readonly property string to: pkg?.to ?? ""
    // where the versions part, back to the number's start
    readonly property int same: {
        let start = 0;
        for (let i = 0; i < to.length && to[i] === from[i]; i++) {
            if (/[^a-zA-Z0-9]/.test(to[i]))
                start = i + 1;
        }
        return start;
    }

    signal holdClicked                      // the box
    signal nameClicked                      // the rest: its details

    implicitHeight: 44
    opacity: held ? 0.5 : 1

    Rectangle {
        Layout.preferredWidth: 14
        Layout.preferredHeight: 14
        radius: Theme.radiusSmall
        color: "transparent"
        border.width: 1
        border.color: holdMouse.containsMouse ? Theme.accent : row.held ? Theme.line : Theme.foam

        Rectangle {
            visible: !row.held
            anchors.centerIn: parent
            width: 8
            height: 8
            radius: 1
            color: Theme.foam
        }

        MouseArea {
            id: holdMouse
            anchors.fill: parent
            anchors.margins: -6
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: row.holdClicked()
        }
    }

    Item {
        Layout.fillWidth: true
        Layout.fillHeight: true

        ColumnLayout {
            anchors {
                left: parent.left
                right: parent.right
                verticalCenter: parent.verticalCenter
            }
            spacing: 1

            RowLayout {
                Layout.fillWidth: true
                spacing: 0

                Txt {
                    Layout.fillWidth: true
                    Layout.rightMargin: 12
                    variant: "row"
                    text: row.modelData
                    font.bold: row.selected
                    elide: Text.ElideRight
                }

                Txt {
                    Layout.maximumWidth: row.width * 0.25
                    variant: "small"
                    text: row.from
                    elide: Text.ElideRight
                }

                Txt {
                    variant: "small"
                    text: " → " + row.to.slice(0, row.same)
                }

                Txt {
                    Layout.maximumWidth: row.width * 0.25
                    variant: "small"
                    color: Theme.foam
                    text: row.to.slice(row.same)
                    elide: Text.ElideRight
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 12

                Txt {
                    Layout.fillWidth: true
                    variant: "small"
                    text: row.held ? "held back" : row.pkg?.description ?? ""
                    elide: Text.ElideRight
                }

                Txt {
                    variant: "small"
                    color: row.pkg?.aur ? Theme.gold : Theme.dim
                    text: row.pkg?.repo ?? ""
                }
            }
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: row.nameClicked()
        }
    }
}
