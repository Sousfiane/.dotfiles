import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services.hardware
import qs.services.system
import qs.components.ui

// The System tab's overview (HubSystem.qml): an even grid of CPU (graph, load, temperature, power, clock, each thread
// and its temperature; with the GPU by default, as btop's: its line on the graph, its use and VRAM under the threads,
// switched by the box's title or G),
// memory (graph, used, cache, swap), disks (read and write graph, how full each is) and network (down and up
// graph, the connection), then every process, busiest first unless told.
ColumnLayout {
    id: overview
    spacing: 10

    // the processor's own figure, else the whole chip's, which its graphics' driver has
    readonly property real watts: SysMon.cpuWatts >= 0 ? SysMon.cpuWatts : Gpu.chipWatts
    readonly property bool withGpu: Gpu.present && SysMon.cpuWithGpu

    function handleKey(event) {
        if (event.key === Qt.Key_G && Gpu.present) {
            SysMon.cpuWithGpu = !SysMon.cpuWithGpu;
            return true;
        }
        return processList.handleKey(event);
    }

    // ---------- CPU, memory, disks, network: two by two, every cell the same size ----------
    GridLayout {
        Layout.fillWidth: true
        Layout.fillHeight: false             // its own height: the processes take the rest
        columns: 2
        columnSpacing: 10
        rowSpacing: 10
        uniformCellWidths: true
        uniformCellHeights: true

        SystemBox {
            title: overview.withGpu ? "CPU + GPU" : "CPU"
            switchable: Gpu.present
            onSwitched: SysMon.cpuWithGpu = !SysMon.cpuWithGpu
            value: SysMon.pct(SysMon.cpu)
            detail: [SysMon.deg(SysMon.cpuTemp), SysMon.cpuGhz > 0 ? SysMon.cpuGhz.toFixed(1) + " GHz" : "", overview.watts >= 0 ? Math.round(overview.watts) + " W" : ""].filter(s => s).join("  ·  ")

            Graph {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumHeight: 40
                values: SysMon.cpuHistory
                // the GPU's use as a line over it, on the same scale
                values2: overview.withGpu ? Gpu.history : []
                color2: Theme.gold

                Row {
                    spacing: 10

                    Txt {
                        variant: "small"
                        text: SysMon.load ? "load " + SysMon.load : ""
                    }

                    Txt {
                        visible: overview.withGpu
                        variant: "small"
                        color: Theme.gold
                        text: "— GPU"
                    }
                }
            }

            // each thread, and its core's temperature where it can be read
            GridLayout {
                Layout.fillWidth: true
                columns: SysMon.threadTemps.length ? 3 : 4
                columnSpacing: 10
                rowSpacing: 4
                uniformCellWidths: true

                Repeater {
                    model: SysMon.cores

                    delegate: RowLayout {
                        required property real modelData
                        required property int index

                        Layout.fillWidth: true
                        spacing: 4

                        Txt {
                            Layout.preferredWidth: 14
                            variant: "small"
                            text: index
                        }

                        Meter {
                            Layout.fillWidth: true
                            fraction: modelData
                        }

                        Txt {
                            readonly property real temp: SysMon.threadTemps[index] ?? -1

                            Layout.preferredWidth: 26
                            visible: temp >= 0
                            horizontalAlignment: Text.AlignRight
                            variant: "small"
                            color: temp >= 90 ? Theme.urgent : Theme.dim
                            text: SysMon.deg(temp)
                        }
                    }
                }
            }

            // the GPU, with the CPU
            SystemBar {
                visible: overview.withGpu
                name: "GPU"
                fraction: Math.max(0, Gpu.busy)
                text: [SysMon.pct(Math.max(0, Gpu.busy)), SysMon.deg(Gpu.temp), Gpu.watts >= 0 ? Math.round(Gpu.watts) + " W" : ""].filter(s => s).join("  ·  ")
            }

            SystemBar {
                visible: overview.withGpu
                name: Gpu.integrated ? "GPU RAM" : "VRAM"
                fraction: Gpu.vramTotal > 0 ? Gpu.vramUsed / Gpu.vramTotal : 0
                text: SysMon.gib(Gpu.vramUsed) + " / " + SysMon.gib(Gpu.vramTotal)
            }
        }

        SystemBox {
            title: "Memory"
            value: SysMon.memUsed < 0 ? "…" : SysMon.gib(SysMon.memUsed)
            detail: "of " + SysMon.gib(SysMon.memTotal)

            Graph {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumHeight: 40
                values: SysMon.memHistory
                color: Theme.foam
            }

            SystemBar {
                name: "Used"
                fraction: SysMon.memTotal > 0 ? SysMon.memUsed / SysMon.memTotal : 0
                text: SysMon.gib(Math.max(0, SysMon.memUsed))
            }

            SystemBar {
                name: "Cache"
                fraction: SysMon.memTotal > 0 ? SysMon.memCached / SysMon.memTotal : 0
                text: SysMon.gib(SysMon.memCached)
            }

            SystemBar {
                visible: SysMon.swapTotal > 0
                name: "Swap"
                fraction: SysMon.swapTotal > 0 ? SysMon.swapUsed / SysMon.swapTotal : 0
                text: SysMon.swapUsed.toFixed(1) + " / " + SysMon.gib(SysMon.swapTotal)
            }
        }

        SystemBox {
            title: "Disks"
            detail: "read " + SysMon.bytes(SysMon.diskRead, true) + "   write " + SysMon.bytes(SysMon.diskWrite, true)

            // reads filled, writes as a line, on the same scale (the busiest moment shown)
            Graph {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumHeight: 40
                values: SysMon.readHistory
                values2: SysMon.writeHistory
                max: 0
                color: Theme.gold
                color2: Theme.rose
            }

            Repeater {
                model: SysMon.disks

                delegate: SystemBar {
                    required property var modelData
                    name: modelData.mount
                    fraction: modelData.size > 0 ? modelData.used / modelData.size : 0
                    text: modelData.size > 0 ? SysMon.bytes(modelData.used) + " / " + SysMon.bytes(modelData.size) : "offline"
                }
            }
        }

        SystemBox {
            title: "Network"
            detail: "↓ " + SysMon.bytes(SysMon.down, true) + "   ↑ " + SysMon.bytes(SysMon.up, true)

            // down filled, up as a line, on the same scale (the busiest moment shown)
            Graph {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumHeight: 40
                values: SysMon.downHistory
                values2: SysMon.upHistory
                max: 0
                color: Theme.iris
                color2: Theme.rose

                Txt {
                    variant: "small"
                    text: "peak " + SysMon.bytes(Math.max(0, ...SysMon.downHistory, ...SysMon.upHistory), true)
                }
            }

            SystemLine {
                name: Net.online ? Net.title : "Link"
                text: Net.online ? [Net.activeDevice.name, Net.kind === "wifi" ? SysMon.pct(Net.strength) : "", Net.speed].filter(s => s).join("  ·  ") : "offline"
            }

            SystemLine {
                name: "Address"
                text: Net.ip.split("/")[0]
            }

            SystemLine {
                name: "Gateway"
                text: Net.gateway ? Net.gateway + (SysMon.ping >= 0 ? "  ·  " + SysMon.ping.toFixed(1) + " ms" : "") : ""
            }

            SystemLine {
                name: "Since boot"
                text: "↓ " + SysMon.bytes(SysMon.received) + "   ↑ " + SysMon.bytes(SysMon.sent)
            }

            SystemLine {
                name: "Connections"
                text: SysMon.connections >= 0 ? SysMon.connections + " TCP" : ""
            }
        }
    }

    ProcessList {
        id: processList
    }
}
