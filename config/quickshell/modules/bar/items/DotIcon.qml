import qs.config
import qs.services.shell
import qs.services.software

// The dotfiles repo in the bar: number of uncommitted changes, click for the panel.
BarButton {
    icon: Icons.git
    label: Dotfiles.count > 0 ? String(Dotfiles.count) : ""
    alert: Dotfiles.failed
    open: Panels.isOpen("dotfiles")

    onClicked: Dotfiles.toggle()
}
