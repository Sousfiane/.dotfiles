import qs.config
import qs.services.shell
import qs.services.software

// The updates in the bar: number of pending packages, click for the panel.
BarButton {
    icon: Icons.update
    label: Updates.count > 0 ? String(Updates.count) : ""
    alert: Updates.failed
    open: Panels.isOpen("updates")

    onClicked: Updates.toggle()
}
