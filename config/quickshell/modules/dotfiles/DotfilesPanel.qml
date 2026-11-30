import qs.components.panel

// The dotfiles panel (SUPER + D).
DropdownPanel {
    name: "dotfiles"
    edge: "right"
    cardWidth: 560

    DotfilesView {}
}
