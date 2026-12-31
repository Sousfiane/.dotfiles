import QtQuick
import QtQuick.Layouts
import Quickshell.Networking
import qs.config
import qs.services.hardware
import qs.components.ui

// A cable or Wi-Fi network in the panel, with the password field when connecting needs one.
DeviceRow {
    id: root

    required property var row

    readonly property bool isWired: row.type === "wired"
    readonly property var obj: Net.objects[row.key] ?? null       // null once it's gone
    readonly property real strength: isWired ? 0 : obj?.signalStrength ?? 0
    readonly property bool connected: obj?.state === ConnectionState.Connected
    readonly property bool secured: !isWired && Net.isSecured(obj)
    readonly property bool known: !isWired && (obj?.known ?? false)
    readonly property bool prompting: Net.promptKey === row.key

    function submit() {
        if (pass.text.length === 0)
            return;
        Net.connectWithPassword(row.key, pass.text);
        pass.text = "";
        Net.promptKey = "";
    }

    // give the password field the keyboard as soon as it appears
    onPromptingChanged: if (prompting)
        Qt.callLater(() => pass.forceActiveFocus())

    // device kind: cable, or signal strength
    icon: Txt {
        anchors.centerIn: parent
        text: root.isWired ? Icons.ethernet : Net.wifiIcon(root.strength)
        color: root.connected ? Theme.accent : Theme.fg
        font.pixelSize: Theme.fontSize + 6
    }

    title: isWired ? "Ethernet  (" + row.name + ")" : row.name
    titleBold: connected
    titleExtras: Txt {
        visible: root.secured
        variant: "small"
        text: Icons.lock
    }

    busy: obj?.state === ConnectionState.Connecting || obj?.state === ConnectionState.Disconnecting
    status: !obj ? "" : busy || isWired || connected ? Net.stateText(obj.state) : known ? "Saved" : secured ? "Secured" : "Open"
    statusColor: connected ? Theme.accent : Theme.dim
    detail: isWired ? "" : Math.round(strength * 100) + "%"

    actionText: connected ? "Disconnect" : "Connect"
    primary: !connected
    canForget: known           // saved Wi-Fi networks only

    // password prompt for networks that need one
    RowLayout {
        visible: root.prompting
        Layout.fillWidth: true
        Layout.leftMargin: 10
        Layout.rightMargin: 10
        Layout.bottomMargin: 8
        spacing: 8

        InputField {
            id: pass
            color: Theme.bgSolid
            password: true
            placeholder: "Password"

            onAccepted: root.submit()
            onCancelled: Net.promptKey = ""
        }

        Pill {
            text: "Join"
            primary: true
            onClicked: root.submit()
        }
    }
}
