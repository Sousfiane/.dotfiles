pragma Singleton
import Quickshell
import QtQuick
import qs.services.hardware
import qs.services.session

// The settings (OptionList's rows) that the battery's panel and the hub's Power page both have, and changing them.
Singleton {
    // each a list, empty on a computer that can't: [...PowerRows.brightness, ...]
    readonly property var brightness: !Brightness.present ? [] : [
        {
            key: "brightness",
            label: "Brightness",
            value: Brightness.value,
            slider: true
        }
    ]

    readonly property var awake: [
        {
            key: "awake",
            label: "Keep awake",
            value: Idle.keepAwake,
            toggle: true
        }
    ]

    readonly property var chargeLimit: !ChargeLimit.present ? [] : [
        {
            key: "chargeLimit",
            label: "Limit charge",
            value: ChargeLimit.enabled,
            toggle: true
        }
    ]

    // the power profile for `source`: "onBattery" or "onCharger"
    function profile(source) {
        return {
            key: source,
            label: "Power profile",
            value: PowerMode[source],
            options: PowerMode.choices
        };
    }

    // what may have changed outside the shell, read again as a page opens
    function refresh() {
        Brightness.refresh();
        ChargeLimit.refresh();
    }

    // false for a row that isn't one of these
    function pick(key, value) {
        if (key === "awake")
            Idle.keepAwake = value;
        else if (key === "brightness")
            Brightness.set(value);
        else if (key === "chargeLimit")
            ChargeLimit.set(value);
        else if (key === "onBattery" || key === "onCharger")
            PowerMode.set(key, value);
        else
            return false;
        return true;
    }
}
