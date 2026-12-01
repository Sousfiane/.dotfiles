import Quickshell
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.components.ui

// big time with the date under it (hub header)
ColumnLayout {
    spacing: 0

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    Txt {
        text: Qt.formatDateTime(clock.date, "HH:mm")
        font.pixelSize: Theme.fontSize + 30
        font.bold: true
    }

    Txt {
        variant: "dim"
        font.pixelSize: Theme.fontSize + 1
        text: Qt.formatDateTime(clock.date, "dddd d MMMM")
    }
}
