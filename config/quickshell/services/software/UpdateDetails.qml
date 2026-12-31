import Quickshell
import Quickshell.Io
import QtQuick

// What a pending update is, for the updates panel (Updates): a repo package's fields, as pacman has them for the
// new version, or what changed in an AUR package's build files.
Scope {
    id: root

    // pacman's databases as checkupdates synced them: the system's don't know the new versions yet
    required property string db

    property var fields: []                 // a repo package's: [{ label, value }]
    property var lines: []                  // an AUR package's: the diff
    property bool failed: false
    readonly property bool loading: proc.running
    readonly property int maxLines: 3000

    readonly property var shown: ["Description", "URL", "Licenses", "Download Size", "Installed Size", "Build Date", "Packager", "Depends On", "Install Reason", "Required By"]

    function load(pkg) {
        fields = [];
        lines = [];
        failed = false;
        // one at a time: a newer request waits for the running one, whose output is then dropped
        proc.pending = pkg;
        proc.wanted = !!pkg;
        if (pkg && !proc.running)
            proc.start();
    }

    function parseFields(text) {
        const found = {};
        for (const line of text.split("\n")) {
            const m = line.match(/^(\S.*?)\s*: (.*)$/);
            if (m && m[2] !== "None" && !(m[1] in found))
                found[m[1]] = m[2].replace(/ {2,}/g, "  ");
        }
        return shown.filter(label => label in found).map(label => ({
                    label: label,
                    value: found[label]
                }));
    }

    function parseDiff(text) {
        // of each file's header, only its name
        const all = text.replace(/\n$/, "").split("\n");
        const out = [];
        let header = false;
        for (const line of all) {
            if (line.startsWith("diff --git ")) {
                header = true;
                out.push("@@ " + line.replace(/^.* b\//, "") + " @@");
            } else if (line.startsWith("@@") || line.startsWith("Binary")) {
                header = false;
                out.push(line);
            } else if (!header) {
                out.push(line);
            }
        }
        return out.length > maxLines ? out.slice(0, maxLines).concat(["… " + (out.length - maxLines) + " more lines"]) : out;
    }

    Process {
        id: proc

        property var current: null
        property var pending: null
        property bool wanted: false          // false once it's closed: what still runs is dropped

        function start() {
            current = pending;
            pending = null;
            // the new version's fields, then the installed one's, for what only that has (why it's there)
            command = current.aur ? [Quickshell.shellDir + "/scripts/aur-diff.sh", current.name, current.from] : ["sh", "-c", 'LC_ALL=C pacman -Si -b "$1" -- "$2"; LC_ALL=C pacman -Qi -- "$2"', "sh", root.db, current.name];
            running = true;
        }

        stdout: StdioCollector {
            onStreamFinished: {
                if (proc.pending || !proc.wanted)
                    return;
                if (proc.current.aur)
                    root.lines = text === "" ? [] : root.parseDiff(text);
                else
                    root.fields = root.parseFields(text);
            }
        }

        onExited: code => {
            if (pending)
                start();
            else if (wanted)
                root.failed = code !== 0;
        }
    }
}
