import QtQuick
import QtQuick.Controls

// A list with the shell's scrollbar, and a gutter for it: as tall as its place (ScrollList grows with its rows).
ListView {
    clip: true

    // rows size to this instead of `width`, leaving a gutter for the scrollbar while it shows
    readonly property real rowWidth: width - (vbar.size < 1 ? vbar.width + 6 : 0)

    // driven by a SearchBox: new text goes back to the first row, up and down change the current one
    function reset() {
        currentIndex = 0;
        positionViewAtBeginning();
    }
    function step(direction) {
        if (direction === "down")
            incrementCurrentIndex();
        else if (direction === "up")
            decrementCurrentIndex();
    }

    // only shows when the list overflows
    ScrollBar.vertical: Scroller {
        id: vbar
    }
}
