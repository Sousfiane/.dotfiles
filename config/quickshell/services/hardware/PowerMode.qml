pragma Singleton
import Quickshell
import Quickshell.Services.UPower
import QtQuick
import qs.services.util

// The power profile (power-profiles-daemon), one for the battery and one for the charger, set as it's plugged in or out:
// the hub's Power page and the battery's panel pick them. Changed elsewhere (powerprofilesctl), it stays until then. Left alone on a computer
// without a battery.
Singleton {
    id: root

    readonly property var names: ["power-saver", "balanced", "performance"]
    readonly property var profiles: [PowerProfile.PowerSaver, PowerProfile.Balanced, PowerProfile.Performance]
    readonly property bool hasPerformance: PowerProfiles.hasPerformanceProfile

    // to pick from (OptionRow)
    readonly property var choices: names.map((name, i) => ({
                label: ["Power saver", "Balanced", "Performance"][i],
                value: name
            })).filter(o => o.value !== "performance" || hasPerformance)

    property string onBattery: "power-saver"
    property string onCharger: "balanced"

    readonly property string wanted: Battery.onBattery ? onBattery : onCharger

    onWantedChanged: settle.restart()

    // a moment after a change: a plug can flicker, and at startup the daemon isn't there yet
    Timer {
        id: settle
        running: true
        interval: 1500
        onTriggered: {
            const profile = root.profiles[root.names.indexOf(root.wanted)];
            if (Battery.present && PowerProfiles.profile !== profile)
                PowerProfiles.profile = profile;
        }
    }

    Connections {
        target: Battery
        function onPresentChanged() {
            settle.restart();
        }
    }

    JsonFile {
        id: file
        path: Quickshell.statePath("power-mode.json")
    }

    Component.onCompleted: {
        const saved = file.load({}) ?? {};
        if (names.includes(saved.onBattery))
            onBattery = saved.onBattery;
        if (names.includes(saved.onCharger))
            onCharger = saved.onCharger;
    }

    function set(source, name) {
        root[source] = name;
        file.save({
            onBattery: onBattery,
            onCharger: onCharger
        });
    }
}
