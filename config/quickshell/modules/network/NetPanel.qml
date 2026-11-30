import qs.components.panel

// The network panel (the bar's icon).
DropdownPanel {
    name: "network"
    edge: "right"
    cardWidth: 440

    NetView {}
}
