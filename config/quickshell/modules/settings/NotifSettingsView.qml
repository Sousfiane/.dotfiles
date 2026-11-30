import QtQuick
import qs.config
import qs.services.notifications
import qs.components.ui

// The hub's Notifications page: do not disturb, and the apps whose toasts show.
OptionList {
    icon: Notifs.dnd ? Icons.bellOff : Icons.bell
    title: "Notifications"
    subtitle: "Those without a toast are still in the center; critical ones always show"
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

    groups: [
        {
            title: "",
            rows: [
                {
                    key: "dnd",
                    label: "Do not disturb",
                    value: Notifs.dnd,
                    options: onOff
                }
            ]
        },
        ...(Notifs.apps.length === 0 ? [] : [
                {
                    title: "Toasts",
                    rows: Notifs.apps.map(a => ({
                                key: "app:" + a,
                                label: a,
                                value: !Notifs.muted.includes(a),
                                options: onOff
                            }))
                }
            ])
    ]

    onPicked: (key, value) => {
        if (key === "dnd")
            Notifs.dnd = value;
        else
            Notifs.setMuted(key.slice(4), !value);
    }
}
