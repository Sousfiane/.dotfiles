import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services.hardware
import qs.services.info
import qs.services.notifications
import qs.services.session
import qs.services.shell
import qs.components.ui
import qs.modules.pickers
import qs.modules.weather

// The hub's Home, one column: the day, what's playing, the toggles, the calendar and its events, then the tools
// and the settings. HubPanel keeps it while something else shows (hidden, not removed), so the calendar keeps its
// month and day.
ColumnLayout {
    id: root
    spacing: 12

    // a tool, or a page of the settings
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

    // ---------- time and date, weather next to them ----------
    RowLayout {
        Layout.fillWidth: true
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
            Layout.fillWidth: false             // nested layouts fill by default: stay against the right edge
            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
        }
    }

    Divider {}

    // ---------- now playing (only while a player has a track) ----------
    NowPlaying {
        Layout.fillWidth: true
    }

    Divider {
        visible: Media.active
    }

    // ---------- quick toggles ----------
    RowLayout {
        Layout.fillWidth: true
        spacing: 6

        QuickToggle {
            icon: Net.wifiOn ? Icons.wifi4 : Icons.wifiOff
            label: "Wi-Fi"
            active: Net.wifiOn && Net.wifiDevice !== null
            available: Net.wifiDevice !== null
            onClicked: Net.toggleWifi()
            onDetail: root.picked("network")
        }

        QuickToggle {
            icon: Bt.connected ? Icons.bluetoothConnected : Bt.powered ? Icons.bluetooth : Icons.bluetoothOff
            label: "Bluetooth"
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

        QuickToggle {
            icon: Tv.on ? Icons.tv : Icons.tvOff
            label: "TV"
            active: Tv.on
            onClicked: Tv.toggle()
            onDetail: root.picked("displays")
        }
    }

    Divider {}

    // ---------- calendar ----------
    HubCalendar {
        id: calendar
        Layout.fillWidth: true
    }

    Divider {}

    // ---------- events of the selected day ----------
    HubEvents {
        Layout.fillWidth: true
        day: calendar.selected
        today: calendar.today
    }

    Divider {}

    // ---------- the tools, and the settings ----------
    RowLayout {
        Layout.fillWidth: true
        spacing: 6

        Repeater {
            model: Pickers.all.filter(p => Hub.tools.includes(p.id))

            delegate: IconPill {
                required property var modelData

                icon: modelData.icon
                onClicked: root.picked(modelData.id)
            }
        }

        Item {
            Layout.fillWidth: true
        }

        Pill {
            text: "Settings…"
            implicitHeight: 28
            fontSize: Theme.fontSize - 1
            onClicked: root.picked(Hub.lastPage)
        }
    }

    Hint {
        text: "h l month • j k day • t today" + (Media.active ? " • p b n media" : "") + " • a c s tools • , settings • right-click a toggle for its page • Esc"
    }
}
