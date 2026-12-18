import QtQuick
import qs.config
import qs.services.hardware
import qs.components.ui

// The hub's Mouse & Keyboard page.
OptionList {
    icon: Icons.mouse
    title: "Mouse & Keyboard"
    subtitle: "The login screen keeps its own"

    Component.onCompleted: InputPrefs.refresh()

    // [value, label] pairs as choices, with the value in use among them
    function choices(key, list) {
        const v = InputPrefs.values[key];
        const out = list.map(o => ({
                    value: o[0],
                    label: o[1]
                }));
        if (v !== undefined && !out.some(o => o.value === v))
            out.push({
                value: v,
                label: String(v)
            });
        return out;
    }

    function row(key, label, list) {
        return {
            key: key,
            label: label,
            value: InputPrefs.values[key],
            options: choices(key, list)
        };
    }

    // the mouse's and the touchpad's: the same settings, each its own
    function pointer(title, prefix) {
        return {
            title: title,
            rows: [
                row(prefix + "sensitivity", "Pointer speed", [[-0.6, "Slowest"], [-0.3, "Slower"], [0, "Normal"], [0.3, "Faster"], [0.6, "Fastest"]]),
                row(prefix + "accel_profile", "Acceleration", [["flat", "Off"], ["adaptive", "On"]]),
                row(prefix + "scroll_factor", "Scroll speed", [[0.5, "Slower"], [1, "Normal"], [1.5, "Faster"], [2, "Fastest"]]),
                row(prefix + "natural_scroll", "Natural scrolling", [[false, "Off"], [true, "On"]])
            ]
        };
    }

    groups: [
        pointer("Mouse", ""),
        ...(InputPrefs.touchpad ? [pointer("Touchpad", "touchpad_")] : []),
        {
            title: "Keyboard",
            rows: [
                row("kb_layout", "Layout", [["fr", "French"], ["be", "Belgian"], ["ch", "Swiss"], ["us", "US"], ["gb", "UK"], ["de", "German"], ["es", "Spanish"]]),
                row("repeat_delay", "Repeat starts after", [[200, "0.2 s"], [300, "0.3 s"], [400, "0.4 s"], [600, "0.6 s"]]),
                row("repeat_rate", "Repeat rate", [[15, "15/s"], [25, "25/s"], [35, "35/s"], [50, "50/s"]])
            ]
        }
    ]

    onPicked: (key, value) => InputPrefs.set(key, value)
}
