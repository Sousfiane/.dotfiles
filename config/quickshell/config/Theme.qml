pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// The system theme, from the merged theme ~/.local/state/theme/current.json: theme.json in config/theme
// (fonts, radii, opacities), the fonts picked in the theme picker over its own, and the current palette's
// colours on top, put together by config/theme/merge.py. Hyprland, kitty, Neovim, tmux and zsh read the same
// file. It's kept up to date outside the shell (the `theme` command runs config/theme/apply.py): this file
// only follows it, and says what each colour is used for.
Singleton {
    id: root

    readonly property string themeDir: Quickshell.env("HOME") + "/.config/theme"
    readonly property string stateDir: Quickshell.env("HOME") + "/.local/state/theme"

    // ---------- the merged theme ----------

    FileView {
        id: currentFile

        path: root.stateDir + "/current.json"
        blockLoading: true
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
    }

    // the last version that parsed (it's written in one step, so only a missing file fails). A plain object
    // changed in place, so keeping it doesn't make the binding below run again
    readonly property var cache: ({
            theme: null
        })
    function parse(text) {
        try {
            cache.theme = JSON.parse(text);
        } catch (e) {}
        return cache.theme;
    }
    readonly property var theme: ThemeDefaults.fill(parse(currentFile.text()))
    readonly property var colors: theme.colors
    readonly property string paletteName: theme.palette ?? ""
    // the palette's own fields (its name, dark, gtk...), as the theme picker shows them
    readonly property var palette: theme
    // the fonts in use: theme.json's with the picked ones on top { ui, uiPixelSize, mono, monoPointSize, app, appPointSize }
    readonly property var fonts: theme.font

    // theme.json as it is, for its own defaults (the theme picker marks the default font)
    FileView {
        id: settingsFile

        path: root.themeDir + "/theme.json"
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()
    }
    readonly property var settings: {
        try {
            return JSON.parse(settingsFile.text());
        } catch (e) {
            return {
                font: {}
            };
        }
    }

    // the palette, by name
    readonly property color base: colors.base
    readonly property color overlay: colors.overlay
    readonly property color muted: colors.muted
    readonly property color subtle: colors.subtle
    readonly property color text: colors.text
    readonly property color love: colors.love
    readonly property color gold: colors.gold
    readonly property color rose: colors.rose
    readonly property color pine: colors.pine
    readonly property color foam: colors.foam
    readonly property color iris: colors.iris

    // ---------- transparency ----------
    readonly property real alpha: theme.opacity.panel             // bar, dropdowns, toasts, OSD
    readonly property real surfaceAlpha: theme.opacity.control    // rows, buttons and inputs drawn on top of those
    readonly property real terminalAlpha: theme.opacity.terminal  // the fullscreen title bar, as kitty and hyprbars

    // `c` with opacity `a` (0..1)
    function withAlpha(c, a) {
        return Qt.rgba(c.r, c.g, c.b, a);
    }

    // fully opaque versions, for anything that must never show through
    readonly property color bgSolid: base
    readonly property color surfaceSolid: overlay

    // Semantic names used by the modules
    readonly property color bg: withAlpha(base, alpha)
    readonly property color surface: withAlpha(overlay, surfaceAlpha)
    readonly property color card: withAlpha(overlay, 0.35)          // a section's box (Card), the hub's sidebar
    readonly property color border: iris
    readonly property color fg: text
    readonly property color dim: subtle
    readonly property color accent: iris
    readonly property color urgent: love
    readonly property color line: muted   // also Hyprland's window border
    readonly property color hairline: withAlpha(text, 0.12)   // a thin outline on a picture, an empty slot's edge
    readonly property color faint: withAlpha(text, 0.08)      // a scrollbar's track, a graph's grid

    // what something filled with `c` turns to under the pointer, the same everywhere: a see-through one (a row, a
    // card) fills like a selected row, a filled one moves towards the text's colour (lighter in a dark palette, darker in
    // a light one), a solid fill (the accent) further than a translucent one (a pill, a switch's track)
    function hovered(c) {
        return c.a < 0.01 ? surface : Qt.tint(c, withAlpha(text, c.a > 0.9 ? 0.35 : 0.15));
    }

    // the same colours fully see-through: fade to these instead of "transparent", which is
    // transparent *black* and would dip through a dark tint on the way
    readonly property color surfaceClear: withAlpha(overlay, 0)
    readonly property color accentClear: withAlpha(iris, 0)

    readonly property string font: fonts.ui
    readonly property int fontSize: fonts.uiPixelSize
    // corners, by what they round (theme.json): a surface floating over the desktop (a dropdown, the dock,
    // a toast, the OSD; Hyprland's windows too), what sits on one (rows, buttons, inputs), small marks
    // (swatches, boxes). Circles and pills are height / 2, whatever their size
    readonly property int radiusLarge: theme.radius.large
    readonly property int radius: theme.radius.medium
    readonly property int radiusSmall: theme.radius.small
    readonly property int barHeight: 32
    readonly property int sectionGap: 12    // between a panel's parts: its header, sections, list and hint
    // every panel on the right edge, so going from one to another only changes the card's height (DropdownPanel)
    readonly property int sidePanelWidth: 480
    // a window's title bar, as hyprbars draws it: its measurements, and its buttons (the first is the rightmost)
    readonly property var titleBar: theme.titleBar
}
