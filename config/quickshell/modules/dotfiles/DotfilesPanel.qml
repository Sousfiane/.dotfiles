import qs.components.panel

// The dotfiles panel (SUPER + D).
DropdownPanel {
    id: panel
    name: "dotfiles"
    edge: "right"
    cardWidth: 560

    DotfilesView {}
}
