import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import qs.config
import qs.services.hardware
import qs.services.info
import qs.services.notifications
import qs.services.session
import qs.components.ui
import qs.modules.weather

// The hub's Home, in cards: the day and the weather, the toggles, what's playing, then the calendar and the selected
// day's events side by side, taking the height that's left. HubView keeps it while another page shows (hidden, not removed), so the calendar keeps its month and day.
ColumnLayout {
    id: root
    spacing: 12

    // a toggle's page
    signal picked(string id)

    // Home's own keys: the calendar and the media. False for a key it doesn't use
    function handleKey(key) {
        switch (key) {
        case Qt.Key_Left:
        case Qt.Key_H:
            calendar.shiftMonth(-1);
            break;
        case Qt.Key_Right:
        case Qt.Key_L:
            calendar.shiftMonth(1);
            break;
        case Qt.Key_J:
        case Qt.Key_Down:
            calendar.moveDay(1);
            break;
        case Qt.Key_K:
        case Qt.Key_Up:
            calendar.moveDay(-1);
            break;
        case Qt.Key_T:
            calendar.goToday();
            break;
        case Qt.Key_P:
        case Qt.Key_Space:
            Media.toggle();
            break;
        case Qt.Key_N:
            Media.next();
            break;
        case Qt.Key_B:
            Media.previous();
            break;
        default:
            return false;
        }
        return true;
    }

    // ---------- time and date, weather next to them, on the accent's tint ----------
    HomeCard {
        Layout.fillWidth: true
        padding: 16
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop {
                position: 0
                color: Theme.withAlpha(Theme.accent, 0.22)
            }
            GradientStop {
                position: 1
                color: Theme.withAlpha(Theme.overlay, 0.35)
            }
        }

        RowLayout {
            anchors.fill: parent
            spacing: 12

            // fresh weather whenever the hub opens (the service also refreshes every 30 minutes)
            Component.onCompleted: Weather.refreshIfStale()

            DateTimeBlock {
                Layout.fillWidth: true
            }

            // the columns hold only fixed-size text, so this is what lets the row span the card
            Item {
                Layout.fillWidth: true
            }

            WeatherBlock {
                iconSize: Theme.fontSize + 22
                tempSize: Theme.fontSize + 18
                descSize: Theme.fontSize
                smallSize: Theme.fontSize - 1
                descWidth: 240
                Layout.fillWidth: false             // nested layouts fill by default: stay against the right edge
                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
            }
        }
    }

    // ---------- quick toggles: above the media, so they don't move when a track starts ----------
    RowLayout {
        Layout.fillWidth: true
        spacing: 8

        QuickToggle {
            icon: Net.wifiOn ? Icons.wifi4 : Icons.wifiOff
            label: "Wi-Fi"
            status: !available ? "Unavailable" : !Net.wifiOn ? "Off" : Net.wifiNetwork?.name ?? "On"
            active: Net.wifiOn && Net.wifiDevice !== null
            available: Net.wifiDevice !== null
            onClicked: Net.toggleWifi()
            onDetail: root.picked("network")
        }

        QuickToggle {
            icon: Bt.connected ? Icons.bluetoothConnected : Bt.powered ? Icons.bluetooth : Icons.bluetoothOff
            label: "Bluetooth"
            status: !available ? "Unavailable" : Bt.connected ? "Connected" : Bt.powered ? "On" : "Off"
            active: Bt.powered
            available: Bt.adapter !== null
            onClicked: Bt.togglePower()
            onDetail: root.picked("bluetooth")
        }

        QuickToggle {
            icon: Notifs.dnd ? Icons.bellOff : Icons.bell
            label: "Silent"
            active: Notifs.dnd
            onClicked: Notifs.dnd = !Notifs.dnd
            onDetail: root.picked("notifications")
        }

        QuickToggle {
            icon: Icons.keepAwake
            label: "Awake"
            active: Idle.keepAwake
            onClicked: Idle.keepAwake = !Idle.keepAwake
            onDetail: root.picked("idle")
        }
    }

    // ---------- now playing (only while a player has a track), over its blurred cover ----------
    HomeCard {
        id: media
        Layout.fillWidth: true
        visible: Media.active
        padding: 12

        NowPlaying {
            anchors.fill: parent
        }

        // the cover, blurred and faint, behind the card's content (kept inside its rounded corners)
        Item {
            anchors.fill: parent
            anchors.margins: -media.padding
            z: -1

            Image {
                id: art
                anchors.fill: parent
                source: Media.player?.trackArtUrl ?? ""
                fillMode: Image.PreserveAspectCrop
                sourceSize.width: 128
                sourceSize.height: 128
                asynchronous: true
                visible: false
            }

            Rectangle {
                id: corners
                anchors.fill: parent
                radius: media.radius
                visible: false
                layer.enabled: true
            }

            MultiEffect {
                anchors.fill: parent
                source: art
                autoPaddingEnabled: false
                visible: art.status === Image.Ready
                opacity: 0.35
                blurEnabled: true
                blur: 1
                blurMax: 48
                saturation: 0.2
                maskEnabled: true
                maskSource: corners
            }
        }

    }

    // ---------- calendar, and the events of the selected day ----------
    RowLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        spacing: 12

        HomeCard {
            Layout.fillWidth: true
            Layout.fillHeight: true
            padding: 12

            HubCalendar {
                id: calendar
                anchors.fill: parent
            }
        }

        HomeCard {
            Layout.fillHeight: true
            Layout.preferredWidth: 220

            // as tall as its events: the card is the column's
            HubEvents {
                anchors {
                    left: parent.left
                    right: parent.right
                    top: parent.top
                }
                day: calendar.selected
                today: calendar.today
            }
        }
    }

    Hint {
        text: "h l month • j k day • t today" + (Media.active ? " • p b n media" : "") + " • Tab pages • right-click a toggle for its page • Esc"
    }
}
