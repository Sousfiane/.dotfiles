import Quickshell
import qs.modules.background
import qs.modules.bar
import qs.modules.battery
import qs.modules.osd
import qs.modules.notifications
import qs.modules.power
import qs.modules.workspaces
import qs.modules.hub
import qs.modules.hub.settings
import qs.modules.pickers
import qs.modules.share
import qs.modules.lock
import qs.modules.tray
import qs.modules.dock
import qs.modules.polkit
import qs.modules.switcher
import qs.services.capture
import qs.services.hardware
import qs.services.info
import qs.services.session
import qs.services.software
import qs.components.panel

// The shell: the bar, the wallpaper, the dock, the toasts and every panel, each on the monitors it
// needs.
ShellRoot {
    // singletons are created on first use: these must exist from the start (the media keys', the screen sharing
    // picker's, the brightness keys' and SUPER + B, E, C's IPC targets, the polkit agent, the idle times, the power
    // profile, the pause when the headphones are unplugged)
    readonly property var startServices: [Media, Share, Polkit, Idle, DefaultApps, Brightness, PowerMode, Headphones]
    // the first theme icon looked up here, on the main thread: KDE's i18n (through qt6ct-kde) starts watching for
    // language changes on the first lookup, which warns from the thread that loads images
    readonly property bool iconsReady: Quickshell.hasThemeIcon("application-x-executable")

    Background {}
    Bar {}
    PickerPanels {}
    Osd {}
    NotifPopups {}
    NotifPanel {}
    PowerPanel {}
    WsPanel {}
    WsDragChip {}
    HubPanel {}
    PagePanels {}
    BatteryPanel {}
    SharePanel {}
    PolkitPanel {}
    LockScreen {}
    TrayPanel {}
    AppDock {}
    SwitcherPanel {}

    // the window the right edge's dropdowns share: one card, growing or shrinking from one to another
    SharedDropdown {}
}
