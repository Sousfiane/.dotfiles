import Quickshell
import Quickshell.Services.Notifications
import QtQuick
import qs.config

// One notification, as the toasts and the center show it. Created by Notifs, either from a live
// Notification (kept in sync with it while the app has it open) or from the saved history.
QtObject {
    id: notif

    required property int id              // ours: stable for its whole life, saved with it
    property Notification notification: null   // the live one, null once the app has closed it

    property string appName
    property string appIcon
    property string desktopEntry
    property string summary
    property string body
    property string image                 // file / icon url; raw images are swapped for a saved copy
    property int urgency: NotificationUrgency.Normal
    property real expireTimeout: -1       // ms; -1 = up to us, 0 = never
    property bool fleeting: false         // "transient": asked not to be kept in the history
    property real time: Date.now()        // when it came, ms since epoch

    // ---------- the toast ----------

    property bool popup: false
    property bool hovered: false          // a toast pauses while the pointer is on it

    readonly property bool critical: urgency === NotificationUrgency.Critical
    // the app's wish when it has one (0 = stay), else ours; critical ones stay until handled
    readonly property int timeout: critical ? 0 : expireTimeout >= 0 ? expireTimeout : urgency === NotificationUrgency.Low ? 3000 : 5000

    signal expired

    readonly property Timer timer: Timer {
        interval: notif.timeout
        running: notif.popup && notif.timeout > 0 && !notif.hovered
        onTriggered: notif.expired()
    }

    // ---------- what the cards show ----------

    readonly property string iconSource: appIcon === "" ? "" : Images.icon(appIcon, true)

    // the body as Text.StyledText: the markup notifications may use (b, i, u, links) is kept, images go (one would be
    // fetched from wherever it says), and anything else shows as it was written
    readonly property string styledBody: {
        const char = (all, code) => {
            const n = /^x/i.test(code) ? parseInt(code.slice(1), 16) : parseInt(code);
            return n > 0 && n <= 0x10ffff ? String.fromCodePoint(n) : all;
        };
        return body.replace(/&#(x[0-9a-f]+|\d+);/gi, char).replace(/&apos;/g, "'")
            .replace(/<img\b[^>]*>/gi, "")
            .replace(/&(?!(?:amp|lt|gt|quot|nbsp);)/g, "&amp;")
            .replace(/<(?!\/?[biu]>|br ?\/?>|a href="[^"<>]*">|\/a>)/gi, "&lt;")
            .replace(/\r?\n/g, "<br>");
    }

    readonly property string timeText: {
        const d = new Date(time);
        const today = new Date().toDateString() === d.toDateString();
        return Qt.formatDateTime(d, today ? "HH:mm" : "dd/MM HH:mm");
    }

    // ---------- following the live notification ----------

    function follow(n: Notification) {
        notification = n;
        appName = n.appName;
        appIcon = n.appIcon;
        desktopEntry = n.desktopEntry;
        summary = n.summary;
        body = n.body;
        urgency = n.urgency;
        expireTimeout = n.expireTimeout;
        fleeting = n.transient;
        setImage(n.image);
    }

    // the app may update it while it's open (a player changing track): keep the copy current
    readonly property Connections live: Connections {
        target: notif.notification

        function onAppNameChanged() {
            notif.appName = notif.notification.appName;
        }
        function onAppIconChanged() {
            notif.appIcon = notif.notification.appIcon;
        }
        function onSummaryChanged() {
            notif.summary = notif.notification.summary;
        }
        function onBodyChanged() {
            notif.body = notif.notification.body;
        }
        function onUrgencyChanged() {
            notif.urgency = notif.notification.urgency;
        }
        function onImageChanged() {
            notif.setImage(notif.notification.image);
        }
    }

    // ---------- raw images ----------

    // An image sent as raw data (image://qsimage/..., chat avatars and the like) only exists while the app
    // keeps its notification open. So it is loaded at once and copied to a file (ImageSaver), whatever is on screen
    // (toasts are off in Do Not Disturb).
    property string savedImage: ""        // our file, removed with the notification
    property string pendingImage: ""      // the raw one to save; shown meanwhile
    property int saves: 0                 // in the file's name: another image is another file, never the cached one
    property int tries: 0

    readonly property Image picture: Image {
        source: notif.pendingImage
        sourceSize.width: 128
        sourceSize.height: 128
        fillMode: Image.PreserveAspectCrop
        asynchronous: false
        cache: false
    }

    // the saver isn't ready as the shell starts, or just renewed: for 2 s
    readonly property Timer retry: Timer {
        interval: 100
        onTriggered: notif.saveImage()
    }

    function saveImage() {
        const path = `${Notifs.imageDir}/${time}-${id}-${saves}.png`;
        const saved = picture.status === Image.Ready && (Notifs.imageSaver?.save(picture, path) ?? false);
        if (!saved && picture.status === Image.Ready && ++tries < 20) {
            // still nothing drawn after 1 s: the saver's window has stopped drawing (it can, over a long session), a
            // new one will
            if (tries === 10)
                Notifs.renewImageSaver();
            retry.restart();
            return;
        }
        Notifs.dropImage(savedImage);     // the one before, if the app sent another
        savedImage = saved ? path : "";
        saves++;
        // not saved: the app's icon instead
        if (image === pendingImage)
            image = saved ? Images.fileUrl(path) : "";
        pendingImage = "";
    }

    function setImage(source: string) {
        if (source.startsWith("image://qsimage/")) {
            pendingImage = source;
            image = source;
            tries = 0;
            saveImage();
        } else if (source.startsWith("image://icon/")) {
            // what Quickshell makes of an image sent as a path or an icon's name. A path as a file: one that's
            // gone then fails to load, instead of drawing the placeholder of a missing icon
            const name = source.slice("image://icon/".length);
            if (name.startsWith("/")) {
                image = Images.icon(name, true);
            } else {
                image = "";
                appIcon = name;
            }
        } else {
            image = source;
        }
    }
}
