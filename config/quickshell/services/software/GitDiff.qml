import Quickshell
import Quickshell.Io
import QtQuick

// A file's diff, for the dotfiles panel (Dotfiles).
Scope {
    id: root

    required property string repo
    property var lines: []
    readonly property bool loading: diffProc.running
    readonly property int maxLines: 3000

    // the file's changes against HEAD (staged and not), or its whole content when it's new
    function load(f) {
        lines = [];
        if (!f) {
            diffProc.pending = null;
            diffProc.wanted = false;
            return;
        }
        let args;
        if (f.untracked)
            args = ["diff", "--no-color", "--no-ext-diff", "--no-index", "--", "/dev/null", f.path];
        else if (f.orig !== "")
            args = ["diff", "--no-color", "--no-ext-diff", "-M", "HEAD", "--", f.orig, f.path];
        else
            args = ["diff", "--no-color", "--no-ext-diff", "HEAD", "--", f.path];
        // one diff at a time: a newer request waits for the running one, whose output is then dropped
        diffProc.wanted = true;
        diffProc.pending = ["git", "--literal-pathspecs", "-C", root.repo, ...args];
        if (!diffProc.running)
            diffProc.start();
    }

    Process {
        id: diffProc

        property var pending: null
        property bool wanted: false          // false once it's closed: what still runs is dropped

        function start() {
            command = pending;
            pending = null;
            running = true;
        }

        onExited: if (pending)
            start()

        stdout: StdioCollector {
            onStreamFinished: {
                if (diffProc.pending || !diffProc.wanted)
                    return;
                // the header lines say nothing the panel doesn't already show; start at the first hunk
                const all = text.replace(/\n$/, "").split("\n");
                const first = all.findIndex(l => l.startsWith("@@") || l.startsWith("Binary"));
                let shown = first >= 0 ? all.slice(first) : all.filter(l => l !== "");
                if (shown.length > root.maxLines)
                    shown = shown.slice(0, root.maxLines).concat(["… " + (shown.length - root.maxLines) + " more lines"]);
                root.lines = shown;
            }
        }
    }
}
