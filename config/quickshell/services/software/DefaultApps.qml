pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick
import Quickshell.Hyprland
import qs.config
import qs.services.util
import qs.services.windows

// The apps that open each kind of file, for the hub's page: the ones recommended for it and the default, from `gio mime`,
// which also sets it (in mimeapps.list). The first type of a kind says what can open it; picking an app sets them all.
//
// And SUPER + B, E and C (hypr/config/binds/apps.lua: focusOrOpen, below), as clicking an app in macOS's Dock: to the
// default browser's, file manager's or chat's most recently used window wherever it is (its workspace shown, the strip
// scrolled to it), or the app opened when it isn't running (on its workspace if it has one: Window Rules). Pressed again
// while it's in front, they go through its other windows.
Singleton {
    id: root

    readonly property var kinds: [
        {
            key: "web",
            label: "Web browser",
            types: ["x-scheme-handler/https", "x-scheme-handler/http", "text/html", "application/xhtml+xml"]
        },
        {
            key: "files",
            label: "Files",
            types: ["inode/directory"]
        },
        {
            key: "chat",
            label: "Chat",
            types: ["x-scheme-handler/discord"]
        },
        {
            key: "text",
            label: "Text",
            types: ["text/plain", "application/json", "application/xml", "text/x-shellscript", "text/markdown"]
        },
        {
            key: "documents",
            label: "Documents",
            types: ["application/vnd.openxmlformats-officedocument.wordprocessingml.document", "application/vnd.oasis.opendocument.text", "application/msword", "application/rtf"]
        },
        {
            key: "spreadsheets",
            label: "Spreadsheets",
            types: ["application/vnd.openxmlformats-officedocument.spreadsheetml.sheet", "application/vnd.oasis.opendocument.spreadsheet", "application/vnd.ms-excel", "text/csv"]
        },
        {
            key: "presentations",
            label: "Presentations",
            types: ["application/vnd.openxmlformats-officedocument.presentationml.presentation", "application/vnd.oasis.opendocument.presentation", "application/vnd.ms-powerpoint"]
        },
        {
            key: "pdf",
            label: "PDF",
            types: ["application/pdf"]
        },
        {
            key: "images",
            label: "Images",
            types: ["image/png", "image/jpeg", "image/webp", "image/gif", "image/bmp"]
        },
        {
            key: "video",
            label: "Video",
            types: ["video/mp4", "video/x-matroska", "video/webm", "video/quicktime", "video/x-msvideo"]
        },
        {
            key: "audio",
            label: "Music",
            types: ["audio/mpeg", "audio/flac", "audio/ogg", "audio/x-wav", "audio/mp4"]
        }
    ]

    // kind -> { current, apps: [desktop file] }
    property var found: ({})

    function refresh() {
        lister.running = true;
    }

    Process {
        id: lister
        environment: ({
                LC_ALL: "C"
            })
        command: ["sh", "-c", 'for t in "$@"; do echo "@$t"; gio mime "$t"; done', "sh", ...root.kinds.map(k => k.types[0])]
        stdout: StdioCollector {
            onStreamFinished: {
                const out = {};
                let kind = null;
                // the recommended ones only: the registered ones also count apps of a parent type (a Word file is a zip,
                // which the file manager opens)
                let recommended = false;
                for (const line of text.split("\n")) {
                    if (line.startsWith("@")) {
                        kind = root.kinds.find(k => k.types[0] === line.slice(1));
                        out[kind.key] = {
                            current: "",
                            apps: []
                        };
                        recommended = false;
                    } else if (line.startsWith("Default application")) {
                        out[kind.key].current = line.slice(line.lastIndexOf(":") + 1).trim();
                    } else if (/^\S/.test(line)) {
                        recommended = line.startsWith("Recommended applications");
                    } else if (recommended && /^\s+\S+\.desktop$/.test(line) && !out[kind.key].apps.includes(line.trim())) {
                        out[kind.key].apps.push(line.trim());
                    }
                }
                // the default is always one of the choices
                for (const k in out)
                    if (out[k].current && !out[k].apps.includes(out[k].current))
                        out[k].apps.unshift(out[k].current);
                root.found = out;
            }
        }
    }

    // ---------- focus or open ----------

    // mimeapps.list as it is now: read at each press, where `gio mime` would answer too late for a key
    FileView {
        id: mimeapps
        path: (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/mimeapps.list"
        blockLoading: true
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
    }

    // the desktop file of the default app for `type` ("zen.desktop"), or ""
    function defaultFor(type) {
        let inside = false;
        for (const line of mimeapps.text().split("\n")) {
            const header = line.match(/^\[(.*)\]\s*$/);
            if (header)
                inside = header[1] === "Default Applications";
            else if (inside && line.startsWith(type + "="))
                return (line.slice(type.length + 1).match(/^[^;]+\.desktop/) ?? [""])[0];
        }
        return "";
    }

    // a desktop file's entry id: "zen.desktop" -> "zen"
    function idOf(desktop) {
        return desktop.replace(/\.desktop$/, "");
    }

    // the default app of `type`, `fallback` (a desktop file) without one: its window, else opened
    function focusOrOpen(type, fallback) {
        const desktop = defaultFor(type) || fallback;
        const entry = DesktopEntries.byId(idOf(desktop));
        const windows = Windows.windowsFor([idOf(desktop)], entry);
        if (windows.length === 0) {
            if (entry)
                Apps.run(entry);
            else
                Quickshell.execDetached(Config.app([desktop]));
            return;
        }
        // in front already: the one used longest ago, so pressing again goes round them all
        const target = windows[0] === Hyprland.activeToplevel && windows.length > 1 ? windows[windows.length - 1] : windows[0];
        Windows.focus(target);
    }

    BindTarget {
        target: "apps"

        function focusOrOpen(type: string, fallback: string): void {
            root.focusOrOpen(type, fallback);
        }
    }

    function nameOf(desktop) {
        return DesktopEntries.byId(idOf(desktop))?.name ?? idOf(desktop);
    }

    // one after the other: they write the same file
    function set(key, desktop) {
        const kind = kinds.find(k => k.key === key);
        found = Object.assign({}, found, {
            [key]: Object.assign({}, found[key], {
                current: desktop
            })
        });
        Quickshell.execDetached(["sh", "-c", 'app=$1; shift; for t in "$@"; do gio mime "$t" "$app"; done', "sh", desktop, ...kind.types]);
    }
}
