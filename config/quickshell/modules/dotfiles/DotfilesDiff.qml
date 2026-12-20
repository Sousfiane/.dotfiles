import QtQuick
import qs.services.software
import qs.components.ui

// One file's diff in the dotfiles panel: its path, whether it's staged, and Dotfiles.diffLines coloured
// like git's. The panel loads the diff (Dotfiles.loadDiff) and passes it its keys.
DetailPage {
    id: root

    property var file: null                 // the Dotfiles.files entry shown

    title: file?.path ?? ""
    titleElide: Text.ElideMiddle
    list: lines
    actions: [
        Txt {
            variant: "dim"
            text: root.status
        },
        Pill {
            text: root.file?.staged && !root.file?.unstaged ? "Unstage" : "Stage"
            minWidth: 64
            onClicked: Dotfiles.toggleStage(root.file)
        }
    ]

    // what the status letters mean
    readonly property string status: {
        if (!file)
            return "";
        if (file.untracked)
            return "untracked";
        if (file.staged && file.unstaged)
            return "partly staged";
        return file.staged ? "staged" : "not staged";
    }

    ScrollList {
        id: lines
        fill: true
        visible: Dotfiles.diffLines.length > 0
        maxHeight: 480
        spacing: 0
        model: Dotfiles.diffLines

        delegate: DiffLine {}
    }

    EmptyState {
        fill: true
        visible: Dotfiles.diffLines.length === 0
        text: Dotfiles.diffLoading ? "Loading…" : "No changes against HEAD"
    }
}
