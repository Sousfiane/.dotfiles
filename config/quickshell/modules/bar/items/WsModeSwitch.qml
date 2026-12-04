import Quickshell
import QtQuick
import qs.config
import qs.services.shell
import qs.services.windows

// After the workspace dots: whether the workspace this monitor shows is floating (services/windows/WsMode.qml), two
// panes when it's tiled, stacked windows when it has a window you floated. A click on a floating one tiles them all
// again.
BarButton {
    id: root
    required property ShellScreen screen

    readonly property int wsId: Screens.monitorOf(screen)?.activeWorkspace?.id ?? -1
    readonly property bool floating: WsMode.isFloating(wsId)

    icon: floating ? Icons.wsFloat : Icons.wsTile
    glyphs: [Icons.wsTile, Icons.wsFloat]
    iconSize: Theme.fontSize + 1          // 2 px under the other bar glyphs: Codicons draw large
    visible: wsId > 0

    onClicked: if (floating)
        WsMode.tileAll(wsId)
}
