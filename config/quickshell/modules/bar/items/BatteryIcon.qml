import qs.config
import qs.services.hardware
import qs.services.shell

// The battery in the bar, on a computer that has one: its charge, red when it's low; click for the hub's Power page.
BarButton {
    visible: Battery.present
    icon: Battery.icon
    glyphs: [...Icons.battery, ...Icons.batteryCharging]
    inkAlign: "left"                      // the battery stays put, the bolt comes beside it
    label: Battery.percent + "%"
    alert: Battery.low
    open: Panels.isShown("idle")

    onClicked: open ? Panels.hide("idle") : Hub.show("idle")
}
