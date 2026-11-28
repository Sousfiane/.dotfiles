import Quickshell
import qs.services

// One bar on every monitor.
Variants {
    model: Screens.real

    BarWindow {
        required property var modelData
        screen: modelData
    }
}
