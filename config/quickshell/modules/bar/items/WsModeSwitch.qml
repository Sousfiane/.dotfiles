import Quickshell
import QtQuick
import qs.config
import qs.services.shell
import qs.services.windows

// After the workspace dots: the mode of the workspace this monitor shows (services/windows/WsMode.qml), one window
// when its columns are the whole screen wide, two panes when they're half of it, stacked windows when they all float.
// A click opens the menu of the three (workspaces/WsModePanel.qml).
BarButton {
    id: root
    required property ShellScreen screen

    readonly property int wsId: Screens.monitorOf(screen)?.activeWorkspace?.id ?? -1

    icon: WsMode.option(wsId).icon
    glyphs: WsMode.options.map(o => o.icon)
    iconSize: Theme.fontSize + 1          // 2 px under the other bar glyphs: Codicons draw large
    open: WsMode.open && WsMode.menuWs === wsId
    visible: wsId > 0

    onClicked: WsMode.toggleMenu(wsId)
}
