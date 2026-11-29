import Quickshell
import qs.modules.background
import qs.modules.bar
import qs.modules.osd
import qs.modules.notifications
import qs.modules.mixer
import qs.modules.displays
import qs.modules.bluetooth
import qs.modules.power
import qs.modules.updates
import qs.modules.dotfiles
import qs.modules.workspaces
import qs.modules.hub
import qs.modules.pickers
import qs.modules.network
import qs.modules.share
import qs.modules.lock
import qs.modules.tray
import qs.modules.dock
import qs.modules.polkit
import qs.modules.switcher
import qs.modules.overview
import qs.services
import qs.components.panel

// The shell: the bar, the wallpaper, the dock, the toasts and every panel, each on the monitors it
// needs.
ShellRoot {
    // singletons are created on first use: these must exist from the start (the media keys' and the
    // screen sharing picker's and the overview's IPC targets, the polkit agent, hypridle's times)
    readonly property var startServices: [Media, Share, Polkit, Overview, Idle]

    Background {}
    Bar {}
    PickerPanels {}
    Osd {}
    NotifPopups {}
    NotifPanel {}
    MixerPanel {}
    DisplaysPanel {}
    BtPanel {}
    PowerPanel {}
    UpdatesPanel {}
    DotfilesPanel {}
    WsPanel {}
    WsDragChip {}
    HubPanel {}
    NetPanel {}
    SharePanel {}
    PolkitPanel {}
    LockScreen {}
    TrayPanel {}
    AppDock {}
    SwitcherPanel {}
    OverviewPanel {}

    // the window the right edge's dropdowns share: one card, growing or shrinking from one to another
    SharedDropdown {}
}
