pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick
import qs.config
import qs.services.shell
import qs.services.util

// The dotfiles repository: its status, and the few git actions the panel needs to replace lazygit
// (stage, discard, diff, commit, pull, push).
Singleton {
    id: root

    readonly property string repoPath: Config.dotfilesRepo

    // ---------- state ----------

    // one entry per changed path, in git's order:
    //   { path, orig, x, y, staged, unstaged, untracked }
    // x / y are git's index / worktree letters; `orig` is the old path of a rename
    property var files: []
    readonly property int count: files.length
    readonly property int stagedCount: files.filter(f => f.staged).length

    property string branch: ""
    property string upstream: ""
    property int ahead: 0
    property int behind: 0

    property bool failed: false

    // the action being run, the last one's outcome, and the one waiting for the SSH passphrase (GitJobs)
    readonly property alias busy: jobs.busy
    readonly property alias message: jobs.message
    readonly property alias messageError: jobs.messageError
    readonly property alias authJob: jobs.authJob
    readonly property alias askingPass: jobs.askingPass

    GitJobs {
        id: jobs
        repo: root.repoPath
        onIdle: root.refresh()
    }

    function submitPass(pass) {
        jobs.submitPass(pass);
    }

    function cancelPass() {
        jobs.cancelPass();
    }

    // the commit message being written, kept until a commit succeeds
    property string draft: ""

    // ---------- panel ----------

    readonly property bool open: Panels.isShown("dotfiles")      // its panel, or the hub's page

    function toggle() {
        Panels.toggle("dotfiles");
    }

    // opening the panel is when the numbers matter: look again, and ask the remote what's new
    onOpenChanged: {
        if (open) {
            refresh();
            fetch(true);
        }
    }

    // ---------- git status ----------

    function refresh() {
        statusProc.refresh();
    }

    // "## main...origin/main [ahead 1, behind 2]", "## No commits yet on main", "## HEAD (no branch)"
    function parseBranch(line) {
        const head = line.replace(/^## /, "");
        const m = head.match(/^(?:No commits yet on |Initial commit on )?(.+?)(?:\.\.\.(\S+))?(?: \[(.*)\])?$/);
        branch = m ? m[1] : head;
        upstream = m?.[2] ?? "";
        const info = m?.[3] ?? "";
        ahead = Number(info.match(/ahead (\d+)/)?.[1] ?? 0);
        behind = Number(info.match(/behind (\d+)/)?.[1] ?? 0);
    }

    function parseStatus(text) {
        // fields come NUL-separated (turned into newlines): "XY path", then the old path after a rename
        const fields = text.split("\n");
        const list = [];
        for (let i = 0; i < fields.length; i++) {
            const f = fields[i];
            if (f === "")
                continue;
            if (f.startsWith("## ")) {
                parseBranch(f);
                continue;
            }
            const x = f.charAt(0), y = f.charAt(1);
            const entry = {
                path: f.slice(3),
                orig: "",
                x: x,
                y: y,
                untracked: x === "?",
                staged: x !== " " && x !== "?" && x !== "!",
                unstaged: y !== " "
            };
            if (x === "R" || x === "C")
                entry.orig = fields[++i] ?? "";
            list.push(entry);
        }
        files = list;
    }

    PolledProcess {
        id: statusProc
        interval: 60 * 1000

        // no optional locks: a check every minute mustn't get in the way of a git command in a terminal
        command: ["bash", "-c", "set -o pipefail; git --no-optional-locks -C \"$0\" status --porcelain=v1 -z -b --untracked-files=all | tr '\\0' '\\n'", root.repoPath]
        running: true

        stdout: StdioCollector {
            onStreamFinished: root.parseStatus(text)
        }

        onExited: (code, status) => root.failed = code !== 0
    }

    // ---------- actions ----------

    function stage(f) {
        if (f)
            jobs.run(["add", "-A", "--", f.path]);
    }

    function unstage(f) {
        if (!f)
            return;
        const paths = f.orig !== "" ? [f.orig, f.path] : [f.path];
        jobs.run(["reset", "-q", "--", ...paths]);
    }

    // fully staged files get unstaged; anything with work left in the tree gets staged
    function toggleStage(f) {
        if (!f)
            return;
        if (f.staged && !f.unstaged)
            unstage(f);
        else
            stage(f);
    }

    // everything staged already: unstage all. Otherwise stage all
    function toggleStageAll() {
        if (count > 0 && files.every(f => f.staged && !f.unstaged))
            jobs.run(["reset", "-q"]);
        else
            jobs.run(["add", "-A"]);
    }

    // throws the file's changes away: back to HEAD, or deleted if git never knew it
    function discard(f) {
        if (!f)
            return;
        if (f.untracked)
            jobs.run(["clean", "-fq", "--", f.path], "Discard");
        else if (f.x === "A")
            jobs.run(["rm", "-fq", "--", f.path], "Discard");
        else if (f.orig !== "")
            jobs.run(["reset", "-q", "--", f.orig, f.path], "", true, () => {
                jobs.run(["checkout", "HEAD", "--", f.orig], "Discard");
                jobs.run(["clean", "-fq", "--", f.path], "", true);
            });
        else
            jobs.run(["checkout", "HEAD", "--", f.path], "Discard");
    }

    // commits what's staged
    function commit(msg) {
        const text = msg.trim();
        if (text === "") {
            jobs.message = "Write a commit message first";
            jobs.messageError = true;
            return;
        }
        if (stagedCount === 0) {
            jobs.message = "Nothing staged";
            jobs.messageError = true;
            return;
        }
        jobs.run(["commit", "-q", "-m", text], "Commit", false, ok => {
            if (ok)
                root.draft = "";
        });
    }

    function pull() {
        jobs.run(["pull", "--ff-only", "-q"], "Pull");
    }

    function push() {
        jobs.run(upstream === "" ? ["push", "-q", "-u", "origin", "HEAD"] : ["push", "-q"], "Push");
    }

    // quiet when the panel fetches on its own: no passphrase prompt, no error
    function fetch(quiet) {
        jobs.run(["fetch", "-q"], "Fetch", quiet ?? false);
    }

    // ---------- diff ----------

    readonly property alias diffLines: diff.lines
    readonly property alias diffLoading: diff.loading

    GitDiff {
        id: diff
        repo: root.repoPath
    }

    function loadDiff(f) {
        diff.load(f);
    }
}
