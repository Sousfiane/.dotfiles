pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick
import qs.services.hardware
import qs.services.shell
import qs.services.util

// pending updates: the official repos (checkupdates) and the AUR (yay). The panel says which are installed, and
// what each one changes; yay installs them, out of sight (UpdateRun), followed and answered in the panel
Singleton {
    id: root

    // [{ name, from, to, aur, repo, description, size }], repos first; size is the download's, in bytes
    property var packages: []
    readonly property int count: packages.length
    // what the bar and the hub's badge count: the packages, and Hyprland's plugins when they need rebuilding (Plugins)
    readonly property int pending: count + (Plugins.stale ? 1 : 0)
    readonly property int aurCount: packages.filter(p => p.aur).length
    property bool failed: false
    readonly property bool checking: proc.running
    readonly property bool updating: run.running

    // ---------- panel ----------

    readonly property bool open: Panels.isShown("updates")       // its panel, or the hub's page

    function toggle() {
        Panels.toggle("updates");
    }

    // ---------- holding back ----------

    // the packages left out of the next update, by name: until the shell restarts
    property var held: ({})
    readonly property var picked: packages.filter(p => !held[p.name])
    readonly property int heldCount: count - picked.length
    readonly property real downloadSize: picked.reduce((sum, p) => sum + p.size, 0)
    // some of the repos' packages without the others: what Arch calls a partial upgrade
    readonly property bool partial: picked.some(p => !p.aur) && packages.some(p => !p.aur && held[p.name])

    function toggleHeld(pkg) {
        if (pkg)
            held = Object.assign({}, held, {
                [pkg.name]: !held[pkg.name]
            });
    }

    // nothing held: hold all. Otherwise hold none
    function toggleHeldAll() {
        const all = {};
        if (heldCount === 0)
            packages.forEach(p => all[p.name] = true);
        held = all;
    }

    // ---------- updating ----------

    // what yay is asked for. Without any of the repos' packages their databases aren't synced either (no -y): what's
    // installed next would come from newer ones than the system's
    function command() {
        const out = packages.filter(p => held[p.name]).map(p => p.name);
        const op = picked.every(p => p.aur) ? "-Sua" : "-Syu";
        // yay's menus: which to leave out is answered already, and the diffs' (update-run.py) is where it says what it
        // builds. The password stays good until the end
        return ["yay", op, "--color", "never", "--sudoloop", "--answerupgrade", "None", "--answerclean", "None", "--noanswerdiff", "--diffmenu", ...(out.length > 0 ? ["--ignore", out.join(",")] : [])];
    }

    readonly property alias run: run

    function runUpdate() {
        if (picked.length > 0)
            run.start(picked, command());
    }

    UpdateRun {
        id: run

        onFinished: {
            root.refresh();
            const s = run.state;
            const done = s.pkgs.filter(p => p.state === "done").length;
            root.notify(s.phase === "done" ? "System updated" : s.phase === "cancelled" ? "Update cancelled" : "Update failed", s.error || done + (done === 1 ? " package" : " packages") + " updated");
        }
        onAsked: root.notify("The update needs an answer", run.state.question.text)
    }

    // when the panel isn't there to show it
    function notify(title, text) {
        if (!open)
            Quickshell.execDetached(["notify-send", "-a", "Updates", "-i", "system-software-update", "--", title, text]);
    }

    // ---------- one package ----------

    readonly property alias detailFields: details.fields
    readonly property alias detailLines: details.lines
    readonly property alias detailsLoading: details.loading
    readonly property alias detailsFailed: details.failed

    UpdateDetails {
        id: details
        db: root.db
    }

    function loadDetails(pkg) {
        details.load(pkg);
    }

    // ---------- checking ----------

    // where checkupdates syncs its own databases
    readonly property string db: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/quickshell-checkup-db"

    function refresh() {
        proc.refresh();
    }

    // "name old -> new" (yay adds the package's age after it, or that pacman.conf ignores it)
    function parse(lines, aur, info) {
        return lines.filter(l => l.trim() !== "" && !l.includes("[ignored")).map(l => {
            const p = l.trim().split(/\s+/);
            return {
                name: p[0],
                from: p[1],
                to: p[3],
                aur: aur,
                repo: aur ? "aur" : info[p[0]]?.repo ?? "",
                description: info[p[0]]?.description ?? "",
                size: info[p[0]]?.size ?? 0
            };
        });
    }

    // pacman's blocks of "Field : value", by the package's name
    function parseInfo(text) {
        const units = ["B", "KiB", "MiB", "GiB"];
        const out = {};
        for (const block of text.split("\n\n")) {
            const field = name => block.match(new RegExp("^" + name + " *: (.*)$", "m"))?.[1] ?? "";
            const name = field("Name");
            if (name === "" || name in out)
                continue;
            const [amount, unit] = field("Download Size").split(" ");
            out[name] = {
                repo: field("Repository"),
                description: field("Description"),
                size: Math.max(0, (Number(amount) || 0) * Math.pow(1024, units.indexOf(unit)))
            };
        }
        return out;
    }

    PolledProcess {
        id: proc
        // checkupdates' status is the one that counts (2 = nothing to update, which is fine); the AUR part
        // comes after a marker line, and an AUR query that fails just leaves it empty. Either is given up when the
        // network doesn't answer: one that never ended would be the last check. Then what pacman knows of them,
        // the new versions (repos) or the installed ones (AUR)
        command: ["sh", "-c", `
            export CHECKUPDATES_DB="$1" LC_ALL=C
            repo=$(timeout 120 checkupdates); status=$?
            aur=$(timeout 60 yay -Qua 2>/dev/null)
            case $status in 0 | 2) ;; *) exit $status ;; esac
            printf '%s\\n@@aur\\n%s\\n@@info\\n' "$repo" "$aur"
            printf '%s\\n' "$repo" | awk 'NF { print $1 }' | xargs -r pacman -Si -b "$1" -- 2>/dev/null
            printf '%s\\n' "$aur" | awk 'NF { print $1 }' | xargs -r pacman -Qi -- 2>/dev/null
            exit $status`, "sh", root.db]
        // every 30 minutes, 2 hours on battery: each may download the databases again
        interval: (Battery.onBattery ? 120 : 30) * 60 * 1000
        paused: !Net.online

        stdout: StdioCollector {
            onStreamFinished: {
                if (text === "")                    // couldn't check: what was known stays
                    return;
                proc.fetchedAt = Date.now();
                const [list, info] = text.split("@@info\n");
                const [repo, aur] = list.split("@@aur\n");
                const known = root.parseInfo(info ?? "");
                root.packages = root.parse((repo ?? "").split("\n"), false, known).concat(root.parse((aur ?? "").split("\n"), true, known));
            }
        }

        onExited: (code, status) => {
            // offline isn't a failure: it's checked again once online
            root.failed = code !== 0 && code !== 2 && Net.online;
        }
    }

    // at startup, and when the network is back (a login before the Wi-Fi, a wake) if the last check is old. In a moment:
    // the connection has just come up
    readonly property bool online: Net.online
    onOnlineChanged: if (online)
        settle.restart()
    Component.onCompleted: if (online)
        settle.restart()
    Timer {
        id: settle
        interval: 3000
        onTriggered: if (root.online)
            proc.refreshIfStale(root.failed ? 0 : 30)
    }
}
