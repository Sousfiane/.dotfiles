import qs.services.hardware
import qs.components.panel

// The battery's panel (its icon in the bar), on a computer that has one.
DropdownPanel {
    name: "battery"
    edge: "right"
    ipc: Battery.present

    BatteryView {}
}
