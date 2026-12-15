import Quickshell
import QtQuick
import qs.config
import qs.services.capture
import qs.components.ui

// The clipboard history (SUPER + V): a searchable list of text and images, Enter copies one again.
// Shown in its own panel and in the hub.
SearchList {
    icon: Icons.clipboard
    title: "Clipboard"
    subtitle: ClipHistory.entries.length + " entries"
    placeholder: "Search clipboard..."
    emptyText: ClipHistory.items.length === 0 ? "No clipboard history found" : "No matching entries"
    hint: "Enter to copy • arrows to navigate • Ctrl+R refresh • Esc to close"
    // diffed by clip id: a search keeps the rows that still match, thumbnails and all
    model: ScriptModel {
        values: ClipHistory.entries
        objectProp: "clipId"
    }

    onSearched: text => ClipHistory.query = text
    onAccepted: index => {
        const item = ClipHistory.entries[index];
        if (item)
            ClipHistory.copy(item.clipId);
    }

    Keys.onPressed: event => {
        if (event.key === Qt.Key_R && (event.modifiers & Qt.ControlModifier)) {
            ClipHistory.refresh();
            event.accepted = true;
        }
    }

    delegate: SearchRow {
        id: row

        required property var modelData
        readonly property string clipId: modelData.clipId
        readonly property bool isImage: modelData.kind === "image"
        readonly property bool imageReady: (ClipHistory.thumbs[clipId] ?? "") === "ready"

        // ask the service for the thumbnail when the row appears
        Component.onCompleted: if (isImage)
            ClipHistory.requestThumb(clipId, modelData.imageExt)

        // an image's row is taller, with a bigger thumbnail
        leadWidth: isImage ? 112 : 42
        leadHeight: isImage ? 63 : 24
        image: imageReady ? Images.fileUrl(ClipHistory.thumbPath(clipId, modelData.imageExt)) : ""
        glyph: isImage ? Icons.fileImage : Icons.fileDocument
        // the text's line breaks and runs of spaces as single spaces, wrapped onto up to four lines when long
        text: modelData.preview.replace(/\s+/g, " ").trim()
        lines: 4

        onClicked: ClipHistory.copy(clipId)
    }
}
