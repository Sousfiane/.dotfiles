import QtQuick
import qs.config
import qs.components.ui

// What pops up over a dock icon (its menu, its windows' previews): a card in the dock's look, fading in and out with
// `shown`.
Rectangle {
    property bool shown: false

    visible: opacity > 0
    opacity: shown ? 1 : 0
    radius: Theme.radiusLarge
    color: Theme.bg
    border.width: 1
    border.color: Theme.line

    Behavior on opacity {
        Anim {
            duration: Motion.fast
        }
    }
}
