import Quickshell
import QtQuick
import qs.config
import qs.services.shell
import qs.services.windows

// After the workspace dots: the floating mode of the workspace this monitor shows (every window floats, in a cascade:
// services/windows/FloatSpace.qml), its glyph columns when tiled, stacked windows when floating. A click switches it,
// as SUPER + CTRL + F does.
BarButton {
    id: root
    required property ShellScreen screen

    readonly property int wsId: Screens.monitorOf(screen)?.activeWorkspace?.id ?? -1

    icon: FloatSpace.isOn(wsId) ? Icons.floating : Icons.tiling
    glyphs: [Icons.tiling, Icons.floating]
    iconSize: Theme.fontSize + 1          // 2 px under the other bar glyphs: Codicons draw large
    visible: wsId > 0

    onClicked: FloatSpace.toggle(wsId)
}
