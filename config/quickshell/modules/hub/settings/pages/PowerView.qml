import QtQuick
import qs.config
import qs.services.hardware
import qs.services.session
import qs.components.ui
import qs.modules.battery

// The hub's Power page, as GNOME's and macOS's: the screen's brightness, when the screens go off, how long after them the
// session locks, when it suspends, and keeping it awake. With a battery, the times and the power profile are set for it
// and for the charger apart, and where the battery can, its charge is limited.
OptionList {
    icon: Icons.power
    title: "Power"
    subtitle: (Battery.present ? Battery.status + " • " : "") + idleState

    readonly property string idleState: Idle.keepAwake ? "Kept awake: none of it happens" : Idle.screensOffNow === Idle.never && Idle.lockDelay !== Idle.lockNever ? "Never locks by itself: the screens never go off" : "It also locks before sleeping"

    readonly property var screenTimes: [[60, "1 min"], [120, "2 min"], [300, "5 min"], [600, "10 min"], [900, "15 min"], [1800, "30 min"], [3600, "1 h"], [Idle.never, "Never"]]
    readonly property var lockTimes: [[0, "At once"], [30, "30 s"], [60, "1 min"], [300, "5 min"], [900, "15 min"], [Idle.lockNever, "Never"]]
    readonly property var suspendTimes: [[300, "5 min"], [900, "15 min"], [1800, "30 min"], [3600, "1 h"], [7200, "2 h"], [10800, "3 h"], [Idle.never, "Never"]]

    // the times to pick from, with one written by hand among them
    function choices(times, value) {
        const list = times.map(t => ({
                    label: t[1],
                    value: t[0]
                }));
        return list.some(o => o.value === value) ? list : [
            {
                label: value < 60 ? value + " s" : value < 3600 ? Math.round(value / 60) + " min" : Math.round(value / 360) / 10 + " h",
                value: value
            },
            ...list
        ];
    }

    Component.onCompleted: PowerRows.refresh()

    function screensRow(key) {
        return {
            key: key,
            label: "Screens off after",
            value: Idle[key],
            options: choices(screenTimes, Idle[key])
        };
    }

    function suspendRow(key) {
        return {
            key: key,
            label: "Suspend after",
            value: Idle[key],
            options: choices(suspendTimes, Idle[key])
        };
    }

    readonly property var lockRow: ({
            key: "lockDelay",
            label: Battery.present ? "Lock after screens" : "Lock after that",
            value: Idle.lockDelay,
            options: choices(lockTimes, Idle.lockDelay)
        })

    groups: [
        ...(Battery.present ? [
                {
                    title: "On battery",
                    rows: [PowerRows.profile("onBattery"), screensRow("screensOffBattery"), suspendRow("suspendAfterBattery")]
                },
                {
                    title: "Plugged in",
                    rows: [PowerRows.profile("onCharger"), screensRow("screensOff"), suspendRow("suspendAfter"), ...PowerRows.chargeLimit]
                }
            ] : [
                {
                    title: "When idle",
                    rows: [screensRow("screensOff"), lockRow, suspendRow("suspendAfter")]
                }
            ]),
        {
            title: Battery.present ? "Always" : "Now",
            rows: [...(Battery.present ? [lockRow] : []), ...PowerRows.brightness, ...PowerRows.awake]
        }
    ]

    onPicked: (key, value) => {
        if (!PowerRows.pick(key, value))
            Idle.set(key, value);
    }
}
