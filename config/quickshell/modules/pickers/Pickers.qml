pragma Singleton
import Quickshell
import QtQuick
import qs.config
import qs.modules.launcher
import qs.modules.wallpaper
import qs.modules.theme
import qs.modules.clipboard
import qs.modules.screenshot
import qs.modules.keybinds
import qs.modules.packages

// The pickers, each shown in its own panel (PickerPanels) and in the hub, as a tool (Panels.tools) or a page of
// the settings (SettingsPages). A new one is a view and an entry here:
//   id, label, icon   its panel's name (`qs ipc call <id> toggle`), and how the hub shows it
//   key               opens it from the hub's Home
//   size              its card, [width, height]: 0 = as tall as its content
//   padding           its panel's (16 unless set)
//   takesKeys         no search box: the view itself takes the keyboard
Singleton {
    id: root

    readonly property var all: [
        {
            id: "launcher",
            label: "Apps",
            icon: Icons.apps,
            key: "a",
            size: [560, 440],
            view: launcher
        },
        {
            id: "wallpaper",
            label: "Wallpapers",
            icon: Icons.wallpaper,
            key: "w",
            size: [1000, 760],
            padding: 20,
            view: wallpaper
        },
        {
            id: "theme",
            label: "Appearance",
            icon: Icons.palette,
            key: "e",
            size: [600, 0],
            takesKeys: true,
            view: theme
        },
        {
            id: "clipboard",
            label: "Clipboard",
            icon: Icons.clipboard,
            key: "c",
            size: [1000, 760],
            padding: 20,
            view: clipboard
        },
        {
            id: "screenshot",
            label: "Screenshot",
            icon: Icons.screenshot,
            key: "s",
            size: [420, 0],
            takesKeys: true,
            view: screenshot
        },
        {
            id: "keybinds",
            label: "Keybinds",
            icon: Icons.keyboard,
            key: "?",
            size: [640, 620],
            view: keybinds
        },
        {
            id: "install",
            label: "Install",
            icon: Icons.packageInstall,
            key: "i",
            size: [640, 520],
            view: install
        },
        {
            id: "remove",
            label: "Remove",
            icon: Icons.packageRemove,
            key: "r",
            size: [640, 520],
            view: remove
        }
    ]

    Component {
        id: launcher
        LauncherView {}
    }
    Component {
        id: wallpaper
        WallpaperView {}
    }
    Component {
        id: theme
        ThemeView {}
    }
    Component {
        id: clipboard
        ClipboardView {}
    }
    Component {
        id: screenshot
        ScreenshotView {}
    }
    Component {
        id: keybinds
        KeybindsView {}
    }
    Component {
        id: install
        InstallView {}
    }
    Component {
        id: remove
        RemoveView {}
    }
}
