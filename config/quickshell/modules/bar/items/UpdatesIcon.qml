import qs.config
import qs.services.shell
import qs.services.software

// The updates in the bar: number of pending packages, or how far the update is; click for the panel.
BarButton {
    icon: Icons.update
    label: Updates.updating ? Math.round(Updates.run.state.progress * 100) + "%" : Updates.count > 0 ? String(Updates.count) : ""
    alert: Updates.failed || !!Updates.run.state?.question
    open: Panels.isOpen("updates")

    onClicked: Updates.toggle()
}
