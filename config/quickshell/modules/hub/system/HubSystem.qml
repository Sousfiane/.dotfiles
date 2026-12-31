import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services.system
import qs.components.ui

// The settings' System page, in two tabs: the overview, btop-like (SystemOverview.qml), and the GPU, nvtop-like
// (SystemGpu.qml), there only with an NVIDIA or AMD GPU. Each has its process list. Created only while the page shows,
// and SysMon reads only while it exists: for both, so the graphs carry on from one tab to the other.
//
// Keys (HubView passes them on): h l / left right the tabs, the rest to the process list (ProcessList.qml).
ColumnLayout {
    id: root
    spacing: Theme.sectionGap

    property bool gpu: false             // the GPU tab shows

    Component.onCompleted: SysMon.use()
    Component.onDestruction: SysMon.release()

    function handleKey(event) {
        if (Gpu.present) {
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

    PanelHeader {
        icon: Icons.system
        title: "System"
    }

    // as the mixer's tabs, there only with an NVIDIA or AMD GPU
    TabRow {
        visible: Gpu.present
        labels: ["Overview", "GPU"]
        current: root.gpu ? 1 : 0
        onPicked: index => root.gpu = index === 1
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
