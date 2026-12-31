import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services.system

// The System tab's GPU view (HubSystem.qml), nvtop-like: the GPU (graph, power, fan, video encoder and decoder)
// and its memory (graph, used, how busy), then the processes using it, busiest first unless told.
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
            value: SysMon.pct(Gpu.busy)
            detail: [SysMon.deg(Gpu.temp), Gpu.ghz >= 0 ? Gpu.ghz.toFixed(1) + " GHz" : ""].filter(s => s).join("  ·  ")

            Graph {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumHeight: 70
                values: Gpu.history
                color: Theme.gold
            }

            SystemBar {
                visible: Gpu.watts >= 0 && Gpu.maxWatts > 0
                name: "Power"
                fraction: Gpu.watts / Gpu.maxWatts
                text: Math.round(Gpu.watts) + " / " + Math.round(Gpu.maxWatts) + " W"
            }

            SystemBar {
                visible: Gpu.fan >= 0
                name: "Fan"
                fraction: Gpu.fan
                text: SysMon.pct(Gpu.fan)
            }

            SystemBar {
                visible: Gpu.encoder >= 0
                name: "Encoder"
                fraction: Gpu.encoder
                text: SysMon.pct(Gpu.encoder)
            }

            SystemBar {
                visible: Gpu.decoder >= 0
                name: "Decoder"
                fraction: Gpu.decoder
                text: SysMon.pct(Gpu.decoder)
            }
        }

        SystemBox {
            title: Gpu.integrated ? "GPU memory" : "VRAM"
            value: SysMon.gib(Gpu.vramUsed)
            detail: "of " + SysMon.gib(Gpu.vramTotal)

            Graph {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumHeight: 70
                values: Gpu.vramHistory
                color: Theme.foam
            }

            SystemBar {
                name: "Used"
                fraction: Gpu.vramTotal > 0 ? Gpu.vramUsed / Gpu.vramTotal : 0
                text: SysMon.pct(Gpu.vramTotal > 0 ? Gpu.vramUsed / Gpu.vramTotal : 0)
            }

            SystemBar {
                visible: Gpu.vramBusy >= 0
                name: "Busy"
                fraction: Gpu.vramBusy
                text: SysMon.pct(Gpu.vramBusy)
            }
        }
    }

    ProcessList {
        id: processList
        gpu: true
    }
}
