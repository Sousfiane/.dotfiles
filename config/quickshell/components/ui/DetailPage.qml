import QtQuick
import QtQuick.Layouts
import qs.config

// One entry of a panel's list, opened in its place (a package's details, a file's diff): ‹ and its name, with
// `actions` on the right, over what's declared inside. `list` is the ScrollList on show, which the keys scroll.
ColumnLayout {
    id: root

    property string title: ""
    property int titleElide: Text.ElideRight
    property alias actions: actionRow.data
    required property ScrollList list

    signal back                             // the ‹ button, or a key

    spacing: Theme.sectionGap

    // the keys every such page has; true when it's used. `nav`: the panel's Selection, for the next and previous entry
    function key(event, nav) {
        const shift = event.modifiers & Qt.ShiftModifier;
        const ctrl = event.modifiers & Qt.ControlModifier;

        switch (event.key) {
        case Qt.Key_J:
        case Qt.Key_Down:
            if (shift)
                nav.move(1);
            else
                list.scrollBy(40);
            return true;
        case Qt.Key_K:
        case Qt.Key_Up:
            if (shift)
                nav.move(-1);
            else
                list.scrollBy(-40);
            return true;
        // half a page
        case Qt.Key_D:
        case Qt.Key_PageDown:
            if (event.key === Qt.Key_D && !ctrl)
                return false;
            list.scrollBy(list.height / 2);
            return true;
        case Qt.Key_U:
        case Qt.Key_PageUp:
            if (event.key === Qt.Key_U && !ctrl)
                return false;
            list.scrollBy(-list.height / 2);
            return true;
        case Qt.Key_G:
            if (shift)
                list.positionViewAtEnd();
            else
                list.positionViewAtBeginning();
            return true;
        case Qt.Key_H:
        case Qt.Key_Left:
        case Qt.Key_Backspace:
        case Qt.Key_Escape:
            back();
            return true;
        }
        return false;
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
            text: root.title
            font.bold: true
            elide: root.titleElide
        }

        RowLayout {
            id: actionRow
            Layout.fillWidth: false
            spacing: 10
        }
    }
}
