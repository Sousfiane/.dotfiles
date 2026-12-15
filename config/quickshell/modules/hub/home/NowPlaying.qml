import QtQuick
import QtQuick.Layouts
import qs.config
import qs.components.ui
import qs.services.info
import qs.services.hardware

// The current MPRIS player (hub), as a phone's media card: the cover and the track with a round play button between
// previous and next, then one line of the time played, the progress (click to seek), the length and a short volume
// slider.
ColumnLayout {
    id: root

    readonly property var player: Media.player
    readonly property bool hasLength: Media.length > 0
    readonly property bool playing: player?.isPlaying ?? false

    // the player's own audio streams, set together (as the mixer sets one): the slider shows the first. Spotify's own
    // slider follows them; a browser's page (YouTube) keeps its own
    readonly property var streams: Mixer.streamsOf(Media.playerPid, player?.trackTitle ?? "")
    readonly property var stream: streams[0] ?? null
    readonly property bool muted: stream?.audio?.muted ?? false

    visible: Media.active
    spacing: 10

    // MPRIS does not push position updates: ask for them while this is on screen and something plays
    // (only the hub shows the position, and it is loaded only while open)
    Timer {
        running: root.visible && root.playing
        interval: 1000
        repeat: true
        onTriggered: root.player.positionChanged()
    }

    // ---------- cover, track, controls ----------
    RowLayout {
        Layout.fillWidth: true
        spacing: 12

        Rectangle {
            implicitWidth: 64
            implicitHeight: 64
            radius: Theme.radius
            color: Theme.surface
            clip: true

            Txt {
                anchors.centerIn: parent
                visible: cover.status !== Image.Ready
                text: Icons.music
                color: Theme.dim
                font.pixelSize: Theme.fontSize + 10
            }

            AppIcon {
                id: cover
                anchors.fill: parent
                source: root.player?.trackArtUrl ?? ""
                fillMode: Image.PreserveAspectCrop
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2

            Txt {
                Layout.fillWidth: true
                variant: "heading"
                elide: Text.ElideRight
                text: root.player?.trackTitle ?? ""
            }

            Txt {
                Layout.fillWidth: true
                variant: "dim"
                elide: Text.ElideRight
                text: root.player?.trackArtist || root.player?.identity || ""
            }

            // the app playing it, when the artist took the line above
            Txt {
                Layout.fillWidth: true
                visible: text !== "" && (root.player?.trackArtist ?? "") !== ""
                variant: "small"
                elide: Text.ElideRight
                text: root.player?.identity ?? ""
            }
        }

        IconButton {
            flat: true
            icon: Icons.previous
            enabled: root.player?.canGoPrevious ?? false
            color: enabled ? Theme.fg : Theme.dim
            hoverColor: Theme.accent
            onClicked: Media.previous()
        }

        // play / pause: the card's main button
        Rectangle {
            implicitWidth: 40
            implicitHeight: 40
            radius: width / 2
            color: playMouse.containsMouse ? Theme.hovered(Theme.accent) : Theme.accent
            opacity: (root.player?.canTogglePlaying ?? false) ? 1 : 0.5
            Behavior on color {
                CAnim {}
            }

            Txt {
                anchors.centerIn: parent
                // the play triangle's ink leans left in its box
                anchors.horizontalCenterOffset: root.playing ? 0 : 1
                text: root.playing ? Icons.pause : Icons.play
                color: Theme.bgSolid
                font.pixelSize: Theme.fontSize + 4
            }

            MouseArea {
                id: playMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Media.toggle()
            }
        }

        IconButton {
            flat: true
            icon: Icons.next
            enabled: root.player?.canGoNext ?? false
            color: enabled ? Theme.fg : Theme.dim
            hoverColor: Theme.accent
            onClicked: Media.next()
        }
    }

    // ---------- time, progress, length, volume ----------
    RowLayout {
        Layout.fillWidth: true
        spacing: 8

        Txt {
            visible: root.hasLength || Media.live
            variant: "small"
            color: Media.live ? Theme.urgent : Theme.dim
            text: Media.live ? "● live" : Media.fmt(root.player?.position ?? 0)
        }

        Meter {
            Layout.fillWidth: true
            visible: root.hasLength
            warnAt: 2
            animated: false
            lit: seekMouse.containsMouse
            fraction: root.hasLength ? (root.player?.position ?? 0) / Media.length : 0

            // click to seek
            MouseArea {
                id: seekMouse
                anchors.fill: parent
                anchors.margins: -6
                enabled: root.player?.canSeek ?? false
                hoverEnabled: true
                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: event => root.player.position = Media.length * Math.max(0, Math.min(1, (event.x - 6) / parent.width))
            }
        }

        Txt {
            visible: root.hasLength
            variant: "small"
            text: Media.fmt(Media.length)
        }

        // nothing to show the progress of: the volume keeps to the right
        Item {
            Layout.fillWidth: true
            visible: !root.hasLength
        }

        // the volume, short: the mixer has the long one
        IconButton {
            visible: root.stream !== null
            Layout.leftMargin: 6
            flat: true
            icon: root.muted ? Icons.volumeOff : Icons.volumeHigh
            color: root.muted ? Theme.urgent : Theme.dim
            hoverColor: Theme.accent
            size: Theme.fontSize
            onClicked: {
                const mute = !root.muted;
                for (const n of root.streams)
                    n.audio.muted = mute;
            }
        }

        VolumeSlider {
            visible: root.stream !== null
            Layout.preferredWidth: 80
            thickness: 4
            max: 1
            value: root.stream?.audio?.volume ?? 0
            muted: root.muted
            onMoved: v => {
                for (const n of root.streams)
                    Mixer.setVolume(n, v);
            }
            onStepped: d => {
                for (const n of root.streams)
                    Mixer.adjust(n, d);
            }
        }
    }
}
