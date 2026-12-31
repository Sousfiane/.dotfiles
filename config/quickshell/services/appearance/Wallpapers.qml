pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick
import Qt.labs.folderlistmodel
import qs.config
import qs.services.shell

// The wallpapers in ~/.wallpapers, filtered for the picker, and the one chosen (kept in Quickshell's
// state, drawn by modules/background).
Singleton {
    id: root

    property string query: ""

    readonly property string dir: Config.wallpaperDir
    readonly property var files: folderModel      // what the grid shows

    readonly property var extensions: ["png", "jpg", "jpeg", "webp", "bmp", "gif"]
    readonly property var filters: {
        // strip characters that would act as wildcards in the filter
        const q = query.trim().replace(/[\[\]\\?*]/g, "");
        return extensions.map(e => "*" + q + "*." + e);
    }

    readonly property bool open: Panels.isShown("wallpaper")      // its panel, or in the hub

    // start fresh on every open
    onOpenChanged: if (open)
        query = ""

    // the wallpaper on screen, drawn by modules/background (crossfades on change): the one picked, or
    // Config.wallpaperDefault before any is
    property string current: stateFile.text().trim() || Config.wallpaperDefault
    readonly property string currentUrl: current ? Images.fileUrl(current) : ""     // for Image.source

    function isCurrent(path) {
        return current === path;
    }

    function apply(path) {
        current = path;
        stateFile.setText(path + "\n");

        Panels.hide("wallpaper");
    }

    FileView {
        id: stateFile
        path: Config.wallpaperState
        blockLoading: true
        printErrors: false                   // none before the first one is picked
    }

    FolderListModel {
        id: folderModel

        folder: Images.fileUrl(root.dir)
        showDirs: false
        showFiles: true
        sortField: FolderListModel.Name
        caseSensitive: false
        nameFilters: root.filters
    }
}
