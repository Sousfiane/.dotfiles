pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick
import qs.services.util

// The rules set per app (the dock's right-click menu, the hub's Window Rules page): open on a workspace, always float, a
// game (tearing allowed). Hyprland keeps and applies them (hypr/actions/rules.lua, which alone writes the file); this
// reads its file and asks it to change one. By window class, as Hyprland matches them.
Singleton {
    id: root

    // class -> { workspace (0: none), float, game }
    readonly property var rules: parse(file.text())
    readonly property var classes: Object.keys(rules).sort((a, b) => a.localeCompare(b))

    readonly property var none: ({
            workspace: 0,
            float: false,
            game: false
        })

    function ruleFor(cls) {
        return rules[cls] ?? none;
    }

    // `changes`: some of workspace (0: none), float, game
    function set(cls, changes) {
        if (!cls)
            return;
        const fields = Object.keys(changes).map(k => `${k} = ${Hypr.lua(changes[k])}`);
        Hypr.call("rules", `set(${Hypr.lua(cls)}, { ${fields.join(", ")} })`);
    }

    function clear(cls) {
        set(cls, none);
    }

    // "obs<TAB>workspace=6<TAB>float<TAB>game", a line an app
    function parse(text) {
        const out = {};
        for (const line of text.split("\n")) {
            const [cls, ...fields] = line.split("\t");
            if (!cls)
                continue;
            const rule = Object.assign({}, none);
            for (const f of fields) {
                const ws = f.match(/^workspace=(\d+)$/);
                if (ws)
                    rule.workspace = Number(ws[1]);
                else if (f === "float" || f === "game")
                    rule[f] = true;
            }
            out[cls] = rule;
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

    // a file that doesn't exist can't be watched: it's made first, empty, until Hyprland writes a rule in it
    Process {
        running: true
        command: ["sh", "-c", 'mkdir -p "$(dirname "$1")" && : >>"$1"', "sh", file.path]
        onExited: file.reload()
    }
}
