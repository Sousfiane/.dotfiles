import qs.config
import qs.services.session
import qs.components.panel
import qs.components.ui

// The power menu (SUPER + Escape): lock, suspend, log out, reboot, shut down, each with its letter.
DropdownPanel {
    name: "power"
    edge: "right"

    MenuView {
        icon: Icons.power
        title: "Power"
        hint: "j k select • Enter run • letter shortcut • Esc close"
        actions: Power.actions
        onPicked: action => Power.run(action)
    }
}
