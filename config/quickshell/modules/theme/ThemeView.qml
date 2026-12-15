import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services.appearance
import qs.services.desktop
import qs.components.ui

// The appearance: the palettes in ~/.config/theme/palettes, each as a small desktop in its colours, then the fonts
// (the shell's, the terminal's and the apps'). Picking a palette switches the whole desktop live; the panel
// stays open, so you can watch it change and try the next. A font opens the list of installed ones, each
// drawn in itself, and picking one applies it the same way. Last, the dock: always shown or auto-hide.
// Shown in its own panel and as a page of the hub's settings.
ColumnLayout {
    id: menu

    // the font being picked ("ui", "mono" or "app"), or "" on the main page
    property string fontRole: ""
    readonly property var fontRoleInfo: Themes.fontRoles.find(r => r.key === fontRole) ?? null
    readonly property var fontChoices: fontRole === "mono" ? Themes.monoFonts : Themes.fonts
    Component.onCompleted: Themes.refresh()

    spacing: Theme.sectionGap

    readonly property int columns: Math.max(2, Math.min(4, Math.floor(width / 170)))
    readonly property int paletteCount: Themes.palettes.length
    // the dock row, after the fonts
    readonly property int dockIndex: paletteCount + Themes.fontRoles.length

    // the main page: the palettes, the fonts, then the dock
    Selection {
        id: nav
        count: menu.dockIndex + 1
    }
    // a font's list
    Selection {
        id: fontNav
        count: menu.fontChoices.length
        view: fontList
    }

    // the selection sits on the current palette when the list (re)loads, and follows a switch made
    // elsewhere (the `theme` command)
    function selectCurrent() {
        nav.select(Themes.palettes.findIndex(p => p.id === Themes.current));
    }
    Connections {
        target: Themes
        function onPalettesChanged() {
            menu.selectCurrent();
        }
        function onCurrentChanged() {
            menu.selectCurrent();
        }
    }

    // a font's list opens on the font in use
    function openFonts(key) {
        menu.fontRole = key;
        fontNav.select(Math.max(0, menu.fontChoices.indexOf(Theme.fonts[key])));
        Qt.callLater(() => fontList.positionViewAtIndex(fontNav.index, ListView.Center));
    }
    function closeFonts() {
        const i = Themes.fontRoles.findIndex(r => r.key === menu.fontRole);
        menu.fontRole = "";
        nav.select(menu.paletteCount + i);
    }

    // Enter on the main page: a palette applies, a font opens its list, the dock switches mode
    function activate(i) {
        if (i === menu.dockIndex)
            Dock.setAlwaysShow(!Dock.alwaysShow);
        else if (i < menu.paletteCount)
            Themes.set(Themes.palettes[i]?.id ?? "");
        else
            openFonts(Themes.fontRoles[i - menu.paletteCount].key);
    }

    // the palettes are a grid: j k go by row there, h l by one
    function moveInGrid(event) {
        const i = nav.index, n = menu.paletteCount;
        switch (event.key) {
        case Qt.Key_H:
        case Qt.Key_Left:
            if (i >= n)
                return false;
            nav.move(-1);
            break;
        case Qt.Key_L:
        case Qt.Key_Right:
            if (i >= n)
                return false;
            nav.select(Math.min(n - 1, i + 1));
            break;
        case Qt.Key_J:
        case Qt.Key_Down:
            if (i >= n)
                return false;
            nav.select(i + menu.columns < n ? i + menu.columns : n);
            break;
        case Qt.Key_K:
        case Qt.Key_Up:
            if (i > n)
                return false;
            nav.select(i === n ? n - 1 : Math.max(0, i - menu.columns));
            break;
        default:
            return false;
        }
        event.accepted = true;
        return true;
    }

    Keys.onPressed: event => {
        if (menu.fontRole !== "") {
            if (fontNav.navigate(event))
                return;
            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                Themes.setFont(menu.fontRole, menu.fontChoices[fontNav.index]);
            // back to the main page (Escape too: it only closes the panel from there)
            else if (event.key === Qt.Key_Escape || event.key === Qt.Key_H || event.key === Qt.Key_Left || event.key === Qt.Key_Backspace)
                menu.closeFonts();
            else
                return;
            event.accepted = true;
            return;
        }

        if (moveInGrid(event) || nav.navigate(event))
            return;
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || ((event.key === Qt.Key_L || event.key === Qt.Key_Right) && nav.index >= menu.paletteCount))
            menu.activate(nav.index);
        // a font's size, on its row
        else if (nav.index >= menu.paletteCount && nav.index < menu.dockIndex && (event.key === Qt.Key_Minus || event.key === Qt.Key_Plus || event.key === Qt.Key_Equal))
            Themes.changeFontSize(Themes.fontRoles[nav.index - menu.paletteCount], event.key === Qt.Key_Minus ? -1 : 1);
        else {
            // a number picks that palette directly
            const i = parseInt(event.text) - 1;
            if (!(i >= 0 && i < menu.paletteCount))
                return;
            nav.select(i);
            Themes.set(Themes.palettes[i].id);
        }
        event.accepted = true;
    }

    PanelHeader {
        icon: Icons.palette
        title: menu.fontRoleInfo ? menu.fontRoleInfo.label + " font" : "Appearance"
        subtitle: menu.fontRoleInfo ? menu.fontRoleInfo.what : (Theme.palette?.name ?? "")
    }

    // ---------- main page: palettes ----------
    CardGroup {
        visible: menu.fontRole === ""
        title: "Theme"
        padding: 12

        GridLayout {
            Layout.fillWidth: true
            columns: menu.columns
            columnSpacing: 12
            rowSpacing: 12

            Repeater {
                model: Themes.palettes

                delegate: PaletteCard {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    selected: nav.index === index
                    onPointed: nav.select(index)
                }
            }
        }
    }

    // ---------- main page: fonts ----------
    CardGroup {
        visible: menu.fontRole === ""
        title: "Fonts"

        Repeater {
            model: Themes.fontRoles

            delegate: FontRoleCard {
                Layout.fillWidth: true
                selected: nav.index === menu.paletteCount + index
                // the card's own click (the size buttons sit above it and keep theirs)
                onSelectRequested: menu.openFonts(modelData.key)
                onPointed: nav.select(menu.paletteCount + index)
            }
        }
    }

    // ---------- main page: the dock ----------
    CardGroup {
        visible: menu.fontRole === ""
        title: "Dock"

        SelectableCard {
            id: dockRow

            Layout.fillWidth: true
            implicitHeight: 44
            selected: nav.index === menu.dockIndex
            onSelectRequested: Dock.setAlwaysShow(!Dock.alwaysShow)

            RowLayout {
                anchors {
                    fill: parent
                    leftMargin: 12
                    rightMargin: 12
                }
                spacing: 12

                Txt {
                    Layout.fillWidth: true
                    text: "Always shown"
                    font.bold: dockRow.selected
                }

                Txt {
                    visible: !Dock.alwaysShow
                    variant: "dim"
                    text: "shows at the bottom edge"
                }

                Toggle {
                    checked: Dock.alwaysShow
                    onToggled: Dock.setAlwaysShow(!Dock.alwaysShow)
                }
            }

            MouseArea {
                anchors.fill: parent
                z: -1
                hoverEnabled: true
                acceptedButtons: Qt.NoButton
                cursorShape: Qt.PointingHandCursor
                onEntered: nav.select(menu.dockIndex)
            }
        }
    }

    // ---------- a font's list ----------
    ScrollList {
        id: fontList

        visible: menu.fontRole !== ""
        maxHeight: 360
        model: menu.fontChoices

        delegate: FontChoice {
            width: fontList.rowWidth
            role: menu.fontRole
            selected: fontNav.index === index
            onPointed: fontNav.select(index)
        }
    }

    Hint {
        keys: menu.fontRole !== "" ? "j k select • Enter apply • h or Esc back" : "h j k l select • Enter apply / toggle • - + font size • number palette • Esc close"
    }
}
