pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick
import qs.services.util

// The rules of each app (the dock's right-click menu, the hub's Window Rules page): open on a workspace, always float,
// a game (tearing allowed). Hyprland keeps and applies them (hypr/actions/rules.lua, which alone writes the file, and
// starts it as the desktop's own); this reads its file and asks it to change one. By window class, any case, or by a
// regex for many ("re:^steam.*$": Steam's games), with a name of its own.
Singleton {
    id: root

    // [{ key, name, pattern (a RegExp, for a "re:" key), workspace (0: none), float, game }], in the file's order:
    // the regexes, then the apps
    readonly property var rules: parse(file.text())

    readonly property var none: ({
            workspace: 0,
            float: false,
            game: false
        })

    // the rule that applies to a window of class `cls`: its own, else the first regex matching it, else none
    function ruleFor(cls) {
        if (!cls)
            return none;
        const lower = cls.toLowerCase();
        return rules.find(r => !r.pattern && r.key.toLowerCase() === lower) ?? rules.find(r => r.pattern?.test(cls)) ?? none;
    }

    // `changes`: some of workspace (0: none), float, game, for the rule of `key` (a class, or "re:" and a regex)
    function set(key, changes) {
        if (!key)
            return;
        const fields = Object.keys(changes).map(k => `${k} = ${Hypr.lua(changes[k])}`);
        Hypr.call("rules", `set(${Hypr.lua(key)}, { ${fields.join(", ")} })`);
    }

    // the desktop's own rules again
    function reset() {
        Hypr.call("rules", "reset()");
    }

    // "obs<TAB>workspace=6", "re:^steam.*$<TAB>name=Steam and its games<TAB>workspace=4<TAB>game", a line a rule
    function parse(text) {
        const out = [];
        for (const line of text.split("\n")) {
            if (line === "" || line.startsWith("#"))
                continue;
            const [key, ...fields] = line.split("\t");
            const rule = Object.assign({
                key: key,
                name: "",
                pattern: null
            }, none);
            if (key.startsWith("re:")) {
                try {
                    rule.pattern = new RegExp(key.slice(3), "i");
                } catch (e) {}
            }
            for (const f of fields) {
                const ws = f.match(/^workspace=(\d+)$/);
                if (ws)
                    rule.workspace = Number(ws[1]);
                else if (f.startsWith("name="))
                    rule.name = f.slice(5);
                else if (f === "float" || f === "game")
                    rule[f] = true;
            }
            out.push(rule);
        }
        return out;
    }

    FileView {
        id: file
        // where hypr/lib/state.lua keeps its files
        path: Quickshell.env("HOME") + "/.local/state/hypr/rules"
        blockLoading: true
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
    }

    // a file that doesn't exist can't be watched: it's made first, empty, and Hyprland writes the rules in it at its next
    // load
    Process {
        running: true
        command: ["sh", "-c", 'mkdir -p "$(dirname "$1")" && : >>"$1"', "sh", file.path]
        onExited: file.reload()
    }
}
