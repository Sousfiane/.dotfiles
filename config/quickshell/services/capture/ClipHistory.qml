pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick
import qs.config
import qs.services.shell

// The clipboard history from clipvault: listed, filtered and thumbnailed for the panel, an entry copied
// again on Enter.
Singleton {
    id: root

    readonly property bool open: Panels.isShown("clipboard")      // its panel, or in the hub
    property string query: ""
    property var items: []                       // everything parsed from clipvault

    // what the grid shows: the same objects, filtered, so its ScriptModel keeps the tiles still listed
    readonly property var entries: {
        const needle = query.toLowerCase().trim();
        return needle === "" ? items : items.filter(item => item.searchText.indexOf(needle) !== -1);
    }
    readonly property string cacheDir: (Quickshell.env("XDG_CACHE_HOME") || (Config.home + "/.cache")) + "/clipvault/thumbs"

    // start fresh and reload the history on every open
    function reset() {
        query = "";
        refresh();
    }

    onOpenChanged: if (open)
        reset()

    // the service is created lazily, so it can be created after the panel is already open
    Component.onCompleted: if (open)
        reset()

    function refresh() {
        historyProcess.running = false;
        historyProcess.running = true;
    }

    function copy(id) {
        if (!/^[0-9]+$/.test(id))
            return;
        // outside the unit: wl-copy holds the clipboard, and would lose it when the shell restarts
        Quickshell.execDetached(Config.app(["bash", "-c", "set -o pipefail; clipvault get \"$1\" | wl-copy", "clipboard-copy", id]));
        Panels.hide("clipboard");
    }

    function parse(output) {
        const parsed = [];
        for (const line of output.split(/\r?\n/)) {
            const match = line.match(/^([0-9]+)\s+(.*)$/);
            if (!match)
                continue;
            const clipId = match[1];
            const content = match[2];

            if (content.startsWith("<meta http-equiv="))
                continue;

            if (/^\[\[\s*binary/i.test(content)) {
                const extMatch = content.match(/\b(jpeg|jpg|png|bmp|webp|tiff|tif|gif)\b/i);
                if (!extMatch)
                    continue;
                const ext = extMatch[1].toLowerCase();
                parsed.push({
                    clipId: clipId,
                    kind: "image",
                    imageExt: ext,
                    preview: "Image • " + ext.toUpperCase(),
                    searchText: "image " + ext + " " + clipId
                });
                continue;
            }

            parsed.push({
                clipId: clipId,
                kind: "text",
                imageExt: "",
                preview: content.length > 240 ? content.substring(0, 240) + "…" : content,
                searchText: content.toLowerCase()
            });
        }
        items = parsed;
        prune(parsed.filter(item => item.kind === "image").map(item => item.clipId));
    }

    Process {
        id: historyProcess
        // as long as the previews kept here (clipvault cuts them at 100 characters otherwise)
        command: ["clipvault", "list", "--max-preview-width", "240"]
        stdout: StdioCollector {
            onStreamFinished: root.parse(this.text)
        }
    }

    // ---------- image thumbnails ----------

    // clipId -> "ready" | "failed". Reassigned on every change so tiles re-evaluate.
    property var thumbs: ({})

    // internal bookkeeping, mutated in place (nothing binds to these)
    property var requested: ({})
    property var queue: []
    readonly property int maxParallel: 3

    readonly property string thumbScript: Quickshell.shellDir + "/scripts/clip-thumbs.sh"

    function thumbPath(clipId, ext) {
        return cacheDir + "/" + clipId + ".thumb." + ext;
    }

    // tiles call this when they appear; each thumbnail is generated once
    function requestThumb(clipId, ext) {
        if (requested[clipId])
            return;
        requested[clipId] = true;
        queue.push({
            clipId: clipId,
            imageExt: ext
        });
        pump();
    }

    function finishThumb(job, ok) {
        thumbs = Object.assign({}, thumbs, {
            [job.clipId]: ok ? "ready" : "failed"
        });
    }

    // the previews of entries no longer in the history go, here and on disk
    function prune(ids) {
        const live = new Set(ids);
        // (no Object.fromEntries in QML)
        const kept = map => {
            const out = {};
            for (const id in map)
                if (live.has(id))
                    out[id] = map[id];
            return out;
        };
        requested = kept(requested);
        thumbs = kept(thumbs);
        Quickshell.execDetached([thumbScript, "prune", cacheDir, ...ids]);
    }

    // hand queued jobs to idle workers
    function pump() {
        for (let i = 0; i < workers.count && queue.length > 0; i++) {
            const w = workers.objectAt(i);
            if (w && w.job === null) {
                w.job = queue.shift();
                w.running = true;
            }
        }
    }

    Instantiator {
        id: workers
        model: root.maxParallel

        delegate: Process {
            property var job: null

            command: job ? [root.thumbScript, "make", root.cacheDir, job.clipId, job.imageExt] : ["true"]

            onExited: (exitCode, exitStatus) => {
                if (job)
                    root.finishThumb(job, exitCode === 0);
                job = null;
                root.pump();
            }
        }
    }
}
