pragma Singleton
import Quickshell
import Quickshell.Services.UPower
import QtQuick
import qs.config

// The computer's own battery, from UPower (several count as one): for the bar, its panel, and the hub's Power page. A mouse's or
// headphones' isn't one (Bt).
Singleton {
    id: root

    readonly property var device: UPower.displayDevice
    readonly property bool present: device !== null && device.ready && device.isLaptopBattery && device.isPresent

    // running on it: the Power page has times and a profile of its own for then
    readonly property bool onBattery: present && UPower.onBattery

    readonly property int percent: present ? Math.round(device.percentage * 100) : 0
    // full, or held at a charge limit, it's still plugged in
    readonly property bool plugged: present && [UPowerDeviceState.Charging, UPowerDeviceState.FullyCharged, UPowerDeviceState.PendingCharge].includes(device.state)
    // what it gives, or takes while charging
    readonly property real watts: present ? Math.abs(device.changeRate) : 0
    readonly property int lowAt: 15
    readonly property int criticalAt: 5
    readonly property bool low: present && !plugged && percent <= lowAt

    readonly property string icon: (plugged ? Icons.batteryCharging : Icons.battery)[Math.max(0, Math.min(9, Math.round(percent / 10) - 1))]

    // "58%, 3 h 20 min left"
    readonly property string status: {
        if (!present)
            return "";
        if (device.state === UPowerDeviceState.Charging)
            return percent + "%, " + (device.timeToFull > 0 ? "full in " + duration(device.timeToFull) : "charging");
        if (plugged)
            return percent + "%, plugged in";
        return percent + "%" + (device.timeToEmpty > 0 ? ", " + duration(device.timeToEmpty) + " left" : "");
    }

    function duration(seconds) {
        const min = Math.max(1, Math.round(seconds / 60));
        const h = Math.floor(min / 60);
        return [h > 0 ? h + " h" : "", min % 60 > 0 ? min % 60 + " min" : ""].filter(s => s !== "").join(" ");
    }

    // ---------- running low: told once at each level, until it's charged again ----------

    readonly property int level: !low ? 0 : percent <= criticalAt ? 2 : 1
    readonly property bool charged: present && (plugged || percent > lowAt + 5)

    onLevelChanged: tell()
    onChargedChanged: if (charged)
        told.level = 0

    // kept when the shell reloads, which would tell it again
    PersistentProperties {
        id: told
        reloadableId: "batteryTold"
        property int level: 0
        property bool ready: false
        onLoaded: {
            ready = true;
            root.tell();
        }
    }

    function tell() {
        if (!told.ready || level <= told.level)
            return;
        told.level = level;
        // a critical one stays until it's dismissed, and shows in do not disturb
        Quickshell.execDetached(["notify-send", "-a", "Battery", "-i", "battery-caution", "-u", level === 2 ? "critical" : "normal", "--", level === 2 ? "Battery almost empty" : "Battery low", status]);
    }
}
