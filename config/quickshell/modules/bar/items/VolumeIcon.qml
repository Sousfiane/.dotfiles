import qs.config
import qs.services.hardware
import qs.services.shell

// The volume in the bar: click for the mixer, right click to mute, scroll to change it.
BarButton {
    iconSize: Theme.fontSize + 1
    icon: Audio.icon
    glyphs: [Icons.volumeOff, Icons.volumeZero, Icons.volumeLow, Icons.volumeMedium, Icons.volumeHigh]
    inkAlign: "left"                      // the speaker stays put, only the waves grow
    open: Panels.isOpen("mixer")
    off: Audio.muted

    onClicked: Mixer.toggle()
    onRightClicked: Mixer.toggleMute(Audio.sink)
    onScrolled: delta => Mixer.adjust(Audio.sink, delta > 0 ? 0.05 : -0.05)
}
