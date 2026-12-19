import QtQuick
import QtQuick.Layouts
import qs.config

// A page of settings: rows of choices (OptionRow), in titled groups, with the keyboard as everywhere: j k the rows, h l
// the choices. Picking one is applied at once.
//   groups   [{ title, rows: [{ key, label, value, options: [{ label, value }], toggle, slider }] }]
//   toggle   a switch for false and true (options then optional)
//   slider   one from 0 to 1, by 5% with the keys (no options; who picks keeps it in its bounds)
ColumnLayout {
    id: root

    property alias icon: header.icon
    property alias title: header.title
    property alias subtitle: header.subtitle
    property alias headerActions: header.actions    // buttons on the header's right (PanelHeader)
    property var groups: []
    property int labelWidth: 150
    property string hint: "j k setting • h l choice • Tab next page • Esc close"

    signal picked(string key, var value)

    spacing: Theme.sectionGap

    readonly property var rows: [].concat(...groups.map(g => g.rows))

    function step(d) {
        const row = rows[nav.index];
        if (!row)
            return;
        if (row.slider) {
            picked(row.key, row.value + d * 0.05);
            return;
        }
        const options = row.toggle ? [{ value: false }, { value: true }] : row.options;
        const i = options.findIndex(o => o.value === row.value);
        const next = options[Math.max(0, Math.min(options.length - 1, i + d))];
        if (next && next.value !== row.value)
            picked(row.key, next.value);
    }

    Selection {
        id: nav
        count: root.rows.length
    }

    Keys.onPressed: event => {
        if (nav.navigate(event))
            return;
        if (event.key === Qt.Key_H || event.key === Qt.Key_Left)
            step(-1);
        else if (event.key === Qt.Key_L || event.key === Qt.Key_Right)
            step(1);
        else
            return;
        event.accepted = true;
    }

    PanelHeader {
        id: header
    }

    Repeater {
        model: root.groups.length

        delegate: CardGroup {
            id: group
            required property int index
            readonly property var data_: root.groups[index] ?? null
            readonly property int first: [].concat(...root.groups.slice(0, index).map(g => g.rows)).length

            title: data_?.title ?? ""

            Repeater {
                model: group.data_?.rows.length ?? 0

                delegate: OptionRow {
                    required property int index
                    readonly property var row: group.data_?.rows[index] ?? null

                    labelWidth: root.labelWidth
                    label: row?.label ?? ""
                    options: row?.options ?? []
                    toggle: row?.toggle ?? false
                    slider: row?.slider ?? false
                    value: row?.value
                    selected: nav.index === group.first + index
                    onSelectRequested: nav.select(group.first + index)
                    onPicked: value => root.picked(row.key, value)
                }
            }
        }
    }

    Hint {
        keys: root.hint
    }
}
