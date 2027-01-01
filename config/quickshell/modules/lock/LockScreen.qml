import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Pam
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.components.ui
import qs.services.appearance
import qs.services.hardware
import qs.services.info
import qs.services.session
import qs.services.software
import qs.modules.weather

// Session lock: LockFace (the wallpaper blurred, the clock, the password field: the same as the login
// screen's), with the weather from the hub and, on a laptop, the battery.
// The password is shared by every screen, so typing works on whichever monitor has focus.
Scope {
    id: root

    property string password: ""
    property string message: ""                 // error shown under the field
    property string pamError: ""                // what else PAM said during this attempt (faillock: "account locked...")
    property bool unlocking: false              // fading out, the lock is released right after
    readonly property bool busy: pam.active

    signal failed                               // shakes the field

    function submit() {
        if (busy || password === "")
            return;
        message = "";
        pamError = "";
        pam.start();
    }

    // fresh weather and a clean field every time the screen locks
    Connections {
        target: Lock
        function onLockedChanged() {
            if (!Lock.locked)
                return;
            root.unlocking = false;
            root.password = "";
            root.message = "";
            Weather.refreshIfStale();
        }
    }

    PamContext {
        id: pam
        configDirectory: Quickshell.shellDir + "/config/pam"
        config: "password.conf"

        // the password prompt is answered; what PAM says besides replaces "Wrong password". faillock, while
        // the account is locked (the right password fails too), says it in two lines: "The account is locked
        // due to 3 failed logins." and "(9 minutes left to unlock)"
        onPamMessage: {
            if (responseRequired)
                respond(root.password);
            else
                root.pamError = (root.pamError + " " + message).trim();
        }

        onCompleted: result => {
            root.password = "";
            if (result === PamResult.Success) {
                root.unlocking = true;
                release.restart();
                return;
            }
            root.message = root.pamError || (result === PamResult.MaxTries ? "Too many attempts" : "Wrong password");
            root.failed();
        }

        onError: err => {
            root.password = "";
            root.message = "Authentication error: " + PamError.toString(err);
            root.failed();
        }
    }

    readonly property int fadeMs: Motion.slow

    Timer {
        id: release
        interval: root.fadeMs
        onTriggered: Lock.locked = false
    }

    WlSessionLock {
        id: sessionLock
        locked: Lock.locked

        WlSessionLockSurface {
            id: surface
            color: Theme.base

            // faded in, and a few frames for it to be on the screen (Lock.shown)
            readonly property string screenName: screen?.name ?? ""
            readonly property bool covered: sessionLock.secure && content.opacity === 1 && screenName !== ""
            onCoveredChanged: {
                if (covered)
                    settle.restart();
                else {
                    settle.stop();
                    Lock.setDrawn(screenName, false);
                }
            }
            Component.onDestruction: Lock?.setDrawn(screenName, false)

            Timer {
                id: settle
                interval: 100
                onTriggered: Lock.setDrawn(surface.screenName, true)
            }

            // the desktop as it was when locking: what the lockscreen fades in from and back out to
            Image {
                anchors.fill: parent
                source: surface.screen ? Images.fileUrl(Lock.shotPath(surface.screen.name)) : ""
                fillMode: Image.PreserveAspectCrop
                cache: false
                visible: content.opacity < 1      // fully covered once faded in: don't draw it every frame
            }

            LockFace {
                id: content
                anchors.fill: parent

                colors: Theme.colors
                font: Theme.font
                fontSize: Theme.fontSize
                radius: Theme.radiusLarge
                panelAlpha: Theme.alpha

                wallpaper: Wallpapers.currentUrl
                user: Quickshell.env("USER") ?? ""
                password: root.password
                busy: root.busy
                message: root.message
                leaving: root.unlocking

                onEdited: text => {
                    root.password = text;
                    root.message = "";
                }
                onSubmitted: root.submit()

                Connections {
                    target: root
                    function onFailed() {
                        content.shake();
                    }
                }

                // ---------- battery, top left: like the bar's, red when it's low ----------
                RowLayout {
                    anchors {
                        top: parent.top
                        left: parent.left
                        margins: 40
                    }
                    visible: Battery.present
                    spacing: 8

                    Txt {
                        text: Battery.icon
                        font.pixelSize: Theme.fontSize + 12
                        color: Battery.low ? Theme.colors.love : Theme.fg
                    }

                    Txt {
                        text: Battery.percent + "%"
                        font.pixelSize: Theme.fontSize + 6
                        font.bold: true
                        color: Battery.low ? Theme.colors.love : Theme.fg
                    }
                }

                // ---------- weather, top right like in the hub ----------
                WeatherBlock {
                    anchors {
                        top: parent.top
                        right: parent.right
                        margins: 40
                    }
                    iconSize: Theme.fontSize + 26
                    tempSize: Theme.fontSize + 20
                    descSize: Theme.fontSize + 2
                    smallSize: Theme.fontSize
                    descWidth: 260
                }

                // ---------- restart and shut down, bottom right like on the login screen ----------
                PowerButtons {
                    anchors {
                        right: parent.right
                        bottom: parent.bottom
                        margins: 32
                    }
                    enabled: !Updates.updating          // not in the middle of an update
                    confirm: true
                    colors: Theme.colors
                    font: Theme.font
                    fontSize: Theme.fontSize
                    panelAlpha: Theme.alpha
                    controlAlpha: Theme.surfaceAlpha
                }
            }
        }
    }
}
