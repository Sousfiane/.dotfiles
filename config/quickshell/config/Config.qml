pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// The shell's settings that aren't the theme: terminal, weather place, calendar colours, dock pins, paths.
Singleton {
    readonly property string home: Quickshell.env("HOME")

    // the terminal xdg-terminal-exec opens, as config/xdg-terminals.list pins it ("kitty"): its desktop entry, for the
    // icon of its floating windows in the dock and the workspace cards
    readonly property string terminal: (terminals.text().split("\n").find(l => /\.desktop\s*$/.test(l)) ?? "kitty.desktop").trim().replace(/\.desktop$/, "")
    FileView {
        id: terminals
        path: (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/xdg-terminals.list"
        blockLoading: true
        printErrors: false
    }

    // the floating terminal's app id, which Hyprland's rules float (theme.json's classes, which its binds read too)
    readonly property string floatingClass: Theme.theme.classes.floatingTerminal

    // command line that runs `cmd` in a floating terminal window: the same as SUPER + SHIFT + Return
    function floatingTerm(cmd) {
        return ["xdg-terminal-exec", "--app-id=" + floatingClass, "--", ...cmd];
    }

    // command line that starts `cmd` outside the shell's own unit, where it would close when that restarts. Without
    // the shell's allocator settings (its unit's MALLOC_CONF): uwsm-app's scope keeps the environment it's started with
    function app(cmd) {
        return ["env", "-u", "MALLOC_CONF", "uwsm-app", "--", ...cmd];
    }

    // the launcher's web search ("? query"): the query goes at the end, URL-encoded
    property string searchUrl: "https://duckduckgo.com/?q="

    // weather in the hub: a city ("Paris", "Lyon"...), or "" to locate by IP address
    property string weatherLocation: "Lille"

    // calendar in the hub (CalDAV). Server, user and app password live in the keyring, not here:
    // `~/.dotfiles/install/install.sh calendar` asks for them and stores them
    // color per calendar name; unlisted calendars use Theme.accent. Nextcloud's own colors are ignored.
    //   e.g. ({ "Personal": Theme.foam, "Work": Theme.gold })
    property var calendarColors: ({})

    // the dock's pins before you change them (right-click an icon, or an app in the launcher, to pin/unpin).
    // Desktop entry ids: the .desktop file name without the extension. Your changes are kept in
    // ~/.local/state/quickshell/.../dock-pins.json; delete it to come back to this list.
    property var dockPins: ["kitty", "zen", "org.gnome.Nautilus", "vesktop", "spotify-launcher"]

    property string dotfilesRepo: home + "/.dotfiles"
    property string wallpaperDir: home + "/.wallpapers"
    property string wallpaperDefault: wallpaperDir + "/Mountain.jpg"     // until one is picked (a new machine)
    property string wallpaperState: Quickshell.statePath("wallpaper")    // the wallpaper picked, next to the dock pins
}
