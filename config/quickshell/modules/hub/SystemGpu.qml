import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services
import qs.components.ui

// The System tab's GPU view (HubSystem.qml), nvtop-like: the GPU (graph, power, fan, video encoder and decoder)
// and its memory (graph, used, how busy), then the processes using it, busiest first.
ColumnLayout {
    spacing: 10

    function handleKey(event) {
        return processList.handleKey(event);
    }

    GridLayout {
        Layout.fillWidth: true
        Layout.fillHeight: false             // its own height: the processes take the rest
        columns: 2
        columnSpacing: 10
        uniformCellWidths: true
        uniformCellHeights: true

        SystemBox {
            title: "GPU"
            value: SysMon.pct(SysMon.gpu)
            detail: [SysMon.deg(SysMon.gpuTemp), SysMon.gpuGhz >= 0 ? SysMon.gpuGhz.toFixed(1) + " GHz" : ""].filter(s => s).join("  ·  ")

            Graph {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumHeight: 70
                values: SysMon.gpuHistory
                color: Theme.gold
            }

            SystemBar {
                visible: SysMon.gpuWatts >= 0 && SysMon.gpuMaxWatts > 0
                name: "Power"
                fraction: SysMon.gpuWatts / SysMon.gpuMaxWatts
                text: Math.round(SysMon.gpuWatts) + " / " + Math.round(SysMon.gpuMaxWatts) + " W"
            }

            SystemBar {
                visible: SysMon.gpuFan >= 0
                name: "Fan"
                fraction: SysMon.gpuFan
                text: SysMon.pct(SysMon.gpuFan)
            }

            SystemBar {
                visible: SysMon.gpuEncoder >= 0
                name: "Encoder"
                fraction: SysMon.gpuEncoder
                text: SysMon.pct(SysMon.gpuEncoder)
            }

            SystemBar {
                visible: SysMon.gpuDecoder >= 0
                name: "Decoder"
                fraction: SysMon.gpuDecoder
                text: SysMon.pct(SysMon.gpuDecoder)
            }
        }

        SystemBox {
            title: "VRAM"
            value: SysMon.gib(SysMon.vramUsed)
            detail: "of " + SysMon.gib(SysMon.vramTotal)

            Graph {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumHeight: 70
                values: SysMon.vramHistory
                color: Theme.foam
            }

            SystemBar {
                name: "Used"
                fraction: SysMon.vramTotal > 0 ? SysMon.vramUsed / SysMon.vramTotal : 0
                text: SysMon.pct(SysMon.vramTotal > 0 ? SysMon.vramUsed / SysMon.vramTotal : 0)
            }

            SystemBar {
                visible: SysMon.vramBusy >= 0
                name: "Busy"
                fraction: SysMon.vramBusy
                text: SysMon.pct(SysMon.vramBusy)
            }
        }
    }

    ProcessList {
        id: processList
        gpu: true
    }
}
