import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services.hardware
import qs.components.ui

// a short-lived bubble at the bottom of the screen: the volume, the microphone, the brightness
Scope {
    id: root

    property bool shown: false
    property bool loaded: false        // stays true while it fades out after `shown` goes false
    property bool ready: false         // ignore the initial values at startup

    property string kind: "volume"     // "volume" | "mic" | "brightness"

    Timer {
        running: true
        interval: 1500
        onTriggered: root.ready = true
    }

    Timer {
        id: hideTimer
        interval: 1500
        onTriggered: root.shown = false
    }

    function show(what) {
        if (!ready)
            return;
        kind = what;
        loaded = true;
        shown = true;
        hideTimer.restart();
    }

    // unload once the fade out is over
    Timer {
        running: root.loaded && !root.shown
        interval: Motion.out + 20
        onTriggered: root.loaded = false
    }

    Connections {
        target: Audio
        function onChanged() {
            root.show("volume");
        }
        function onMicChanged() {
            root.show("mic");
        }
    }

    Connections {
        target: Brightness
        function onChanged() {
            root.show("brightness");
        }
    }

    // ---------- what it shows ----------

    readonly property real value: kind === "brightness" ? Brightness.value : kind === "mic" ? Audio.micVolume : Audio.volume
    readonly property bool off: kind === "brightness" ? false : kind === "mic" ? Audio.micMuted : Audio.muted

    readonly property string icon: kind === "brightness" ? Icons.brightness : kind === "mic" ? (off ? Icons.micOff : Icons.mic) : Audio.icon

    readonly property string text: off ? "muted" : Math.round(value * 100) + "%"

    LazyLoader {
        active: root.loaded

        PanelWindow {
            anchors.bottom: true
            margins.bottom: 100
            implicitWidth: 280
            implicitHeight: 48
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "qs-osd"
            mask: Region {}   // click-through

            Rectangle {
                anchors.fill: parent
                radius: Theme.radiusLarge          // a surface, like the dropdowns and windows
                color: Theme.bg
                border.color: Theme.border

                // created at 0, so it fades in on the first frame too
                property bool started: false
                Component.onCompleted: Qt.callLater(() => started = true)

                opacity: root.shown && started ? 1 : 0
                Behavior on opacity {
                    Anim {
                        duration: root.shown ? Motion.normal : Motion.out
                        curve: root.shown ? Motion.enter : Motion.exit
                    }
                }

                RowLayout {
                    anchors {
                        fill: parent
                        leftMargin: 14
                        rightMargin: 14
                    }
                    spacing: 12

                    Txt {
                        Layout.preferredWidth: 20
                        horizontalAlignment: Text.AlignHCenter
                        text: root.icon
                        color: root.off ? Theme.dim : Theme.accent
                        font.pixelSize: Theme.fontSize + 3
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 8
                        radius: height / 2
                        color: Theme.surface

                        Rectangle {
                            width: parent.width * Math.min(root.value, 1)
                            height: parent.height
                            radius: height / 2
                            color: root.off ? Theme.dim : Theme.accent
                        }
                    }

                    Txt {
                        Layout.preferredWidth: 50
                        horizontalAlignment: Text.AlignRight
                        text: root.text
                    }
                }
            }
        }
    }
}
