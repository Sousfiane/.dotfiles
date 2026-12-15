pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick
import qs.config

// Hyprland's plugins (hyprbars, the CS2 fix: hypr/config/plugins.lua) after a Hyprland upgrade: hyprpm builds them for
// one Hyprland, and once a newer one runs (after logging in again) they don't load until rebuilt. The Updates page says
// so and rebuilds them: install.sh's plugins step in a terminal (hyprpm update asks for sudo), then loaded again.
Singleton {
    id: root

    // hyprpm set up (install.sh plugins), and its plugins built for another Hyprland than this one, or none loaded
    property bool stale: false
    property string reason: ""
    property bool rebuilding: false

    property string stateFile: "/var/cache/hyprpm/" + Quickshell.env("USER") + "/state.toml"

    function check() {
        checker.running = true;
    }

    function rebuild() {
        rebuilding = true;
        Quickshell.execDetached(Config.app(Config.floatingTerm(["bash", "-c", '"$1" plugins; echo; read -rsn1 -p "Press a key to close"', "rebuild-plugins", Config.dotfilesRepo + "/install/install.sh"])));
        watch.restart();
    }

    Component.onCompleted: check()

    // "built <commit>", "running <commit>", "loaded <count>"; nothing when hyprpm isn't set up
    Process {
        id: checker
        command: ["sh", "-c", `
            [ -f "$1" ] || exit 0
            echo "built $(sed -n "s/^hash *= *'\\([0-9a-f]*\\).*/\\1/p" "$1")"
            echo "running $(hyprctl version -j | sed -n 's/.*"commit": *"\\([0-9a-f]*\\)".*/\\1/p' | head -n1)"
            echo "loaded $(hyprctl plugin list -j 2>/dev/null | grep -c '"name"')"
        `, "sh", root.stateFile]
        stdout: StdioCollector {
            onStreamFinished: {
                const got = {};
                for (const line of text.split("\n")) {
                    const [key, value] = line.split(" ");
                    if (key)
                        got[key] = value ?? "";
                }
                const other = got.built && got.running && got.built !== got.running;
                const none = got.loaded === "0";
                root.stale = other || none;
                root.reason = other ? "Built for another Hyprland than this one" : none ? "None loaded" : "";
                if (!root.stale)
                    root.rebuilding = false;
            }
        }
    }

    // while the terminal rebuilds them: until they load, for 15 minutes at most
    Timer {
        id: watch
        interval: 5000
        repeat: true
        running: false
        property int ticks: 0
        onRunningChanged: ticks = 0
        onTriggered: {
            root.check();
            if (!root.rebuilding)
                stop();
            else if (++ticks >= 180) {
                root.rebuilding = false;
                stop();
            }
        }
    }
}
