import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services
import qs.components.ui

// The hub's System tab, in two subtabs: the overview, btop-like (SystemOverview.qml), and the GPU, nvtop-like
// (SystemGpu.qml), there only with an NVIDIA GPU. Each has its process list. Created only while the tab shows,
// and SysMon reads only while it exists: for both, so the graphs carry on from one subtab to the other.
//
// Keys (HubPanel passes them on): h l / left right the subtabs, the rest to the process list (ProcessList.qml).
ColumnLayout {
    id: root
    spacing: 10

    property bool gpu: false             // the GPU subtab shows

    Component.onCompleted: SysMon.useDetail()
    Component.onDestruction: SysMon.releaseDetail()

    function handleKey(event) {
        if (SysMon.hasGpu) {
            if (event.key === Qt.Key_H || event.key === Qt.Key_Left) {
                gpu = false;
                return true;
            }
            if (event.key === Qt.Key_L || event.key === Qt.Key_Right) {
                gpu = true;
                return true;
            }
        }
        return view.item?.handleKey(event) ?? false;
    }

    RowLayout {
        Layout.alignment: Qt.AlignHCenter
        visible: SysMon.hasGpu
        spacing: 6

        Pill {
            text: "Overview"
            minWidth: 90
            active: !root.gpu
            onClicked: root.gpu = false
        }

        Pill {
            text: "GPU"
            minWidth: 90
            active: root.gpu
            onClicked: root.gpu = true
        }
    }

    Loader {
        id: view
        Layout.fillWidth: true
        Layout.fillHeight: true
        sourceComponent: root.gpu ? gpuView : overview
    }

    Component {
        id: overview
        SystemOverview {}
    }
    Component {
        id: gpuView
        SystemGpu {}
    }
}
