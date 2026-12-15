import QtQuick
import qs.config
import qs.services.windows
import qs.components.ui

// The hub's Window Rules page: the rules set per app (AppRules), each app with its workspace, floating and game rows.
// They're added from the dock: right-click a running app. Everything off, an app leaves the list.
OptionList {
    icon: Icons.windowRules
    title: "Window Rules"
    subtitle: AppRules.classes.length === 0 ? "None yet: right-click a running app in the dock" : "Right-click a running app in the dock to add one"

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

    groups: AppRules.classes.map(cls => {
        const rule = AppRules.ruleFor(cls);
        return {
            title: Apps.entryFor(cls)?.name ?? cls,
            rows: [
                {
                    key: cls + "\t" + "workspace",
                    label: "Opens on",
                    value: rule.workspace,
                    options: workspaces(rule.workspace)
                },
                {
                    key: cls + "\t" + "float",
                    label: "Always float",
                    value: rule.float,
                    options: onOff,
                    toggle: true
                },
                {
                    key: cls + "\t" + "game",
                    label: "Game (tearing)",
                    value: rule.game,
                    options: onOff,
                    toggle: true
                }
            ]
        };
    })

    onPicked: (key, value) => {
        const [cls, field] = key.split("\t");
        AppRules.set(cls, {
            [field]: value
        });
    }
}
