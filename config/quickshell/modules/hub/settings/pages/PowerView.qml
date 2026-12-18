import QtQuick
import qs.config
import qs.services.hardware
import qs.services.session
import qs.components.ui

// The hub's Power page, as GNOME's and macOS's: when the screens go off, how long after them the session locks, when it
// suspends, and keeping it awake.
OptionList {
    icon: Icons.power
    title: "Power"
    subtitle: (Battery.present ? Battery.status + " • " : "") + idleState

    readonly property string idleState: Idle.keepAwake ? "Kept awake: none of it happens" : Idle.screensOff === Idle.never && Idle.lockDelay !== Idle.lockNever ? "Never locks by itself: the screens never go off" : "It also locks before sleeping"

    readonly property var screenTimes: [[60, "1 min"], [120, "2 min"], [300, "5 min"], [600, "10 min"], [900, "15 min"], [1800, "30 min"], [3600, "1 h"], [Idle.never, "Never"]]
    readonly property var lockTimes: [[0, "At once"], [30, "30 s"], [60, "1 min"], [300, "5 min"], [900, "15 min"], [Idle.lockNever, "Never"]]
    readonly property var suspendTimes: [[900, "15 min"], [1800, "30 min"], [3600, "1 h"], [7200, "2 h"], [10800, "3 h"], [Idle.never, "Never"]]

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

    groups: [
        {
            title: "When idle",
            rows: [
                {
                    key: "screensOff",
                    label: "Screens off after",
                    value: Idle.screensOff,
                    options: choices(screenTimes, Idle.screensOff)
                },
                {
                    key: "lockDelay",
                    label: "Lock after that",
                    value: Idle.lockDelay,
                    options: choices(lockTimes, Idle.lockDelay)
                },
                {
                    key: "suspendAfter",
                    label: "Suspend after",
                    value: Idle.suspendAfter,
                    options: choices(suspendTimes, Idle.suspendAfter)
                }
            ]
        },
        {
            title: "Now",
            rows: [
                {
                    key: "awake",
                    label: "Keep awake",
                    value: Idle.keepAwake,
                    toggle: true
                }
            ]
        }
    ]

    onPicked: (key, value) => {
        if (key === "awake")
            Idle.keepAwake = value;
        else
            Idle.set(key, value);
    }
}
