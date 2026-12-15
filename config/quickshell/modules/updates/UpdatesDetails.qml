import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services.software
import qs.components.ui

// One package in the updates panel: a repo one's fields, or the diff of an AUR one's build files, to read before
// they're run. The panel loads them (Updates.loadDetails) and drives the scrolling from its keys.
ColumnLayout {
    id: root

    property var pkg: null                  // the Updates.packages entry shown
    readonly property bool held: !!Updates.held[pkg?.name ?? ""]
    readonly property var list: pkg?.aur ? diff : fields

    signal back                             // the ‹ button

    spacing: Theme.sectionGap

    function scrollBy(dy) {
        list.scrollBy(dy);
    }
    // half a screen down (1) or up (-1)
    function scrollPage(direction) {
        list.scrollBy(direction * list.height / 2);
    }
    function toStart() {
        list.positionViewAtBeginning();
    }
    function toEnd() {
        list.positionViewAtEnd();
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 10

        IconButton {
            flat: true
            icon: "‹"
            color: Theme.dim
            onClicked: root.back()
        }

        Txt {
            Layout.fillWidth: true
            text: root.pkg?.name ?? ""
            font.bold: true
            elide: Text.ElideRight
        }

        Txt {
            Layout.maximumWidth: 260
            variant: "dim"
            text: root.pkg ? root.pkg.from + " → " + root.pkg.to : ""
            elide: Text.ElideMiddle
        }

        Pill {
            text: root.held ? "Include" : "Hold back"
            minWidth: 72
            onClicked: Updates.toggleHeld(root.pkg)
        }
    }

    ScrollList {
        id: diff
        fill: true
        visible: count > 0
        maxHeight: 480
        spacing: 0
        model: Updates.detailLines

        delegate: DiffLine {}
    }

    ScrollList {
        id: fields
        fill: true
        visible: count > 0
        maxHeight: 480
        spacing: 6
        model: Updates.detailFields

        delegate: RowLayout {
            id: field
            required property var modelData

            width: ListView.view.rowWidth
            spacing: 12

            Txt {
                Layout.preferredWidth: 110
                Layout.alignment: Qt.AlignTop
                variant: "dim"
                text: field.modelData.label
            }

            Txt {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignTop
                variant: "row"
                text: field.modelData.value
                wrapMode: Text.Wrap
            }
        }
    }

    EmptyState {
        fill: true
        visible: diff.count === 0 && fields.count === 0
        text: Updates.detailsLoading ? "Loading…" : Updates.detailsFailed ? (root.pkg?.aur ? "Could not read its build files from the AUR" : "Could not read the package") : "No changes in its build files"
    }
}
