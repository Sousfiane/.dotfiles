import Quickshell
import QtQuick
import qs.config
import qs.services.shell
import qs.services.windows

// After the workspace dots: whether the workspace this monitor shows is tiled (two panes), floating (stacked windows)
// or mixed (a pane beside a window), as services/windows/WsMode.qml has it. A click switches it: a tiled one floats
// whole, the others tile whole.
BarButton {
    id: root
    required property ShellScreen screen

    readonly property int wsId: Screens.monitorOf(screen)?.activeWorkspace?.id ?? -1
    readonly property string mode: WsMode.mode(wsId)

    icon: mode === "float" ? Icons.wsFloat : mode === "mixed" ? Icons.wsMixed : Icons.wsTile
    glyphs: [Icons.wsTile, Icons.wsFloat, Icons.wsMixed]
    iconSize: Theme.fontSize + 1          // 2 px under the other bar glyphs: Codicons draw large
    visible: wsId > 0

    onClicked: WsMode.toggle(wsId)
}
