import QtQuick
import qs.config
import qs.services.windows

// Stand-in for the hyprbars title bar while a window is fullscreen (hyprbars draws none then).
// It slides down under the bar on a top-edge hover, like macOS brings back the window's title bar
// with the menu bar. Drawn the way hyprbars does, from the same measurements and buttons (theme.json's titleBar), and
// its buttons run the same actions (hypr's actions/titlebar.lua).
Rectangle {
    id: root

    property string screenName: ""
    readonly property var target: Fullscreen.window(screenName)
    readonly property var spec: Theme.titleBar

    // the window has the focus: else its title is dimmed and its dots are grey
    readonly property bool active: target?.wayland?.activated ?? false

    // the dots and the gaps around them, which the centered title keeps clear of on both sides
    readonly property int buttonsWidth: spec.dotGap + spec.buttons.length * (spec.dotSize + spec.dotGap)

    function run(action) {
        Fullscreen.run(screenName, action);
    }

    height: spec.height
    color: Theme.withAlpha(Theme.base, Theme.terminalAlpha)

    Text {
        anchors.centerIn: parent
        width: Math.max(0, parent.width - 2 * (root.spec.padding + root.buttonsWidth))
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideRight
        text: root.target?.title ?? ""
        textFormat: Text.PlainText
        color: root.active ? Theme.text : Theme.subtle
        font.family: Theme.fonts.mono
        font.pixelSize: root.spec.textSize     // hyprbars' is in pixels too
        font.weight: root.spec.textWeight
    }

    // 1px hairline closing the bar + title bar block off from the content, like macOS's title bar separator
    Rectangle {
        anchors {
            left: parent.left
            right: parent.right
            bottom: parent.bottom
        }
        height: 1
        color: Theme.line
    }

    // double-click anywhere on the bar leaves fullscreen, like hyprbars' on_double_click enters it
    MouseArea {
        anchors.fill: parent
        onDoubleClicked: root.run("fullscreen")
    }

    // rightmost first, like hyprbars' buttons
    Row {
        anchors {
            right: parent.right
            rightMargin: root.spec.padding
            verticalCenter: parent.verticalCenter
        }
        layoutDirection: Qt.RightToLeft
        spacing: root.spec.dotGap

        Repeater {
            model: root.spec.buttons

            delegate: Rectangle {
                id: dot

                required property var modelData
                width: root.spec.dotSize
                height: width
                radius: width / 2
                color: root.active ? Theme.colors[modelData.color] : Theme.withAlpha(Theme.muted, root.spec.inactiveDotAlpha)

                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -root.spec.dotGap / 2     // half the gap on each side: easier to hit than the dot
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.run(dot.modelData.action)
                }
            }
        }
    }
}
