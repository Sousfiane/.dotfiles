import QtQuick
import qs.config

// A glyph (or a few digits) centred by its ink, not its text box: Nerd Font icons sit off-centre in their box, each
// differently, and a line of text has room under its baseline.
Item {
    id: root

    property string icon: ""
    property color color: Theme.fg
    property real size: Theme.fontSize + 1
    property bool bold: false

    TextMetrics {
        id: ink
        font: glyph.font
        text: root.icon
    }

    Txt {
        id: glyph
        text: root.icon
        color: root.color
        font.pixelSize: root.size
        font.bold: root.bold
        x: Math.round((root.width - ink.tightBoundingRect.width) / 2 - ink.tightBoundingRect.x)
        y: Math.round((root.height - ink.tightBoundingRect.height) / 2 - baselineOffset - ink.tightBoundingRect.y)
    }
}
