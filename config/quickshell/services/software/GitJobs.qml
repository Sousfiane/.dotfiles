import Quickshell
import Quickshell.Io
import QtQuick

// The git commands of the dotfiles panel (Dotfiles), run one after the other, and the SSH passphrase asked for when
// one needs it.
Scope {
    id: root

    required property string repo

    // the action being run ("push", "pull"...), "" when idle
    property string busy: ""
    // the last action's outcome, shown under the list
    property string message: ""
    property bool messageError: false

    // the last one is done
    signal idle

    // git commands run one after the other, so quick key presses never race each other.
    // Each job: { args, label, quiet, done }. `label` names it in the panel while it runs and in
    // the message after; quiet jobs only speak up when they fail, and not even then a fetch (no network). `done(ok, lines)` runs
    // after it, with what git said
    property var queue: []

    function run(args, label, quiet, done) {
        queue = queue.concat([
            {
                args: args,
                label: label ?? "",
                quiet: !!quiet,
                done: done ?? null,
                remote: ["pull", "push", "fetch"].includes(args[0])
            }
        ]);
        next();
    }

    function needsAuth(lines) {
        return lines.some(l => /Permission denied|Could not read from remote|passphrase|terminal prompts disabled|could not read (Username|Password)/i.test(l));
    }

    // ---------- SSH passphrase ----------

    // Until the SSH agent holds the key, a remote command that needs it fails. The panel then asks for the
    // passphrase and runs the command again with scripts/askpass.sh answering ssh's prompt. The passphrase
    // only lives in that one command's environment; the agent keeps the key for the session (AddKeysToAgent).
    property var authJob: null
    readonly property bool askingPass: authJob !== null
    readonly property string askpass: Quickshell.shellDir + "/scripts/askpass.sh"

    function submitPass(pass) {
        const j = authJob;
        authJob = null;
        if (!j || pass === "")
            return;
        queue = [Object.assign({}, j, {
                pass: pass
            })].concat(queue);
        next();
    }

    function cancelPass() {
        authJob = null;
        message = "";
    }

    function next() {
        if (job.running || queue.length === 0)
            return;
        job.current = queue[0];
        queue = queue.slice(1);
        if (!job.current.quiet)
            busy = job.current.label;
        job.environment = Object.assign({
            GIT_TERMINAL_PROMPT: "0",
            GIT_EDITOR: "true",
            GIT_LITERAL_PATHSPECS: "1",     // a file named "a[b]" or "*" is that file, not a pattern
            SSH_ASKPASS_REQUIRE: job.current.pass ? "force" : "never"
        }, job.current.pass ? {
            SSH_ASKPASS: root.askpass,
            QS_SSH_PASS: job.current.pass
        } : {});
        // the remote ones are given up after a while (0: never), as everything else waits for them: a network that's
        // gone can keep one for minutes
        const limit = !job.current.remote ? 0 : job.current.quiet ? 20 : 180;
        job.command = ["sh", "-c", "limit=$1; shift; timeout \"$limit\" git -C \"$0\" \"$@\" 2>&1; printf '\\n%s' \"$?\"", root.repo, String(limit), ...job.current.args];
        job.running = true;
    }

    function finished(output) {
        const lines = output.replace(/\s+$/, "").split("\n");
        const code = Number(lines.pop());
        const ok = code === 0;
        const j = job.current;
        const said = lines.filter(l => l.trim() !== "");

        if (!ok && j.remote && needsAuth(said)) {
            // the key needs its passphrase: ask for it in the panel. Background fetches just give up
            if (!j.quiet) {
                authJob = {
                    args: j.args,
                    label: j.label,
                    quiet: false,
                    done: j.done,
                    remote: true
                };
                message = j.pass ? "Wrong passphrase" : "";
                messageError = !!j.pass;
            }
        } else if (!ok && j.remote && j.quiet) {
            // the panel's own fetch: it tries again the next time it opens
        } else if (!ok) {
            // git puts the reason last ("fatal: ...", "error: ..."), after hints
            const reason = code === 124 && j.remote ? "no answer, given up" : said.filter(l => /^(fatal|error):/.test(l)).pop() ?? said.pop() ?? "exit code " + code;
            message = (j.label !== "" ? j.label + " failed: " : "") + reason.replace(/^(fatal|error):\s*/, "");
            messageError = true;
        } else if (!j.quiet && j.label !== "") {
            message = j.label + " done";
            messageError = false;
        }

        busy = "";
        // forget the passphrase as soon as its command is over
        job.current = null;
        job.environment = {};
        if (j.done)
            j.done(ok, said);
        if (queue.length === 0)
            idle();
        next();
    }

    Process {
        id: job

        property var current: null

        // set for each command in next(): no terminal to answer a prompt, so fail instead of hanging,
        // unless a passphrase was typed in the panel for this command

        stdout: StdioCollector {
            onStreamFinished: root.finished(text)
        }
    }
}
