pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick
import qs.config

// The Hyprland shortcuts, for the Keybinds panel.
//
// The binds come from Hyprland itself (hyprctl binds -j), so the list is what's really bound, read again each
// time the panel opens. Their sections are the headers of the files in hypr/config/binds/ ("-- 🪟 Window
// management"): each bind goes under the header its description follows in its file.
//
// A key bound by its keycode (the same key on any layout) is named as it's printed on the layout in use.
//
// Binds that only differ by a number (workspaces 1-9) become one row, and binds with the same description
// (play and pause keys) one row with both keys.
Singleton {
    id: root

    readonly property string bindingsDir: Config.home + "/.config/hypr/config/binds"

    // [{ section, description, keys: [[ "SUPER", "SHIFT", "F" ], ...] }], in the file's order
    property var binds: []
    property string error: ""
    readonly property bool loading: proc.running || keymapProc.running

    function refresh() {
        proc.running = true;
    }

    // ---------- the sections, from the binds' files ----------

    // the binds' files, one after the other (read with the binds)
    property string sectionsText: ""

    // [{ section, description }]: each description in the files (or its start, for one built with ..), under
    // the header above it
    function readSections() {
        const out = [];
        let section = "Other";
        const lines = sectionsText.split("\n");
        for (let i = 0; i < lines.length; i++) {
            // a header is a comment between two lines of dashes
            const header = lines[i].match(/^-- (.+)$/);
            if (header && /^-{10,}$/.test(lines[i - 1] ?? "") && /^-{10,}$/.test(lines[i + 1] ?? "")) {
                // drop the emoji (and what joins it) before the words
                section = header[1].replace(/^[^A-Za-z0-9]+/, "").replace(/\s*\(.*\)$/, "");
                continue;
            }
            const re = /description = "([^"]*)"/g;
            let m;
            while ((m = re.exec(lines[i])) !== null)
                out.push({ section: section, description: m[1] });
        }
        return out;
    }

    function sectionOf(sections, description) {
        const exact = sections.find(s => s.description === description);
        if (exact)
            return exact.section;
        const prefix = sections.find(s => s.description !== "" && description.startsWith(s.description));
        return prefix ? prefix.section : "Other";
    }

    // ---------- reading the binds ----------

    readonly property var modNames: [[64, "SUPER"], [4, "CTRL"], [8, "ALT"], [1, "SHIFT"]]

    // keycode -> what it types without SHIFT (an XKB name: "twosuperior", "a"), in the layout in use
    property var keymap: ({})

    // `xkbcli compile-keymap`: "<TLDE> = 49;" and "key <TLDE> { [ twosuperior, asciitilde ] };"
    function readKeymap(text) {
        const codes = {}, out = {};
        const code = /<(\w+)>\s*=\s*(\d+);/g, key = /key <(\w+)>\s*\{\s*\[\s*(\w+)/g;
        let m;
        while ((m = code.exec(text)) !== null)
            codes[m[1]] = m[2];
        while ((m = key.exec(text)) !== null)
            if (codes[m[1]])
                out[codes[m[1]]] = m[2];
        return out;
    }

    // a key's name as it's printed on the keyboard
    function keyName(b) {
        if (b.mouse)
            return { "mouse:272": "Left click", "mouse:273": "Right click", "mouse:274": "Middle click" }[b.key] ?? b.key;
        if (b.key === "" && b.keycode >= 10 && b.keycode <= 19)
            return String((b.keycode - 9) % 10);          // the number row, bound by keycode
        const key = b.key !== "" ? b.key : keymap[b.keycode];
        if (!key)
            return "code " + b.keycode;
        const named = {
            "TAB": "Tab",
            "Return": "Enter",
            "Escape": "Esc",
            "mouse_down": "Wheel down",
            "mouse_up": "Wheel up",
            "slash": "/",
            "question": "?",
            "colon": ":",
            "semicolon": ";",
            "comma": ",",
            "period": ".",
            "exclam": "!",
            "twosuperior": "²",
            "grave": "`",
            "dead_grave": "`",
            "dead_circumflex": "^",
            "apostrophe": "'",
            "minus": "-",
            "equal": "=",
            "less": "<",
            "backslash": "\\",
            "bracketleft": "[",
            "bracketright": "]",
            "XF86AudioRaiseVolume": "Volume up",
            "XF86AudioLowerVolume": "Volume down",
            "XF86AudioMute": "Mute",
            "XF86AudioMicMute": "Mic mute",
            "XF86AudioNext": "Next",
            "XF86AudioPrev": "Previous",
            "XF86AudioPlay": "Play",
            "XF86AudioPause": "Pause",
            "XF86MonBrightnessUp": "Brightness up",
            "XF86MonBrightnessDown": "Brightness down",
            "XF86KbdBrightnessUp": "Backlight up",
            "XF86KbdBrightnessDown": "Backlight down"
        };
        if (named[key])
            return named[key];
        // other media keys: XF86MonBrightnessUp -> Mon Brightness Up
        if (key.startsWith("XF86"))
            return key.slice(4).replace(/([a-z])([A-Z])/g, "$1 $2");
        return key.length === 1 ? key.toUpperCase() : key;
    }

    function combo(b) {
        const keys = modNames.filter(([bit]) => b.modmask & bit).map(([, name]) => name);
        keys.push(keyName(b));
        return keys;
    }

    function parse(text) {
        const list = JSON.parse(text).filter(b => b.description !== "" && b.submap === "");
        const sections = readSections();
        const rows = [];

        for (const b of list) {
            const keys = combo(b);
            const description = b.description;

            // "Switch to workspace 4" when "Switch to workspace 1–3" is there with the same mods: one row, "1–4"
            const numbered = description.match(/^(.*\D)(\d+)$/);
            const mods = keys.slice(0, -1).join("+");
            const run = numbered && rows.find(r => r.base === numbered[1] && r.mods === mods && parseInt(r.to) + 1 === parseInt(numbered[2]));
            if (run) {
                run.to = numbered[2];
                run.description = numbered[1] + run.from + "–" + run.to;
                run.keys[0][run.keys[0].length - 1] = run.fromKey + "–" + keys[keys.length - 1];
                continue;
            }

            // the same description again (play and pause): another key on that row
            const same = rows.find(r => r.full === description);
            if (same) {
                same.keys.push(keys);
                continue;
            }

            // "Menu: Apps" under Menus, "OBS: Cam Scene" under OBS Studio: the section already says it
            const section = sectionOf(sections, description);
            const prefix = description.match(/^([^:]+): (.+)$/);
            const shownAs = prefix && section.toLowerCase().startsWith(prefix[1].toLowerCase()) ? prefix[2] : description;

            rows.push({
                section: section,
                description: shownAs,
                full: description,
                keys: [keys],
                // for joining the numbered binds that follow
                base: numbered ? numbered[1] : null,
                from: numbered ? numbered[2] : null,
                to: numbered ? numbered[2] : null,
                fromKey: keys[keys.length - 1],
                mods: mods
            });
        }

        // grouped by section, in the order the sections first come up
        const order = [];
        for (const r of rows)
            if (!order.includes(r.section))
                order.push(r.section);
        const out = [];
        for (const s of order)
            for (const r of rows)
                if (r.section === s)
                    out.push({
                        section: r.section,
                        description: r.description,
                        keys: r.keys
                    });
        return out;
    }

    // the binds, kept until the keymap they're named with is read
    property string bindsText: ""

    Process {
        id: proc
        // the binds, the keyboards, then the binds' files
        command: ["sh", "-c", 'hyprctl binds -j || exit 1; echo @@devices; hyprctl devices -j; echo @@files; cat "$1"/*.lua 2>/dev/null; exit 0', "sh", root.bindingsDir]

        stdout: StdioCollector {
            onStreamFinished: {
                const [binds, rest] = text.split("@@devices\n");
                if (rest === undefined)
                    return;                  // hyprctl binds failed: onExited says so
                const [devices, files] = rest.split("@@files\n");
                root.bindsText = binds;
                root.sectionsText = files ?? "";
                // the main keyboard's layout, the one in use when it has a few ("fr,us")
                let layout = "", variant = "";
                try {
                    const keyboards = JSON.parse(devices).keyboards;
                    const main = keyboards.find(k => k.main) ?? keyboards[0];
                    layout = main.layout.split(",")[main.active_layout_index] ?? "";
                    variant = main.variant.split(",")[main.active_layout_index] ?? "";
                } catch (e) {}
                keymapProc.command = ["sh", "-c", 'xkbcli compile-keymap --layout "$1" --variant "$2" 2>/dev/null; exit 0', "sh", layout, variant];
                keymapProc.running = true;
            }
        }

        onExited: code => {
            if (code !== 0)
                root.error = "hyprctl binds failed (" + code + ")";
        }
    }

    Process {
        id: keymapProc
        // that layout as a keymap (none without xkbcli: keys bound by keycode are then named by their code)
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.keymap = root.readKeymap(text);
                    root.binds = root.parse(root.bindsText);
                    root.error = "";
                } catch (e) {
                    root.error = "couldn't read hyprctl's answer: " + e;
                }
            }
        }
    }
}
