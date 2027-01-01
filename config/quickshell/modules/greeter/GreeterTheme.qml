import Quickshell
import Quickshell.Io
import QtQuick
import qs.config

// The greeter's theme, as config/Theme.qml reads it but from `home` (the user's, the greeter runs as another
// user) and once: nothing is watched, created or applied. The merged theme (~/.local/state/theme/current.json:
// theme.json, the fonts picked and the current palette, written by merge.py), and the shell's current
// wallpaper.
Scope {
    id: root

    required property string home

    FileView {
        id: currentFile
        path: root.home + "/.local/state/theme/current.json"
        blockLoading: true
        printErrors: false
    }

    // what's missing from it, or all of it: ThemeDefaults
    readonly property var settings: {
        try {
            return ThemeDefaults.fill(JSON.parse(currentFile.text()));
        } catch (e) {
            return ThemeDefaults.fill(null);
        }
    }

    readonly property var colors: settings.colors
    readonly property string font: settings.font.ui
    readonly property int fontSize: settings.font.uiPixelSize
    readonly property int radius: settings.radius.large
    readonly property real panelAlpha: settings.opacity.panel
    readonly property real controlAlpha: settings.opacity.control

    // the shell's current wallpaper: its state file (services/appearance/Wallpapers.qml), the newest if there are several;
    // until one is picked, Config.wallpaperDefault, from the user's home
    property string wallpaper: ""
    property bool wallpaperPending: true        // being looked for: the screen waits for it, or it would come up twice
    Process {
        running: true
        command: ["sh", "-c", 'f=$(ls -t "$1"/.local/state/quickshell/by-shell/*/wallpaper 2>/dev/null | head -n 1); [ -n "$f" ] && head -n 1 "$f" || echo "$1/.wallpapers/Mountain.jpg"', "sh", root.home]
        stdout: StdioCollector {
            onStreamFinished: {
                const path = text.trim();
                if (path !== "")
                    root.wallpaper = Images.fileUrl(path);
                root.wallpaperPending = false;
            }
        }
    }

    // whatever happens to that, the login comes up
    Timer {
        running: root.wallpaperPending
        interval: 1500
        onTriggered: root.wallpaperPending = false
    }
}
