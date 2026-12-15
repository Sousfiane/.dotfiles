import QtQuick
import qs.config
import qs.services.appearance
import qs.components.ui

// The wallpaper picker (SUPER + W): a searchable list of the images in ~/.wallpapers.
// Shown in its own panel and as a page of the hub's settings.
SearchList {
    icon: Icons.wallpaper
    title: "Wallpapers"
    subtitle: Wallpapers.files.count + " images"
    placeholder: "Search wallpapers..."
    emptyText: "No wallpapers found in " + Wallpapers.dir
    hint: "Enter to apply • arrows to navigate • Esc to close"
    model: Wallpapers.files

    onSearched: text => Wallpapers.query = text
    onAccepted: index => {
        const path = Wallpapers.files.get(index, "filePath");
        if (path)
            Wallpapers.apply(path);
    }

    delegate: SearchRow {
        id: row

        required property string fileName
        required property url fileUrl
        required property string filePath

        leadWidth: 112
        leadHeight: 63
        image: fileUrl
        text: fileName
        elide: Text.ElideMiddle
        // the one on screen
        badge: Wallpapers.isCurrent(filePath) ? Icons.check : ""
        badgeColor: Theme.accent

        onClicked: Wallpapers.apply(filePath)
    }
}
