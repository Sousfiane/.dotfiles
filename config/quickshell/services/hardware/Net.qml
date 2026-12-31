pragma Singleton
import Quickshell
import Quickshell.Networking
import QtQuick
import qs.config
import qs.services.shell

// The network for the bar and the panel (NetworkManager): devices, Wi-Fi networks, connectivity, the
// active connection's details, and connecting or forgetting.
Singleton {
    id: root

    readonly property bool open: Panels.isShown("network")      // its panel, or the hub's page

    function toggle() {
        Panels.toggle("network");
    }

    // ---------- devices ----------

    readonly property var devices: Networking.devices.values
    readonly property var wiredDevices: devices.filter(d => d.type === DeviceType.Wired)
    readonly property var wifiDevice: devices.find(d => d.type === DeviceType.Wifi) ?? null

    readonly property bool wifiOn: Networking.wifiEnabled
    readonly property bool scanning: wifiDevice ? wifiDevice.scannerEnabled : false

    readonly property var wiredUp: wiredDevices.find(d => d.connected) ?? null
    readonly property var wifiNetwork: wifiDevice ? (wifiDevice.networks.values.find(n => n.state === ConnectionState.Connected) ?? null) : null

    // what the machine is online through: "wired" | "wifi" | "none"
    readonly property string kind: wiredUp ? "wired" : (wifiDevice && wifiDevice.connected) ? "wifi" : "none"
    readonly property var activeDevice: kind === "wired" ? wiredUp : kind === "wifi" ? wifiDevice : null
    readonly property bool online: kind !== "none"
    readonly property real strength: wifiNetwork ? wifiNetwork.signalStrength : 0

    // "full" | "limited" | "portal" | "none" | "unknown"
    readonly property string internet: {
        switch (Networking.connectivity) {
        case NetworkConnectivity.Full:
            return "full";
        case NetworkConnectivity.Limited:
            return "limited";
        case NetworkConnectivity.Portal:
            return "portal";
        case NetworkConnectivity.None:
            return "none";
        default:
            return "unknown";
        }
    }
    readonly property bool degraded: online && (internet === "limited" || internet === "portal")

    // ---------- presentation ----------

    function wifiIcon(s) {
        return s < 0.25 ? Icons.wifi1 : s < 0.5 ? Icons.wifi2 : s < 0.75 ? Icons.wifi3 : Icons.wifi4;
    }

    readonly property string icon: kind === "wired" ? Icons.ethernet : kind === "wifi" ? wifiIcon(strength) : (!wifiDevice && wiredDevices.length > 0) ? Icons.ethernetOff : Icons.wifiOff

    readonly property string title: kind === "wired" ? "Ethernet" : kind === "wifi" ? (wifiNetwork ? wifiNetwork.name : "Wi-Fi") : "Not connected"

    readonly property string subtitle: {
        if (kind === "none")
            return wifiDevice ? (wifiOn ? "Choose a network below" : "Wi-Fi is off") : wiredDevices.length > 0 ? "Cable unplugged" : "No network devices found";

        const parts = [];
        if (kind === "wired")
            parts.push(activeDevice.name);
        else
            parts.push(band !== "" ? "Wi-Fi " + band : "Wi-Fi", Math.round(strength * 100) + "%");
        if (ip !== "")
            parts.push(ip);
        return parts.join("  •  ");
    }

    function stateText(s) {
        switch (s) {
        case ConnectionState.Connected:
            return "Connected";
        case ConnectionState.Connecting:
            return "Connecting…";
        case ConnectionState.Disconnecting:
            return "Disconnecting…";
        case ConnectionState.Disconnected:
            return "Disconnected";
        default:
            return "";
        }
    }

    // ---------- the active connection's details ----------

    readonly property alias ip: info.ip
    readonly property alias gateway: info.gateway
    readonly property alias speed: info.speed
    readonly property alias band: info.band
    readonly property alias details: info.list
    property bool detailsShown: false

    NetDetails {
        id: info
        device: root.activeDevice
    }

    function refreshDetails() {
        info.refresh();
    }

    // NetworkManager's own editor, for what the panel doesn't do (static IP, DNS, MTU, VPN...)
    function editConnections() {
        Panels.hide("network");
        Quickshell.execDetached(Config.app(["nm-connection-editor"]));
    }

    // a click on a detail copies it
    function copy(value) {
        Quickshell.clipboardText = value;
    }

    // ---------- the list the panel shows ----------

    // when wired, the Wi-Fi list stays collapsed until asked for
    property bool wifiExpanded: false
    readonly property bool showWifi: wifiOn && wifiDevice !== null && (kind !== "wired" || wifiExpanded)

    // The devices and networks by the key of their row ("wifi:name"), null for one that's gone. The rows themselves hold
    // only text: a view keeps plain pointers to the objects of its model, and NetworkManager's networks come and go
    // (all of them when the computer wakes): building a row for one already deleted crashed the shell
    readonly property var objects: {
        const out = {};
        for (const d of wiredDevices)
            out["wired:" + d.name] = d;
        for (const n of wifiDevice?.networks.values ?? [])
            if (n.name !== "")
                out["wifi:" + n.name] = n;
        return out;
    }

    // [{ key, type ("wired" | "wifi"), name, group }]
    property var rows: []
    property string rowsSig: ""

    // the row whose password prompt is open, by its key: it stays open when the network goes and comes back
    property string promptKey: ""

    function compareNets(a, b) {
        const ca = a.state === ConnectionState.Connected ? 0 : 1;
        const cb = b.state === ConnectionState.Connected ? 0 : 1;
        if (ca !== cb)
            return ca - cb;
        if (a.known !== b.known)
            return a.known ? -1 : 1;
        const sa = Math.round(a.signalStrength * 4);
        const sb = Math.round(b.signalStrength * 4);
        if (sa !== sb)
            return sb - sa;
        return a.name.localeCompare(b.name);
    }

    // rebuilt on a timer and replaced only when the structure changes, so a changing signal
    // strength never rebuilds the list under the user (or under a password field)
    function rebuild() {
        if (promptKey !== "")
            return;

        const wired = wiredDevices.map(d => ({
                    key: "wired:" + d.name,
                    type: "wired",
                    name: d.name,
                    group: "Wired"
                }));

        let wifi = [];
        if (showWifi) {
            wifi = wifiDevice.networks.values.filter(n => n.name !== "").sort(compareNets).map(n => ({
                        key: "wifi:" + n.name,
                        type: "wifi",
                        name: n.name,
                        group: n.state === ConnectionState.Connected ? "Connected" : n.known ? "Saved networks" : "Available"
                    }));
        }

        const out = kind === "wired" ? wired.concat(wifi) : wifi.concat(wired);
        const sig = out.map(r => r.key + ":" + r.group).join("|");
        if (sig === rowsSig)
            return;

        rowsSig = sig;
        rows = out;
    }

    onKindChanged: rebuild()
    onWifiOnChanged: rebuild()
    onWifiExpandedChanged: rebuild()
    onWifiDeviceChanged: {
        // one that comes while the panel is open (plugged in, NetworkManager restarted) scans too
        if (open && wifiDevice)
            wifiDevice.scannerEnabled = true;
        rebuild();
    }
    Component.onCompleted: rebuild()

    Timer {
        interval: 1000
        running: root.open
        repeat: true
        onTriggered: root.rebuild()
    }

    // scan while the panel is open
    onOpenChanged: {
        promptKey = "";
        if (wifiDevice)
            wifiDevice.scannerEnabled = open;
        if (open) {
            wifiExpanded = false;
            detailsShown = false;
            info.refresh();
        }
        rebuild();
    }

    // ---------- actions ----------

    function toggleWifi() {
        Networking.wifiEnabled = !Networking.wifiEnabled;
    }

    function toggleScan() {
        if (wifiDevice && wifiOn)
            wifiDevice.scannerEnabled = !wifiDevice.scannerEnabled;
    }

    function isSecured(net) {
        return !!net && net.security !== WifiSecurityType.Open;
    }

    function needsPassword(net) {
        return !net.known && isSecured(net);
    }

    // a click or Enter on a row: asks for a password first when the network needs one
    function request(row) {
        const o = objects[row.key];
        if (!o)
            return;
        if (row.type === "wifi" && o.state !== ConnectionState.Connected && needsPassword(o)) {
            promptKey = row.key;
            return;
        }
        promptKey = "";
        if (row.type === "wired")
            Quickshell.execDetached(["nmcli", "device", o.connected ? "disconnect" : "connect", o.name]);
        else
            toggleNetwork(o);
    }

    function toggleNetwork(n) {
        if (n.stateChanging)
            return;
        if (n.state === ConnectionState.Connected)
            n.disconnect();
        else
            n.connect();
    }

    // through NetworkManager's D-Bus API, so the password never shows on a command line
    function connectWithPassword(key, psk) {
        objects[key]?.connectWithPsk(psk);
    }

    function forget(key) {
        const net = objects[key];
        if (net?.known)
            net.forget();
    }

    // captive portals
    function signIn() {
        Quickshell.execDetached(Config.app(["xdg-open", "http://neverssl.com"]));
    }

    function recheck() {
        Networking.checkConnectivity();
    }
}
