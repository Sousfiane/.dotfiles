import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.config
import qs.services.system
import qs.components.ui

// A process list of the hub's System tab (SystemOverview.qml, SystemGpu.qml): every process, or with `gpu` those
// using the GPU, busiest first unless a column header was clicked (services/system/Processes.qml), scrolling, each
// one can be ended. The rows hold still under the pointer.
//
// Keys (HubView passes them on through HubSystem and its tab): j k / arrows, PgUp PgDn, Home End select a process,
// x or Delete asks it to quit (TERM), Shift + X or Shift + Delete kills it (KILL), Esc unselects, s orders by the
// next column, Shift + S the other way round. A click on a column's name orders by it, again the other way round.
// The pointer on a row shows its ×, the same as x.
Rectangle {
    id: procBox

    property bool gpu: false
    readonly property var list: gpu ? Processes.gpuProcesses : Processes.processes

    // the columns it can be ordered by, in the header's order, and how it is
    readonly property var sortKeys: gpu ? ["name", "type", "pid", "gpu", "enc", "dec", "vram", "cpu", "rss"] : ["name", "user", "pid", "cpu", "rss"]
    readonly property var sort: gpu ? Processes.gpuSort : Processes.sort  // also read by each header cell (ProcessCell)

    // the selected process, by pid: it stays selected while the list reorders under it
    property int selectedPid: -1

    function selectedIndex() {
        for (let i = 0; i < list.count; i++)
            if (list.get(i).pid === selectedPid)
                return i;
        return -1;
    }

    function handleKey(event) {
        const n = list.count;
        if (n === 0)
            return false;
        const d = event.key === Qt.Key_J || event.key === Qt.Key_Down ? 1 : event.key === Qt.Key_K || event.key === Qt.Key_Up ? -1 : event.key === Qt.Key_PageDown ? procs.pageRows : event.key === Qt.Key_PageUp ? -procs.pageRows : 0;
        if (d !== 0) {
            const at = selectedIndex();
            const i = at < 0 ? (d > 0 ? 0 : n - 1) : Math.max(0, Math.min(n - 1, at + d));
            selectedPid = list.get(i).pid;
            procs.positionViewAtIndex(i, ListView.Contain);
            return true;
        }
        if (event.key === Qt.Key_Home || event.key === Qt.Key_End) {
            const i = event.key === Qt.Key_Home ? 0 : n - 1;
            selectedPid = list.get(i).pid;
            procs.positionViewAtIndex(i, ListView.Contain);
            return true;
        }
        if (event.key === Qt.Key_X || event.key === Qt.Key_Delete) {
            const i = selectedIndex();
            if (i < 0)
                return false;
            const p = list.get(i);
            Processes.kill(p.pid, p.name, (event.modifiers & Qt.ShiftModifier) !== 0);
            return true;
        }
        if (event.key === Qt.Key_S) {
            if (event.modifiers & Qt.ShiftModifier)
                Processes.setSort(gpu, sort.key, !sort.desc);
            else
                Processes.setSort(gpu, sortKeys[(sortKeys.indexOf(sort.key) + 1) % sortKeys.length]);
            return true;
        }
        if (event.key === Qt.Key_Escape && selectedPid >= 0) {
            selectedPid = -1;
            return true;
        }
        return false;
    }

    Component.onCompleted: Processes.use(gpu)
    Component.onDestruction: Processes.release(gpu)

    readonly property int rowHeight: 22

    Layout.fillWidth: true
    Layout.fillHeight: true
    Layout.minimumHeight: 20 + 26 + 3 * rowHeight
    radius: Theme.radiusLarge
    color: Theme.card

    // the columns, shared by the header and the rows
    component Cols: RowLayout {
        id: cols

        property string name
        property string kind                 // the user, or what the GPU does for it
        property string pid
        property real busy: 0                // the bar: 0..1 of the CPU, or of the GPU
        property string gpu                  // gpu, enc, dec and vram only in the GPU's list
        property string enc
        property string dec
        property string vram
        property string cpu
        property string mem
        property bool header: false

        spacing: procBox.gpu ? 8 : 10

        ProcessCell {
            header: cols.header
            gpu: procBox.gpu
            sortKey: "name"
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignLeft
            variant: cols.header ? "small" : "row"
            text: cols.name
        }

        ProcessCell {
            header: cols.header
            gpu: procBox.gpu
            sortKey: procBox.gpu ? "type" : "user"
            Layout.preferredWidth: procBox.gpu ? 58 : 76
            horizontalAlignment: Text.AlignLeft
            ink: Theme.dim
            text: cols.kind
        }

        ProcessCell {
            header: cols.header
            gpu: procBox.gpu
            sortKey: "pid"
            Layout.preferredWidth: 56
            ink: Theme.dim
            text: cols.pid
        }

        Item {
            Layout.preferredWidth: procBox.gpu ? 36 : 72
            Layout.preferredHeight: 4

            Meter {
                anchors.fill: parent
                visible: !cols.header
                fraction: cols.busy
            }
        }

        ProcessCell {
            header: cols.header
            gpu: procBox.gpu
            sortKey: "gpu"
            visible: procBox.gpu
            Layout.preferredWidth: 34
            text: cols.gpu
        }

        ProcessCell {
            header: cols.header
            gpu: procBox.gpu
            sortKey: "enc"
            visible: procBox.gpu
            Layout.preferredWidth: 34
            text: cols.enc
        }

        ProcessCell {
            header: cols.header
            gpu: procBox.gpu
            sortKey: "dec"
            visible: procBox.gpu
            Layout.preferredWidth: 34
            text: cols.dec
        }

        ProcessCell {
            header: cols.header
            gpu: procBox.gpu
            sortKey: "vram"
            visible: procBox.gpu
            Layout.preferredWidth: 60
            text: cols.vram
        }

        ProcessCell {
            header: cols.header
            gpu: procBox.gpu
            sortKey: "cpu"
            Layout.preferredWidth: 48
            text: cols.cpu
        }

        ProcessCell {
            header: cols.header
            gpu: procBox.gpu
            sortKey: "rss"
            Layout.preferredWidth: 60
            text: cols.mem
        }
    }

    ColumnLayout {
        anchors {
            fill: parent
            margins: 10
        }
        spacing: 0

        // the header, or for a moment what ending a process did
        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: 26

            Cols {
                anchors {
                    left: parent.left
                    right: parent.right
                    leftMargin: 4
                    rightMargin: 4 + 14 + 8 + (procs.contentHeight > procs.height ? 10 : 0)
                    verticalCenter: parent.verticalCenter
                }
                visible: Processes.killMessage === ""
                header: true
                name: (procBox.gpu ? "GPU process  ·  " : "Process  ·  ") + procBox.list.count
                kind: procBox.gpu ? "Type" : "User"
                pid: "PID"
                gpu: "GPU"
                enc: "Enc"
                dec: "Dec"
                vram: "VRAM"
                cpu: "CPU"
                mem: "Memory"
            }

            Txt {
                anchors {
                    left: parent.left
                    right: parent.right
                    verticalCenter: parent.verticalCenter
                }
                visible: Processes.killMessage !== ""
                variant: "small"
                font.bold: true
                color: Processes.killFailed ? Theme.urgent : Theme.accent
                text: Processes.killMessage
                elide: Text.ElideRight
            }
        }

        ListView {
            id: procs

            readonly property int pageRows: Math.max(1, Math.floor(height / procBox.rowHeight) - 1)
            readonly property real rowWidth: width - (contentHeight > height ? 10 : 0)

            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            model: procBox.list
            boundsBehavior: Flickable.StopAtBounds
            reuseItems: true
            cacheBuffer: 4 * procBox.rowHeight
            ScrollBar.vertical: Scroller {}

            // the rows hold still under the pointer (see Processes.held)
            HoverHandler {
                onHoveredChanged: Processes.held = hovered
            }

            delegate: Rectangle {
                id: row

                // its roles depend on the list (see Processes)
                required property var model
                readonly property int pid: model.pid ?? -1
                readonly property string name: model.name ?? ""
                readonly property real cpu: model.cpu ?? 0

                readonly property bool selected: pid === procBox.selectedPid

                width: procs.rowWidth
                height: procBox.rowHeight
                radius: Theme.radius / 2
                color: selected || rowMouse.containsMouse ? Theme.surface : Theme.surfaceClear
                Behavior on color {
                    CAnim {}
                }

                MouseArea {
                    id: rowMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton
                    onClicked: procBox.selectedPid = row.selected ? -1 : row.pid
                }

                Cols {
                    anchors {
                        left: parent.left
                        right: killButton.left
                        leftMargin: 4
                        rightMargin: 8
                        verticalCenter: parent.verticalCenter
                    }
                    name: row.name
                    kind: procBox.gpu ? ({
                            "G": "graphics",
                            "C": "compute",
                            "C+G": "both"
                        })[row.model.type] ?? "" : row.model.user ?? ""
                    pid: row.pid
                    busy: procBox.gpu ? row.model.gpu ?? 0 : row.cpu
                    gpu: Math.round((row.model.gpu ?? 0) * 100) + "%"
                    enc: Math.round((row.model.enc ?? 0) * 100) + "%"
                    dec: Math.round((row.model.dec ?? 0) * 100) + "%"
                    vram: SysMon.bytes(row.model.vram ?? 0)
                    cpu: (row.cpu * 100).toFixed(1) + "%"
                    mem: SysMon.bytes(row.model.rss ?? 0)
                }

                // TERM: asks it to quit
                IconButton {
                    id: killButton
                    anchors {
                        right: parent.right
                        rightMargin: 4
                        verticalCenter: parent.verticalCenter
                    }
                    width: 14
                    flat: true
                    icon: Icons.dismiss
                    color: Theme.dim
                    hoverColor: Theme.urgent
                    opacity: rowMouse.containsMouse || hovered || row.selected ? 1 : 0
                    onClicked: Processes.kill(row.pid, row.name, false)
                }
            }
        }
    }

    Txt {
        anchors.centerIn: parent
        visible: !(procBox.gpu ? Processes.gpuRead : Processes.read)
        variant: "dim"
        text: "Reading…"
    }
}
