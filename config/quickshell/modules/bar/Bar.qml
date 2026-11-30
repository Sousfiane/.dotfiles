import Quickshell
import qs.services.shell

// One bar on every monitor.
Variants {
    model: Screens.real

    BarWindow {
        required property var modelData
        screen: modelData
    }
}
