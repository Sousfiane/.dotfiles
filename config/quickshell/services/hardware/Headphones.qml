pragma Singleton
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import QtQuick
import qs.services.util

// Pauses what's playing when the headphones are unplugged from the jack, so it doesn't go on from the speakers. For them
// the output stays the same and only its port changes. An output that goes away with them (Bluetooth, USB) is
// WirePlumber's to pause (its linking.pause-playback, on by default).
Singleton {
    id: root

    // the jacks with something in them, as "card port"
    property var plugged: []

    // read from the start: both take a moment to be known the first time they're asked for
    readonly property string output: Audio.sink?.name ?? ""
    readonly property var players: Mpris.players.values

    function pauseAll() {
        for (const p of players) {
            if (p.isPlaying && p.canPause)
                p.pause();
        }
    }

    // pactl's cards. One that's gone altogether isn't an unplugging
    function read(cards) {
        const now = [];
        let pulled = false;
        for (const card of cards) {
            for (const [name, port] of Object.entries(card.ports ?? {})) {
                if (!["Headphones", "Headset"].includes(port.type) || !card.name.startsWith("alsa_card."))
                    continue;
                const key = card.name + " " + name;
                if (port.availability === "available")
                    now.push(key);
                else if (plugged.includes(key) && playsOn(card.name))
                    pulled = true;
            }
        }
        plugged = now;
        if (pulled)
            pauseAll();
    }

    // the default output is that card's: headphones in a jack nothing plays to can go
    function playsOn(card) {
        return output.startsWith(card.replace("alsa_card.", "alsa_output.") + ".");
    }

    // a line per change; the cards' are the only ones that matter
    Process {
        id: events
        running: true
        command: ["pactl", "subscribe"]
        environment: ({
                LC_ALL: "C"
            })
        stdout: SplitParser {
            onRead: line => {
                if (line.includes(" on card "))
                    lister.refresh();
            }
        }
        onStarted: lister.refresh()
        onExited: again.restart()
    }

    // the sound server restarted
    Timer {
        id: again
        interval: 2000
        onTriggered: events.running = true
    }

    PolledProcess {
        id: lister
        command: ["pactl", "-f", "json", "list", "cards"]
        environment: ({
                LC_ALL: "C"
            })
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.read(JSON.parse(text));
                } catch (e) {
                    // the sound server is away: the next change tells
                }
            }
        }
    }
}
