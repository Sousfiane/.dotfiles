import Quickshell
import Quickshell.Io
import QtQuick

// An update as it runs, for the updates panel (Updates): scripts/update-run.py runs yay in a unit of its own and
// tells its state over a socket. The shell only watches: reloaded or restarted, it finds the update again.
Scope {
    id: root

    // what update-run.py says: { phase, title, detail, speed, progress, pkgs, question, error, notices, started,
    // ended, finished, canCancel, reboot }; null when there's none
    property var state: null
    readonly property bool running: state !== null && !state.finished
    readonly property alias log: lines
    readonly property int logKept: 1500
    readonly property string path: Quickshell.env("XDG_RUNTIME_DIR") + "/quickshell-update.sock"

    signal finished
    signal asked                            // a question came up

    // pkgs: [{ name, from, to, aur }]
    function start(pkgs, command) {
        if (state !== null)
            return;
        lines.clear();
        const list = pkgs.map(p => ({
                    name: p.name,
                    from: p.from,
                    to: p.to,
                    aur: p.aur
                }));
        state = {
            phase: "auth",
            title: "Starting",
            detail: "",
            speed: "",
            progress: 0,
            pkgs: list.map(p => Object.assign({
                    state: "queued",
                    pct: 0
                }, p)),
            question: null,
            error: "",
            notices: [],
            started: Date.now() / 1000,
            ended: 0,
            finished: false,
            canCancel: false,
            reboot: false
        };
        // only the helper is told to stop when the session ends: it waits for pacman
        runner.command = ["systemd-run", "--user", "--quiet", "--collect", "--unit=quickshell-update", "--description=System update", "--service-type=exec", "--property=KillMode=mixed", "--property=TimeoutStopSec=10min", "--", Quickshell.shellDir + "/scripts/update-run.py", path, JSON.stringify(list), ...command];
        runner.running = true;
    }

    function answer(text) {
        const q = state?.question;
        if (!q)
            return;
        tell({
            do: "answer",
            id: q.id,
            text: text
        });
        state = Object.assign({}, state, {
            question: null
        });
    }

    function cancel() {
        tell({
            do: "cancel"
        });
    }

    // the result was seen
    function dismiss() {
        if (!state?.finished)
            return;
        tell({
            do: "dismiss"
        });
        // closed from here: the helper leaving first would be logged as a socket error
        socket.connected = false;
        state = null;
        lines.clear();
    }

    function tell(message) {
        if (!socket.connected)
            return;
        socket.write(JSON.stringify(message) + "\n");
        socket.flush();
    }

    function fail(error) {
        state = Object.assign({}, state, {
            phase: "failed",
            title: "Something went wrong",
            detail: "",
            error: error,
            question: null,
            ended: Date.now() / 1000,
            finished: true
        });
        finished();
    }

    function told(message) {
        if (message.log) {
            if (message.fresh)
                lines.clear();
            for (const line of message.log)
                lines.append({
                    line: line
                });
            if (lines.count > logKept)
                lines.remove(0, lines.count - logKept);
        }
        if (message.state) {
            const before = state;
            state = message.state;
            if (state.question && state.question.id !== before?.question?.id)
                asked();
            if (state.finished && !(before?.finished ?? false))
                finished();
        }
    }

    ListModel {
        id: lines
    }

    Process {
        id: runner
        stderr: StdioCollector {
            id: runnerError
        }
        onExited: code => {
            if (code !== 0)
                root.fail(runnerError.text.trim() || "The update couldn't be started");
            else
                finder.look(10);
        }
    }

    // the socket is there once the helper listens; at startup, when an update is running already
    Process {
        id: finder

        function look(seconds) {
            command = ["sh", "-c", 'for i in $(seq "$2"); do [ -S "$1" ] && exit 0; sleep 0.1; done; exit 1', "sh", root.path, String(Math.max(1, seconds * 10))];
            running = true;
        }

        Component.onCompleted: look(0)
        onExited: code => {
            if (code === 0)
                socket.connected = true;
            else if (root.running)
                root.fail("The update couldn't be started");
        }
    }

    Socket {
        id: socket
        path: root.path
        parser: SplitParser {
            onRead: line => {
                let message;
                try {
                    message = JSON.parse(line);
                } catch (e) {
                    return;
                }
                root.told(message);
            }
        }
        onConnectionStateChanged: {
            if (!connected && root.running)
                root.fail("The update can't be followed any more: see /var/log/pacman.log");
        }
    }
}
