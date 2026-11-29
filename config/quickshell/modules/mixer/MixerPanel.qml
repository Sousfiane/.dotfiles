import qs.components.panel

// The mixer's panel (SUPER + M).
DropdownPanel {
    id: panel
    name: "mixer"
    edge: "right"
    cardWidth: 560

    MixerView {}
}
