import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.components.ui

// The settings' About page, neofetch-like and just for fun: the Arch logo in the accent colour, the machine and
// the desktop in a list, and the palette's colours. Read once each time the tab is opened.
Item {
    id: root

    property string title: ""
    property var rows: []           // [[key, value], ...]

    Process {
        running: true
        command: ["python3", "-I", Quickshell.shellDir + "/scripts/sysinfo.py"]
        stdout: StdioCollector {
            onStreamFinished: {
                const rows = [];
                for (const line of text.split("\n")) {
                    const [key, ...rest] = line.split("\t");
                    const value = rest.join("\t").trim();
                    if (key === "Title")
                        root.title = value;
                    else if (key && value)
                        rows.push([key, value]);
                }
                rows.push(["Theme", Theme.paletteName]);
                rows.push(["Icons", Theme.theme.icons]);
                rows.push(["Font", Theme.fonts.ui + (Theme.fonts.mono && Theme.fonts.mono !== Theme.fonts.ui ? ", " + Theme.fonts.mono : "")]);
                root.rows = rows;
            }
        }
    }

    RowLayout {
        anchors.centerIn: parent
        width: Math.min(parent.width, implicitWidth)
        spacing: 36

        // ---------- the logo ----------
        Txt {
            Layout.alignment: Qt.AlignVCenter
            color: Theme.accent
            font.family: Theme.fonts.mono
            font.pixelSize: Theme.fontSize + 8
            font.bold: true
            lineHeight: 0.95
            text: ["       /\\", "      /  \\", "     /\\   \\", "    /      \\", "   /   ,,   \\", "  /   |  |  -\\", " /_-''    ''-_\\"].join("\n")
        }

        // ---------- the list ----------
        ColumnLayout {
            Layout.alignment: Qt.AlignVCenter
            spacing: 3

            Txt {
                variant: "heading"
                color: Theme.accent
                font.family: Theme.fonts.mono
                text: root.title || " "
            }

            Txt {
                color: Theme.dim
                font.family: Theme.fonts.mono
                text: "─".repeat(Math.max(8, root.title.length))
            }

            Repeater {
                model: root.rows

                delegate: RowLayout {
                    required property var modelData
                    spacing: 0

                    Txt {
                        Layout.preferredWidth: 92
                        font.family: Theme.fonts.mono
                        font.bold: true
                        color: Theme.accent
                        text: modelData[0]
                    }

                    Txt {
                        Layout.fillWidth: true          // shortened when the card is too narrow
                        Layout.maximumWidth: 380
                        font.family: Theme.fonts.mono
                        text: modelData[1]
                        elide: Text.ElideRight
                    }
                }
            }

            // ---------- the palette ----------
            Grid {
                Layout.topMargin: 10
                columns: 8
                spacing: 4

                Repeater {
                    // the 15 colours: the greys from dark to light, then the accents
                    model: ["base", "surface", "overlay", "highlightLow", "highlightMed", "highlightHigh", "muted", "subtle", "text", "love", "gold", "rose", "pine", "foam", "iris"]

                    delegate: Rectangle {
                        required property string modelData
                        width: 28
                        height: 16
                        radius: Theme.radiusSmall
                        color: Theme.colors[modelData] ?? "transparent"
                        border.width: 1
                        border.color: Theme.withAlpha(Theme.fg, 0.12)
                    }
                }
            }
        }
    }
}
