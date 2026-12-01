import Quickshell
import Quickshell.Io
import QtQuick

// The active connection's details, from nmcli, for the network panel (Net).
Scope {
    id: root

    property var device: null             // Quickshell's network device, or null
    property string ip: ""                // in the header
    property string gateway: ""
    property string speed: ""             // the link's, "2500 Mb/s"; "" when unknown
    property var list: []                 // [{ label, value }], the panel's details section

    onDeviceChanged: refresh()

    function refresh() {
        infoProc.running = false;
        if (device) {
            // the device's state, then how its connection gets an address (DHCP or static)
            infoProc.command = ["sh", "-c", 'nmcli -t -f GENERAL.HWADDR,GENERAL.MTU,GENERAL.CONNECTION,CAPABILITIES.SPEED,IP4.ADDRESS,IP4.GATEWAY,IP4.DNS,IP6.ADDRESS,IP6.DNS device show "$1"; ' + 'con=$(nmcli -g GENERAL.CONNECTION device show "$1"); [ -n "$con" ] && nmcli -t -f ipv4.method connection show "$con"', "sh", device.name];
            infoProc.running = true;
        } else {
            ip = "";
            gateway = "";
            speed = "";
            list = [];
        }
    }

    // `nmcli -t` lines are "KEY:value" (or "KEY[n]:value" for lists); values can contain ":" themselves
    function parse(text) {
        const kv = {};
        for (const line of text.split("\n")) {
            const i = line.indexOf(":");
            if (i < 0)
                continue;
            const key = line.slice(0, i).replace(/\[\d+\]$/, "");
            const value = line.slice(i + 1).trim();
            if (value !== "" && value !== "--")
                (kv[key] = kv[key] ?? []).push(value);
        }
        const one = k => kv[k]?.[0] ?? "";
        const all = k => kv[k] ?? [];

        ip = one("IP4.ADDRESS");
        gateway = one("IP4.GATEWAY");

        const method = {
            auto: "DHCP",
            manual: "static",
            "link-local": "link-local"
        }[one("ipv4.method")];
        const link = one("CAPABILITIES.SPEED");
        speed = /^\d/.test(link) && !link.startsWith("0 ") ? link : "";

        list = [
            {
                label: "Connection",
                value: one("GENERAL.CONNECTION")
            },
            {
                label: "Address",
                value: method ?? ""
            },
            {
                label: "IPv4",
                value: all("IP4.ADDRESS").join(", ")
            },
            {
                label: "Gateway",
                value: one("IP4.GATEWAY")
            },
            {
                label: "DNS",
                value: all("IP4.DNS").concat(all("IP6.DNS")).join(", ")
            },
            {
                label: "IPv6",
                // the link-local one (fe80::) is always there and says nothing
                value: all("IP6.ADDRESS").filter(a => !a.startsWith("fe80:")).join(", ")
            },
            {
                label: "Speed",
                value: speed
            },
            {
                label: "MAC",
                value: one("GENERAL.HWADDR")
            },
            {
                label: "MTU",
                value: one("GENERAL.MTU")
            }
        ].filter(d => d.value !== "");
    }

    Process {
        id: infoProc
        stdout: StdioCollector {
            onStreamFinished: root.parse(text)
        }
    }
}
