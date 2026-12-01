import Quickshell
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services.shell
import qs.services.software
import qs.components.ui

// An update as it runs: how far it is, the steps, what it asks, each package (or yay's own words, with `l`), and
// how it went. It goes on with the panel closed.
ColumnLayout {
    id: root

    readonly property var run: Updates.run.state
    readonly property var pkgs: run?.pkgs ?? []
    readonly property string phase: run?.phase ?? ""
    readonly property bool finished: run?.finished ?? false
    readonly property int doneCount: pkgs.filter(p => p.state === "done").length
    readonly property int activeIndex: pkgs.findIndex(p => p.state === "installing" || p.state === "building" || p.state === "downloading")
    readonly property bool starting: phase === "auth" || phase === "sync"
    readonly property color tint: phase === "failed" ? Theme.urgent : phase === "done" ? Theme.foam : phase === "cancelled" ? Theme.dim : Theme.accent

    property bool logOpen: false
    readonly property string hint: ask.typing ? "Enter send • Esc back" : ask.kind === "yesno" ? "y yes • n no • l log" : finished ? "Enter done • l " + (logOpen ? "packages" : "log") + " • j k scroll" : "l " + (logOpen ? "packages" : "log") + " • j k scroll" + (run?.canCancel ? " • c cancel" : "") + " • Esc hide, it goes on"

    signal answered

    spacing: 14

    onPhaseChanged: if (phase === "failed")
        logOpen = true
    else if (phase === "auth")
        logOpen = false

    // elapsed time
    property real now: Date.now() / 1000
    Timer {
        interval: 1000
        repeat: true
        running: root.visible && !root.finished
        triggeredOnStart: true
        onTriggered: root.now = Date.now() / 1000
    }
    function clock(seconds) {
        const s = Math.max(0, Math.round(seconds));
        return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0");
    }

    function scroll(dy) {
        if (logOpen) {
            log.scrollBy(dy);
            log.following = log.atYEnd;
        } else {
            list.scrollBy(dy);
        }
    }

    // a key of the panel; true when it's used
    function key(event) {
        switch (event.key) {
        case Qt.Key_L:
            logOpen = !logOpen;
            return true;
        case Qt.Key_J:
        case Qt.Key_Down:
            scroll(60);
            return true;
        case Qt.Key_K:
        case Qt.Key_Up:
            scroll(-60);
            return true;
        case Qt.Key_C:
            if (run?.canCancel)
                Updates.run.cancel();
            return true;
        case Qt.Key_Y:
        case Qt.Key_N:
            if (ask.kind !== "yesno")
                return false;
            ask.send(event.key === Qt.Key_Y ? "y" : "n");
            return true;
        case Qt.Key_Return:
        case Qt.Key_Enter:
            if (finished)
                Updates.run.dismiss();
            else if (ask.typed)
                ask.take();
            return true;
        }
        return false;
    }

    // ---------- how far ----------
    RowLayout {
        Layout.fillWidth: true
        Layout.topMargin: 4
        spacing: 20

        ProgressRing {
            fraction: root.finished && root.phase !== "done" ? 1 : root.run?.progress ?? 0
            busy: root.starting && !root.finished && ask.question === null
            color: root.tint
            Behavior on color {
                CAnim {}
            }

            Txt {
                anchors.centerIn: parent
                readonly property bool mark: root.finished || root.starting
                text: root.phase === "done" ? Icons.check : root.finished ? Icons.cross : root.phase === "auth" ? Icons.lock : root.phase === "sync" ? Icons.update : Math.round((root.run?.progress ?? 0) * 100) + "%"
                color: mark ? root.tint : Theme.fg
                font.pixelSize: mark ? Theme.fontSize + 18 : Theme.fontSize + 8
                font.bold: !mark
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 4

            Txt {
                Layout.fillWidth: true
                variant: "title"
                text: root.phase === "done" ? "System updated" : root.run?.title ?? ""
                elide: Text.ElideRight
            }

            Txt {
                Layout.fillWidth: true
                variant: "dim"
                text: root.finished ? (root.run?.error || root.doneCount + " of " + Fmt.plural(root.pkgs.length, "package") + " updated") : root.run?.detail || " "
                color: root.phase === "failed" ? Theme.urgent : Theme.dim
                elide: Text.ElideRight
            }

            Txt {
                Layout.fillWidth: true
                variant: "small"
                text: [root.finished && !root.run?.error ? "" : root.doneCount + " of " + root.pkgs.length + " done", root.run?.speed ?? "", root.clock((root.finished ? root.run?.ended : root.now) - (root.run?.started ?? root.now))].filter(s => s !== "").join("  ·  ")
                elide: Text.ElideRight
            }
        }

        Pill {
            Layout.alignment: Qt.AlignTop
            visible: root.finished || (root.run?.canCancel ?? false)
            text: root.finished ? "Done" : "Cancel"
            primary: root.finished
            minWidth: 72
            onClicked: root.finished ? Updates.run.dismiss() : Updates.run.cancel()
        }
    }

    // ---------- the steps ----------
    RowLayout {
        id: steps
        Layout.fillWidth: true
        visible: !root.finished
        spacing: 6

        readonly property var all: [
            {
                label: "Prepare",
                phases: ["auth", "sync"]
            },
            {
                label: "Download",
                phases: ["download", "check"]
            },
            {
                label: "Install",
                phases: ["install", "hooks"]
            },
            {
                label: "Build",
                phases: ["build"],
                aur: true
            }
        ]
        // an update of AUR packages alone builds, then installs
        readonly property bool onlyAur: root.pkgs.length > 0 && root.pkgs.every(p => p.aur)
        readonly property var shown: {
            const has = all.filter(s => !s.aur || root.pkgs.some(p => p.aur));
            return onlyAur ? [has[0], has[1], has[3], has[2]] : has;
        }
        // the furthest yet: yay comes back to a step for each AUR package
        property int at: 0
        readonly property int now: shown.findIndex(s => s.phases.includes(root.phase))
        onNowChanged: at = now === 0 ? 0 : Math.max(at, now)

        Repeater {
            model: steps.shown

            delegate: ColumnLayout {
                id: step
                required property var modelData
                required property int index

                Layout.fillWidth: true
                Layout.preferredWidth: 1
                spacing: 5

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 3
                    radius: 2
                    color: step.index < steps.at ? Theme.foam : step.index === steps.at ? Theme.accent : Theme.surface
                    Behavior on color {
                        CAnim {}
                    }
                }

                Txt {
                    Layout.alignment: Qt.AlignHCenter
                    variant: "small"
                    text: step.modelData.label
                    color: step.index === steps.at ? Theme.accent : Theme.dim
                    font.bold: step.index === steps.at
                }
            }
        }
    }

    // ---------- what it asks ----------
    UpdatesAsk {
        id: ask
        Layout.fillWidth: true
        onAnswered: root.answered()
    }

    // ---------- what's left to do ----------
    Rectangle {
        Layout.fillWidth: true
        visible: root.finished && (root.run?.reboot ?? false)
        implicitHeight: 48
        radius: Theme.radiusLarge
        color: Theme.withAlpha(Theme.gold, 0.12)

        RowLayout {
            anchors {
                fill: parent
                leftMargin: 14
                rightMargin: 14
            }
            spacing: 10

            Txt {
                text: Icons.reboot
                color: Theme.gold
                font.pixelSize: Theme.fontSize + 4
            }

            Txt {
                Layout.fillWidth: true
                variant: "row"
                text: "A reboot finishes this update"
                elide: Text.ElideRight
            }

            Pill {
                text: "Power menu"
                onClicked: Panels.show("power")
            }
        }
    }

    Repeater {
        model: root.run?.notices ?? []

        delegate: RowLayout {
            id: notice
            required property string modelData

            Layout.fillWidth: true
            spacing: 10

            Txt {
                text: Icons.alert
                color: Theme.gold
            }

            Txt {
                Layout.fillWidth: true
                variant: "small"
                text: notice.modelData
                wrapMode: Text.WrapAnywhere
            }
        }
    }

    // ---------- the packages ----------
    ScrollList {
        id: list
        fill: true
        visible: !root.logOpen
        maxHeight: 380
        // keyed by name: a package's progress only touches its row
        model: ScriptModel {
            values: root.pkgs.map(p => p.name)
        }
        // the one at work stays in view
        currentIndex: root.activeIndex
        highlightFollowsCurrentItem: false
        onCurrentIndexChanged: if (currentIndex >= 0)
            positionViewAtIndex(currentIndex, ListView.Contain)

        delegate: UpdatesRunRow {}
    }

    // ---------- yay's own words ----------
    Rectangle {
        Layout.fillWidth: true
        Layout.fillHeight: true
        visible: root.logOpen
        implicitHeight: 380
        radius: Theme.radiusLarge
        color: Theme.withAlpha(Theme.overlay, 0.35)

        ScrollList {
            id: log
            anchors {
                fill: parent
                margins: 10
            }
            spacing: 0
            model: Updates.run.log

            // follows the end, unless it was scrolled up
            property bool following: true
            onMovementEnded: following = atYEnd
            onCountChanged: if (following)
                Qt.callLater(positionViewAtEnd)
            onVisibleChanged: if (visible) {
                following = true;
                Qt.callLater(positionViewAtEnd);
            }

            delegate: Txt {
                required property string line

                width: ListView.view.rowWidth
                variant: "small"
                font.family: Theme.fonts.mono
                wrapMode: Text.WrapAnywhere
                text: line
                color: /^(error:|==> ERROR)/.test(line) ? Theme.urgent : /^(warning:|==> WARNING)/.test(line) ? Theme.gold : /^(::|==>)/.test(line) ? Theme.fg : Theme.dim
            }
        }
    }
}
