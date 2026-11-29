pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// The apps that open each kind of file, for the hub's page: the ones registered for it and the default, from `gio mime`,
// which also sets it (in mimeapps.list). SUPER + B, E and C go to the browser, files and chat ones
// (hypr/actions/apps.lua). The first type of a kind says what can open it; picking an app sets them all.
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
                for (const line of text.split("\n")) {
                    if (line.startsWith("@")) {
                        kind = root.kinds.find(k => k.types[0] === line.slice(1));
                        out[kind.key] = {
                            current: "",
                            apps: []
                        };
                    } else if (line.startsWith("Default application")) {
                        out[kind.key].current = line.slice(line.lastIndexOf(":") + 1).trim();
                    } else if (/^\s+\S+\.desktop$/.test(line) && !out[kind.key].apps.includes(line.trim())) {
                        out[kind.key].apps.push(line.trim());
                    }
                }
                root.found = out;
            }
        }
    }

    function nameOf(desktop) {
        return DesktopEntries.byId(desktop.replace(/\.desktop$/, ""))?.name ?? desktop.replace(/\.desktop$/, "");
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
