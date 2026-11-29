import Quickshell
import Quickshell.Io
import QtQuick
import qs.config

// The greeter's theme, as config/Theme.qml reads it but from `home` (the user's, the greeter runs as another
// user) and once: nothing is watched, created or applied. The merged theme (~/.local/state/theme/current.json:
// theme.json, the fonts picked and the current palette, written by merge.sh), and the shell's current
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

    // the shell's current wallpaper: its state file (services/Wallpapers.qml), the newest if there are several
    property string wallpaper: ""
    Process {
        running: true
        command: ["sh", "-c", 'f=$(ls -t "$1"/.local/state/quickshell/by-shell/*/wallpaper 2>/dev/null | head -n 1) && head -n 1 "$f"', "sh", root.home]
        stdout: StdioCollector {
            onStreamFinished: {
                const path = text.trim();
                if (path !== "")
                    root.wallpaper = Icons.fileUrl(path);
            }
        }
    }

    // the palette's colours are hex strings: made a colour first (a string has no r, g, b: black)
    function alpha(c, a) {
        const k = Qt.tint(c, "transparent");
        return Qt.rgba(k.r, k.g, k.b, a);
    }
}
