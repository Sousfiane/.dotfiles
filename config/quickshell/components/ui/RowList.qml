import QtQuick
import QtQuick.Controls

// A list with the shell's scrollbar, and a gutter for it: as tall as its place (ScrollList grows with its rows).
ListView {
    clip: true

    // rows size to this instead of `width`, leaving a gutter for the scrollbar while it shows
    readonly property real rowWidth: width - (vbar.size < 1 ? vbar.width + 6 : 0)

    // only shows when the list overflows
    ScrollBar.vertical: Scroller {
        id: vbar
    }
}
