pragma Singleton
import Quickshell
import QtQuick

// What an Image's source takes, from a path or an icon's name.
Singleton {
    // the url of a local file: a "#" or "?" in its name would end the path, a "%" start a code
    function fileUrl(path) {
        return "file://" + path.replace(/%/g, "%25").replace(/#/g, "%23").replace(/\?/g, "%3F");
    }

    // an app's icon, by theme name or path (a desktop entry, a notification, a game's cover). A path is loaded as is:
    // Qt reads the format from the file, so Heroic's covers, cached without an extension, load too. `fallback` as
    // Quickshell.iconPath takes it
    function icon(icon, fallback) {
        return (icon ?? "").startsWith("/") ? fileUrl(icon) : Quickshell.iconPath(icon ?? "", fallback);
    }
}
