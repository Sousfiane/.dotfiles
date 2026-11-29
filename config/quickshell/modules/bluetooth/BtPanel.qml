import qs.components.panel

// The Bluetooth panel (the bar's icon).
DropdownPanel {
    id: panel
    name: "bluetooth"
    edge: "right"
    cardWidth: 460

    BtView {}
}
