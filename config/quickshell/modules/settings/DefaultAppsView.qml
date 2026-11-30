import QtQuick
import qs.config
import qs.services.software
import qs.components.ui

// The hub's Default Apps page.
OptionList {
    icon: Icons.defaultApps
    title: "Default Apps"
    subtitle: "What opens each kind of file"
    Component.onCompleted: DefaultApps.refresh()

    labelWidth: 110

    groups: [
        {
            title: "",
            rows: DefaultApps.kinds.filter(k => (DefaultApps.found[k.key]?.apps.length ?? 0) > 0).map(k => ({
                        key: k.key,
                        label: k.label,
                        value: DefaultApps.found[k.key].current,
                        options: DefaultApps.found[k.key].apps.map(a => ({
                                    label: DefaultApps.nameOf(a),
                                    value: a
                                }))
                    }))
        }
    ]

    onPicked: (key, value) => DefaultApps.set(key, value)
}
