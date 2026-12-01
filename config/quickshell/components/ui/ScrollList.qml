import QtQuick
import QtQuick.Layouts
import qs.config

// A list that grows with its rows up to `maxHeight`, then scrolls, with a gutter for the scrollbar. With `fill`, it
// also takes whatever height is left, where its view is given more than it asks for (a page of the hub).
RowList {
    id: root

    property real maxHeight: 420
    property bool fill: false

    // grow and shrink in step with the rows' add/remove/displaced transitions, instead of
    // jumping to the new size and cutting off rows that are still sliding into place
    property bool animateHeight: false
    property real shownHeight: Math.min(contentHeight, maxHeight)
    Behavior on shownHeight {
        enabled: root.animateHeight
        Anim {
            duration: Motion.resize
        }
    }

    function scrollBy(d) {
        const max = Math.max(0, contentHeight - height);
        contentY = Math.max(0, Math.min(max, contentY + d));
    }

    Layout.fillWidth: true
    Layout.fillHeight: fill
    Layout.preferredHeight: shownHeight
    spacing: 2
}
