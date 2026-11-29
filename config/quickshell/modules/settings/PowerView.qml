import QtQuick
import qs.config
import qs.services
import qs.components.ui

// The hub's Power page: when the screens go off, when the session locks, and keeping it awake.
OptionList {
    id: page
    icon: Icons.power
    title: "Power"
    subtitle: Toggles.keepAwake ? "Kept awake: neither happens" : "It also locks before sleeping"

    readonly property var times: [[60, "1 min"], [120, "2 min"], [300, "5 min"], [600, "10 min"], [900, "15 min"], [1800, "30 min"], [3600, "1 h"], [Idle.never, "Never"]]

    // the times to pick from, with one written by hand among them
    function choices(value) {
        const list = times.map(t => ({
                    label: t[1],
                    value: t[0]
                }));
        return list.some(o => o.value === value) ? list : [
            {
                label: Math.round(value / 60) + " min",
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
                    options: choices(Idle.screensOff)
                },
                {
                    key: "lockAfter",
                    label: "Lock after",
                    value: Idle.lockAfter,
                    options: choices(Idle.lockAfter)
                }
            ]
        },
        {
            title: "Now",
            rows: [
                {
                    key: "awake",
                    label: "Keep awake",
                    value: Toggles.keepAwake,
                    options: [
                        {
                            label: "Off",
                            value: false
                        },
                        {
                            label: "On",
                            value: true
                        }
                    ]
                }
            ]
        }
    ]

    onPicked: (key, value) => {
        if (key === "awake")
            Toggles.keepAwake = value;
        else
            Idle.set(key, value);
    }
}
