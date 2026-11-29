import qs.components.panel

// The network panel (the bar's icon).
DropdownPanel {
    id: panel
    name: "network"
    edge: "right"
    cardWidth: 440

    NetView {}
}
