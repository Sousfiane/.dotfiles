import QtQuick
import qs.services.hardware
import qs.services.session
import qs.services.shell
import qs.components.ui

// The battery at a glance: its charge, the time left and the power drawn, then what is changed most: the power profile
// (the one for the battery or for the charger, whichever it's on), the brightness, keeping it awake and, where
// the battery can, the charge limit. The rest is on the hub's Power page, a click or s away.
OptionList {
    id: root

    icon: Battery.icon
    title: "Battery"
    subtitle: Battery.status + (Battery.watts >= 0.1 ? " • " + Battery.watts.toFixed(1) + " W" : "")
    labelWidth: 118
    hint: "j k setting • h l choice • s settings • Esc close"

    readonly property string source: Battery.onBattery ? "onBattery" : "onCharger"

    function openSettings() {
        Hub.show("idle");
    }

    Component.onCompleted: {
        Brightness.refresh();
        ChargeLimit.refresh();
    }

    Keys.onPressed: event => {
        if (event.key !== Qt.Key_S)
            return;
        openSettings();
        event.accepted = true;
    }

    headerActions: Pill {
        text: "Settings"
        onClicked: root.openSettings()
    }

    groups: [
        {
            title: Battery.onBattery ? "On battery" : "Plugged in",
            rows: [
                {
                    key: "profile",
                    label: "Power profile",
                    value: PowerMode[source],
                    options: PowerMode.choices
                }
            ]
        },
        {
            title: "Now",
            rows: [...(Brightness.present ? [
                    {
                        key: "brightness",
                        label: "Brightness",
                        value: Brightness.value,
                        slider: true
                    }
                ] : []),
                {
                    key: "awake",
                    label: "Keep awake",
                    value: Idle.keepAwake,
                    toggle: true
                },
                ...(ChargeLimit.present ? [
                    {
                        key: "chargeLimit",
                        label: "Limit charge",
                        value: ChargeLimit.enabled,
                        toggle: true
                    }
                ] : [])
            ]
        }
    ]

    onPicked: (key, value) => {
        if (key === "awake")
            Idle.keepAwake = value;
        else if (key === "brightness")
            Brightness.set(value);
        else if (key === "chargeLimit")
            ChargeLimit.set(value);
        else
            PowerMode.set(source, value);
    }
}
