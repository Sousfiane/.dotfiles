import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services.software
import qs.components.ui

// One package of a running update: how far it is (a dot waiting, a mark once done), its name, what's happening to it
// and, while it's downloaded or installed, a bar under it.
// The list makes one per name (modelData), at the package's index in the update's.
Item {
    id: row

    required property string modelData
    required property int index

    readonly property var pkg: Updates.run.state?.pkgs[index] ?? null
    readonly property string at: pkg?.state ?? "queued"
    readonly property bool active: at === "downloading" || at === "building" || at === "installing"
    readonly property bool over: at === "done" || at === "failed"
    readonly property color tint: at === "done" ? Theme.foam : at === "failed" ? Theme.urgent : active ? Theme.accent : Theme.dim
    readonly property var words: ({
            queued: "",
            downloading: "downloading",
            downloaded: "ready",
            building: "building",
            built: "built",
            installing: "installing",
            done: "",
            failed: "not updated"
        })

    width: ListView.view.rowWidth
    implicitHeight: 34

    Rectangle {
        anchors.fill: parent
        radius: Theme.radius
        color: row.active ? Theme.surface : Theme.surfaceClear
        Behavior on color {
            CAnim {}
        }
    }

    RowLayout {
        anchors {
            fill: parent
            leftMargin: 10
            rightMargin: 10
        }
        spacing: 12

        Item {
            Layout.preferredWidth: 14
            Layout.preferredHeight: 14

            Rectangle {
                anchors.centerIn: parent
                visible: !row.over
                width: row.active ? 8 : 6
                height: width
                radius: width / 2
                color: row.active || row.at === "queued" ? row.tint : Theme.subtle
                opacity: row.at === "queued" ? 0.5 : 1

                SequentialAnimation on opacity {
                    running: row.active && row.visible
                    loops: Animation.Infinite
                    alwaysRunToEnd: true
                    NumberAnimation {
                        to: 0.3
                        duration: 600
                    }
                    NumberAnimation {
                        to: 1
                        duration: 600
                    }
                }
            }

            Txt {
                anchors.centerIn: parent
                visible: row.over
                text: row.at === "failed" ? Icons.cross : Icons.check
                color: row.tint
            }
        }

        Txt {
            Layout.fillWidth: true
            variant: "row"
            color: row.at === "queued" ? Theme.dim : Theme.fg
            text: row.modelData
            font.bold: row.active
            elide: Text.ElideRight
        }

        Txt {
            visible: text !== ""
            variant: "small"
            color: row.active ? Theme.accent : row.at === "failed" ? Theme.urgent : Theme.dim
            text: (row.words[row.at] ?? "") + (row.active && row.pkg.pct > 0 ? ` ${row.pkg.pct}%` : "")
        }

        Txt {
            Layout.maximumWidth: 150
            variant: "small"
            color: row.at === "done" ? Theme.foam : Theme.dim
            text: row.pkg?.to ?? ""
            elide: Text.ElideRight
        }
    }

    Rectangle {
        anchors {
            left: parent.left
            bottom: parent.bottom
            leftMargin: Theme.radius
        }
        visible: row.active && (row.pkg?.pct ?? 0) > 0
        width: (parent.width - 2 * Theme.radius) * (row.pkg?.pct ?? 0) / 100
        height: 2
        radius: 1
        color: Theme.accent
        Behavior on width {
            Anim {
                duration: Motion.fast
            }
        }
    }
}
