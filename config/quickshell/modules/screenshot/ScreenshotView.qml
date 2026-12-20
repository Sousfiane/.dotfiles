import qs.config
import qs.services.capture
import qs.components.ui

// The screenshot menu (SUPER + S): region, window or a whole monitor (by name), each with its letter or number.
// Shown in its own panel and in the hub.
MenuView {
    icon: Icons.screenshot
    title: "Screenshot"
    subtitle: "Copied to the clipboard"
    hint: "j k select • Enter or letter capture • Esc close"
    actions: Screenshot.all
    rowHeight: 40
    onPicked: mode => Screenshot.take(mode)
}
