import QtQuick
import QtQuick.Layouts

// The small centred line of help at the bottom of a panel: `keys`, its items apart by " • " ("Enter to apply • Esc to
// close"). Too long for its panel, it wraps between items, never inside one, into lines of about the same length, so
// no "Esc close" is left alone on the last.
Txt {
    id: root

    property string keys: ""

    readonly property string separator: " • "
    readonly property real room: parent?.width ?? 0
    readonly property int lines: room > 0 ? Math.ceil(whole.width / room) : 1

    TextMetrics {
        id: whole
        font: root.font
        text: root.text
    }

    variant: "small"
    Layout.fillWidth: true
    // the items' own spaces and hyphens don't break ("Wi-Fi"): no-break spaces, a word joiner after each hyphen
    text: keys.split(separator).map(k => k.replace(/ /g, "\u00a0").replace(/-/g, "-\u2060")).join(separator)
    // as wide as one line of several, so they come out even
    Layout.maximumWidth: lines > 1 ? whole.width / lines + 60 : Number.POSITIVE_INFINITY
    Layout.alignment: Qt.AlignHCenter
    horizontalAlignment: Text.AlignHCenter
    wrapMode: Text.Wrap
}
