pragma Singleton
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Services.UPower
import QtQuick
import qs.services.shell

// Bluetooth for the bar and the panel: the adapter, the devices grouped and sorted, their state and
// battery, and the actions on them.
Singleton {
    id: root

    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool powered: adapter?.enabled ?? false
    readonly property bool scanning: adapter?.discovering ?? false

    // ---------- bar icon ----------

    readonly property bool connected: powered && Bluetooth.devices.values.some(d => d.connected)

    // BlueZ first (headphones etc.), UPower as a fallback (DS4 and similar)
    function batteryOf(dev) {
        if (dev.batteryAvailable)
            return dev.battery;

        const addr = dev.address.toLowerCase();
        const up = UPower.devices.values.find(d => d.nativePath.toLowerCase().includes(addr));
        return up ? up.percentage : -1;
    }

    // ---------- panel ----------

    // 0 connected, 1 saved, 2 newly discovered
    function groupOf(d) {
        return d.connected ? 0 : d.paired ? 1 : 2;
    }

    // unknown devices are named after their address, which isn't useful to show
    function realName(d) {
        const n = d.name || "";
        return n !== "" && n.replace(/-/g, ":").toUpperCase() !== d.address.toUpperCase();
    }

    readonly property var list: powered ? Bluetooth.devices.values.filter(d => groupOf(d) < 2 || realName(d)).sort((a, b) => groupOf(a) - groupOf(b) || (a.name || "").localeCompare(b.name || "")) : []

    function statusOf(d) {
        if (d.pairing)
            return "Pairing…";
        if (d.state === BluetoothDeviceState.Connecting)
            return "Connecting…";
        if (d.state === BluetoothDeviceState.Disconnecting)
            return "Disconnecting…";
        if (d.connected)
            return "Connected";
        if (d.paired)
            return "Paired";
        return "Not paired";
    }

    readonly property bool open: Panels.isShown("bluetooth")      // its panel, or the hub's page

    function toggle() {
        Panels.toggle("bluetooth");
    }

    // blocked by rfkill (airplane mode, or a block restored at boot), BlueZ refuses to power it on: unblocked first,
    // then powered on once BlueZ has seen it, if it hasn't done so itself
    property bool unblocking: false

    function togglePower() {
        if (!adapter)
            return;

        if (adapter.state === BluetoothAdapterState.Blocked) {
            unblocking = true;
            Quickshell.execDetached(["rfkill", "unblock", "bluetooth"]);
        } else {
            adapter.enabled = !adapter.enabled;
        }
    }

    Connections {
        target: root.adapter

        function onStateChanged() {
            if (!root.unblocking || root.adapter.state === BluetoothAdapterState.Blocked)
                return;

            root.unblocking = false;
            if (root.adapter.state === BluetoothAdapterState.Disabled)
                root.adapter.enabled = true;
        }
    }

    function toggleScan() {
        if (adapter && adapter.enabled)
            adapter.discovering = !adapter.discovering;
    }

    // scan and accept pairing while the panel is open, stop when it closes.
    // pairable matters for devices that start the pairing themselves (DS4 etc.):
    // without it bluez refuses them and they drop right after connecting
    onOpenChanged: {
        if (adapter && adapter.enabled) {
            adapter.discovering = open;
            adapter.pairable = open;
        }
    }

    function activate(d) {
        if (!d || statusOf(d).endsWith("…"))
            return;

        if (d.connected)
            d.disconnect();
        else if (d.paired)
            d.connect();
        else
            pairAndConnect(d);
    }

    function forget(d) {
        if (d && d.paired)
            d.forget();
    }

    // pair, then trust and connect as soon as the pairing has gone through
    property var pendingDev: null
    property int pendingTicks: 0

    function pairAndConnect(d) {
        pendingDev = d;
        pendingTicks = 0;
        d.pair();
        pairTimer.restart();
    }

    Timer {
        id: pairTimer
        interval: 500
        repeat: true
        onTriggered: {
            root.pendingTicks++;
            const d = root.pendingDev;

            if (!d) {
                stop();
            } else if (d.paired) {
                d.trusted = true;
                d.connect();
                root.pendingDev = null;
                stop();
            } else if (root.pendingTicks > 60) {      // give up after 30 s
                root.pendingDev = null;
                stop();
            }
        }
    }
}
