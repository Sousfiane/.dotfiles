import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services.software
import qs.components.ui

// What a running update asks: the password, a yes or no, or a choice typed in. Answered in place.
Rectangle {
    id: root

    readonly property var question: Updates.run.state?.question ?? null
    readonly property string kind: question?.kind ?? ""
    readonly property bool typed: kind === "password" || kind === "secret" || kind === "text"
    readonly property bool typing: input.activeFocus
    readonly property int questionId: question?.id ?? 0

    signal answered                         // the keys go back to the panel

    visible: question !== null
    implicitHeight: column.implicitHeight + 28
    radius: Theme.radiusLarge
    color: Theme.withAlpha(Theme.overlay, 0.5)
    border.width: 1
    border.color: kind === "password" ? Theme.accent : Theme.gold

    // (the panel may be shown on a question already there)
    function take() {
        input.text = "";
        if (typed && visible)
            input.forceActiveFocus();
        else if (question || input.activeFocus)
            root.answered();
    }
    onQuestionIdChanged: take()
    onVisibleChanged: if (visible)
        take()
    Component.onCompleted: Qt.callLater(take)

    function send(text) {
        input.text = "";
        Updates.run.answer(text);
        root.answered();
    }

    ColumnLayout {
        id: column
        anchors {
            left: parent.left
            right: parent.right
            top: parent.top
            margins: 14
        }
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            Txt {
                text: root.kind === "password" || root.kind === "secret" ? Icons.lock : Icons.alert
                color: root.border.color
                font.pixelSize: Theme.fontSize + 6
            }

            Txt {
                Layout.fillWidth: true
                variant: "heading"
                wrapMode: Text.Wrap
                text: root.kind === "password" ? "Your password, to install" : root.question?.text ?? ""
            }
        }

        // what it's about, as yay put it
        Txt {
            Layout.fillWidth: true
            visible: text !== ""
            variant: "dim"
            wrapMode: Text.Wrap
            maximumLineCount: 10
            elide: Text.ElideRight
            text: (root.question?.context ?? []).join("\n")
        }

        InputField {
            id: input
            visible: root.typed
            Layout.preferredHeight: 36
            password: root.kind !== "text"
            placeholder: root.kind === "text" ? "Answer (empty: yay's own choice)" : "Password"
            onAccepted: if (text !== "" || root.kind === "text")
                root.send(text)
            onCancelled: root.answered()
        }

        Txt {
            visible: text !== ""
            variant: "small"
            color: Theme.urgent
            text: root.question?.error ?? ""
        }

        RowLayout {
            visible: root.kind === "yesno"
            Layout.fillWidth: true
            spacing: 8

            Item {
                Layout.fillWidth: true
            }

            Pill {
                text: "No"
                minWidth: 80
                primary: root.question?.default === "n"
                onClicked: root.send("n")
            }

            Pill {
                text: "Yes"
                minWidth: 80
                primary: root.question?.default === "y"
                onClicked: root.send("y")
            }
        }
    }
}
