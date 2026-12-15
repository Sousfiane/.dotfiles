import QtQuick
import qs.config
import qs.services.windows
import qs.components.ui

// The hub's Window Rules page: every app's rules (AppRules), each with its workspace, floating and game rows; the
// desktop's own to start with, then what's changed. An app is added from the dock: right-click it while it runs.
// Everything off, it leaves the list; Defaults brings back the desktop's own.
OptionList {
    icon: Icons.windowRules
    title: "Window Rules"
    subtitle: "Right-click a running app in the dock to add one"

    headerActions: Pill {
        text: "Defaults"
        onClicked: AppRules.reset()
    }

    labelWidth: 110

    // the workspaces to pick from, with one set elsewhere among them
    function workspaces(current) {
        const list = [0, 1, 2, 3, 4, 5, 6];
        if (!list.includes(current))
            list.push(current);
        return list.map(n => ({
                    label: n === 0 ? "Any" : String(n),
                    value: n
                }));
    }

    readonly property var onOff: [
        {
            label: "Off",
            value: false
        },
        {
            label: "On",
            value: true
        }
    ]

    // the regexes first (Steam's games...), then the apps, as Hyprland applies them
    groups: AppRules.rules.map(rule => ({
                title: rule.name || (Apps.entryFor(rule.key)?.name ?? rule.key),
                rows: [
                    {
                        key: rule.key + "\t" + "workspace",
                        label: "Opens on",
                        value: rule.workspace,
                        options: workspaces(rule.workspace)
                    },
                    {
                        key: rule.key + "\t" + "float",
                        label: "Always float",
                        value: rule.float,
                        options: onOff,
                        toggle: true
                    },
                    {
                        key: rule.key + "\t" + "game",
                        label: "Game (tearing)",
                        value: rule.game,
                        options: onOff,
                        toggle: true
                    }
                ]
            }))

    onPicked: (key, value) => {
        const [cls, field] = key.split("\t");
        AppRules.set(cls, {
            [field]: value
        });
    }
}
