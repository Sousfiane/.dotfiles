import Quickshell
import QtQuick
import qs.config
import qs.services.shell
import qs.services.windows

// After the workspace dots: whether the workspace this monitor shows is tiled (three tiles: a pane beside two) or floating (stacked
// windows), as services/windows/WsMode.qml has it. A mixed one, tiled windows with floating ones over them, shows as
// tiled. A click switches it: a tiled one floats whole, the others (a mixed one too) tile whole.
BarButton {
    id: root
    required property ShellScreen screen

    readonly property int wsId: Screens.monitorOf(screen)?.activeWorkspace?.id ?? -1
    readonly property string mode: WsMode.mode(wsId)

    icon: mode === "float" ? Icons.wsFloat : Icons.wsTile
    glyphs: [Icons.wsTile, Icons.wsFloat]
    iconSize: Theme.fontSize + 1          // 2 px under the other bar glyphs: Codicons draw large
    visible: wsId > 0

    onClicked: WsMode.toggle(wsId)
}
