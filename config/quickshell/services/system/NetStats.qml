import Quickshell
import Quickshell.Io
import QtQuick
import qs.services.hardware

// What the network box of the System tab tells besides its traffic (SysMon): how long the gateway takes to answer,
// and how many TCP connections are open. Only while `active`; the connection itself is Net's.
Scope {
    id: root

    property bool active: false
    property real ping: -1               // ms, -1 when it doesn't answer
    property int connections: -1

    // read with the rest
    function refresh() {
        tcp.reload();
        tcp6.reload();
    }

    onActiveChanged: if (active)
        Net.refreshDetails();            // a lease may have changed

    // the connections established (state 01), the fourth field after the header
    function established(text) {
        return text.split("\n").filter(l => /^\s*\d+: \S+ \S+ 01 /.test(l)).length;
    }

    property int v4: 0
    property int v6: 0
    FileView {
        id: tcp
        path: root.active ? "/proc/net/tcp" : ""
        printErrors: false
        onLoaded: {
            root.v4 = root.established(text());
            root.connections = root.v4 + root.v6;
        }
    }
    FileView {
        id: tcp6
        path: root.active ? "/proc/net/tcp6" : ""
        printErrors: false
        onLoaded: {
            root.v6 = root.established(text());
            root.connections = root.v4 + root.v6;
        }
    }

    readonly property string gateway: Net.gateway
    onGatewayChanged: ping = -1

    Process {
        id: pinger
        command: ["ping", "-n", "-c", "1", "-W", "1", root.gateway]
        environment: ({
                LC_ALL: "C"
            })
        stdout: StdioCollector {
            onStreamFinished: root.ping = Number((text.match(/time=([\d.]+)/) ?? [0, -1])[1])
        }
    }
    Timer {
        running: root.active && root.gateway !== ""
        interval: 5000
        repeat: true
        triggeredOnStart: true
        onTriggered: pinger.running = true
    }
}
