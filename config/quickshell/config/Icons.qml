pragma Singleton
import Quickshell
import QtQuick

// Every glyph the shell draws, by name, from the Nerd Font (the theme's ui font).
Singleton {
    function glyph(cp) {
        return String.fromCodePoint(cp);
    }

    // system
    readonly property string power: glyph(0xF0425)
    readonly property string lock: glyph(0xF033E)
    readonly property string suspend: glyph(0xF0904)
    readonly property string logout: glyph(0xF0343)
    readonly property string reboot: glyph(0xF0709)
    readonly property string shutdown: power

    // battery: 10% to 100%, by tens
    readonly property var battery: [0xF007A, 0xF007B, 0xF007C, 0xF007D, 0xF007E, 0xF007F, 0xF0080, 0xF0081, 0xF0082, 0xF0079].map(glyph)
    readonly property var batteryCharging: [0xF089C, 0xF0086, 0xF0087, 0xF0088, 0xF089D, 0xF0089, 0xF089E, 0xF008A, 0xF008B, 0xF0085].map(glyph)

    readonly property string brightness: glyph(0xF00E0)    // md-brightness_7

    // bluetooth
    readonly property string bluetooth: glyph(0xF00AF)
    readonly property string bluetoothConnected: glyph(0xF00B1)
    readonly property string bluetoothOff: glyph(0xF00B2)

    // audio
    readonly property string volumeHigh: glyph(0xF028)     // fa-volume_up, 3 waves
    readonly property string volumeMedium: glyph(0xEFCF)   // fa-volume, 2 waves
    readonly property string volumeLow: glyph(0xF027)      // fa-volume_low, 1 wave
    readonly property string volumeZero: glyph(0xF026)     // fa-volume_off, no waves
    readonly property string volumeOff: glyph(0xEEE8)      // fa-volume_xmark, muted
    readonly property string mic: glyph(0xF036C)
    readonly property string micOff: glyph(0xF036D)
    readonly property string speaker: glyph(0xF04C3)
    readonly property string chip: glyph(0xF061A)

    // bar and hub
    readonly property string update: glyph(0xF06B0)
    readonly property string git: glyph(0xF02A2)
    readonly property string bell: glyph(0xF009C)
    readonly property string bellRing: glyph(0xF009D)
    readonly property string bellOff: glyph(0xF009B)
    readonly property string home: glyph(0xF02DC)
    readonly property string apps: glyph(0xF003B)
    readonly property string wallpaper: glyph(0xF02E9)
    readonly property string clipboard: glyph(0xF0147)
    readonly property string screenshot: glyph(0xF0100)
    readonly property string share: glyph(0xF1483)         // md-monitor_share, the screen sharing picker
    readonly property string palette: glyph(0xF03D8)
    readonly property string packageInstall: glyph(0xF19D8)  // md-package_variant_plus
    readonly property string packageRemove: glyph(0xF19D7)   // md-package_variant_minus
    readonly property string check: glyph(0xF012C)
    readonly property string alert: glyph(0xF0026)         // md-alert
    readonly property string cross: glyph(0xF0156)         // md-close
    readonly property string dismiss: "×"                  // the small × that closes or forgets a row
    readonly property string keyboard: glyph(0xF030C)      // md-keyboard
    readonly property string mouse: glyph(0xF037D)         // md-mouse
    readonly property string defaultApps: glyph(0xF0614)   // md-application
    readonly property string windowRules: glyph(0xF05B2)   // md-window_restore
    readonly property string plugin: glyph(0xF0431)        // md-puzzle

    // the hub's own tabs
    readonly property string system: glyph(0xF029A)        // md-gauge
    readonly property string about: glyph(0xF02FD)         // md-information_outline

    // quick toggles (hub)
    readonly property string keepAwake: glyph(0xF0176)     // md-coffee

    // launcher modes
    readonly property string calculator: glyph(0xF00EC)    // md-calculator
    readonly property string emoji: glyph(0xF01F5)         // md-emoticon_outline
    readonly property string terminal: glyph(0xF018D)      // md-console
    readonly property string web: glyph(0xF059F)           // md-web

    // files (the launcher's "/")
    readonly property string folder: glyph(0xF024B)        // md-folder
    readonly property string file: glyph(0xF0214)          // md-file
    readonly property string fileImage: glyph(0xF021F)     // md-file_image
    readonly property string fileVideo: glyph(0xF022B)     // md-file_video
    readonly property string fileMusic: glyph(0xF0223)     // md-file_music
    readonly property string filePdf: glyph(0xF0226)       // md-file_pdf_box
    readonly property string fileDocument: glyph(0xF0219)  // md-file_document

    // media
    readonly property string music: glyph(0xF075A)
    readonly property string play: glyph(0xF040A)
    readonly property string pause: glyph(0xF03E4)
    readonly property string next: glyph(0xF04AD)
    readonly property string previous: glyph(0xF04AE)

    // weather
    readonly property string weatherSunny: glyph(0xF0599)
    readonly property string weatherNight: glyph(0xF0594)
    readonly property string weatherPartly: glyph(0xF0595)
    readonly property string weatherNightPartly: glyph(0xF0F31)
    readonly property string weatherCloudy: glyph(0xF0590)
    readonly property string weatherFog: glyph(0xF0591)
    readonly property string weatherRain: glyph(0xF0597)
    readonly property string weatherPouring: glyph(0xF0596)
    readonly property string weatherSleet: glyph(0xF067F)
    readonly property string weatherSnow: glyph(0xF0598)
    readonly property string weatherSnowHeavy: glyph(0xF0F36)
    readonly property string weatherThunderRain: glyph(0xF067E)

    // screenshot modes
    readonly property string shotRegion: glyph(0xF019E)
    readonly property string shotWindow: glyph(0xF0614)
    readonly property string shotMonitor: glyph(0xF0379)
    readonly property string shotActiveWindow: glyph(0xF08C6)
    readonly property string shotActiveMonitor: glyph(0xF1265)

    // network
    readonly property string wifi1: glyph(0xF091F)
    readonly property string wifi2: glyph(0xF0922)
    readonly property string wifi3: glyph(0xF0925)
    readonly property string wifi4: glyph(0xF0928)
    readonly property string wifiOff: glyph(0xF05AA)
    readonly property string ethernet: glyph(0xF0200)
    readonly property string ethernetOff: glyph(0xF0202)

    // tray
    readonly property string pin: glyph(0xF0403)             // md-pin, in the dock
    readonly property string dots: glyph(0xF01D8)            // md-dots_horizontal, the drawer
    readonly property string chevronLeft: glyph(0xF0141)
    readonly property string chevronRight: glyph(0xF0142)
    readonly property string checkboxOn: glyph(0xF0132)
    readonly property string checkboxOff: glyph(0xF0131)
    readonly property string radioOn: glyph(0xF043E)
    readonly property string radioOff: glyph(0xF043D)
}
