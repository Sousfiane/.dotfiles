import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services.hardware
import qs.components.ui

// The screens, left to right, each on or off, and the selected one's resolution, refresh rate, scale, rotation and VRR.
// The choices make a draft, applied in one go (a screen blinks at each mode set), then on trial: without an answer
// Hyprland puts the previous settings back. Its place is changed at once (a row with `pick`): it can't leave the
// screens unreadable. This is where screens are set up: the config names none.
// Shown in its own panel and as a page of the hub's settings.
ColumnLayout {
    id: view
    spacing: 12

    // by output, so it stays the same screen when the list is read again
    property string selected: ""
    readonly property int index: Math.max(0, Displays.list.findIndex(s => s.output === selected))
    readonly property var display: Displays.list[index] ?? null

    function selectScreen(i) {
        const n = Displays.list.length;
        if (n > 0 && !trial)
            selected = Displays.list[(i + n) % n].output;
    }

    readonly property bool trial: Displays.remaining > 0

    // ---------- the draft: { size, rate, scale, transform, vrr }, what differs from the screen's own ----------
    property var draft: ({})
    onSelectedChanged: draft = {}

    readonly property var current: {
        const s = display;
        if (!s || !s.on)
            return null;
        const size = `${s.width}x${s.height}`;
        // the listed rate and scale nearest to what Hyprland reports
        return {
            size: size,
            rate: nearest(ratesOf(size), s.rate) ?? s.rate.toFixed(2),
            scale: nearest(Displays.scalesFor(size), s.scale),
            transform: s.transform,
            vrr: s.vrr
        };
    }
    readonly property var wanted: Object.assign({}, current ?? {}, draft)
    readonly property bool dirty: current !== null && Object.keys(draft).some(k => draft[k] !== current[k])

    function nearest(values, to) {
        return values.reduce((best, v) => best === undefined || Math.abs(v - to) < Math.abs(best - to) ? v : best, undefined);
    }

    function ratesOf(size) {
        return display?.modes.find(m => m.size === size)?.rates ?? [];
    }

    function change(key, value) {
        if (trial || !current)
            return;
        const next = Object.assign({}, draft, {
            [key]: value
        });
        if (key === "size") {
            // the same rate when it has it, else its fastest; the nearest scale it can have
            const rates = ratesOf(value);
            next.rate = rates.find(r => Math.abs(r - wanted.rate) < 0.5) ?? rates[0];
            next.scale = nearest(Displays.scalesFor(value), wanted.scale);
        }
        draft = next;
    }

    function apply() {
        if (!dirty || trial)
            return;
        const w = wanted, c = current, changes = {};
        if (w.size !== c.size || w.rate !== c.rate)
            changes.mode = `${w.size}@${w.rate}`;
        if (w.scale !== c.scale)
            changes.scale = Number(w.scale.toFixed(5));
        for (const key of ["transform", "vrr"])
            if (w[key] !== c[key])
                changes[key] = w[key];
        Displays.set(display, changes);
        draft = {};
    }

    function toggle(s) {
        if (s && !trial)
            Displays.power(s, !s.on);
    }

    // ---------- the rows ----------

    // what a row shows as chosen
    function valueOf(row) {
        return row.pick ? row.value : wanted[row.key];
    }

    function choose(row, value) {
        if (trial)
            return;
        if (row.pick)
            row.pick(value);
        else
            change(row.key, value);
    }

    // set at once, on or off: { key, label, options, value, pick }. Its place, when there's more than one screen.
    readonly property var setupRows: {
        const s = display;
        if (!s)
            return [];
        const out = [];
        if (Displays.list.length > 1)
            out.push({
                key: "place",
                label: "Place",
                options: Displays.list.map((o, i) => ({
                            label: i === 0 ? "1 (left)" : i === Displays.list.length - 1 ? `${i + 1} (right)` : `${i + 1}`,
                            value: i
                        })),
                value: index,
                pick: v => Displays.move(s, v)
            });
        return out;
    }

    readonly property var rows: {
        if (!current)
            return setupRows;
        const out = [
            {
                key: "size",
                label: "Resolution",
                options: display.modes.map(m => ({
                            label: m.size.replace("x", "×"),
                            value: m.size
                        }))
            },
            {
                key: "rate",
                label: "Refresh rate",
                options: ratesOf(wanted.size).map(r => ({
                            label: Number(r) + " Hz",
                            value: r
                        }))
            },
            {
                key: "scale",
                label: "Scale",
                options: Displays.scalesFor(wanted.size).map(s => ({
                            label: Math.round(s * 100) + "%",
                            value: s
                        }))
            },
            {
                key: "transform",
                label: "Rotation",
                options: ["None", "90°", "180°", "270°"].map((l, i) => ({
                            label: l,
                            value: i
                        }))
            }
        ];
        if (display.vrrCapable)
            out.push({
                key: "vrr",
                label: "VRR",
                options: [["Off", 0], ["In fullscreen", 2], ["Always", 1]].map(o => ({
                            label: o[0],
                            value: o[1]
                        }))
            });
        return out.concat(setupRows);
    }

    Selection {
        id: nav
        count: view.rows.length
    }

    // the next choice of the selected row, or the one before
    function step(d) {
        const row = rows[nav.index];
        if (!row)
            return;
        const i = row.options.findIndex(o => o.value === valueOf(row));
        const next = row.options[Math.max(0, Math.min(row.options.length - 1, i + d))];
        if (next && next.value !== valueOf(row))
            choose(row, next.value);
    }

    Keys.onPressed: event => {
        // the number row, by keycode (AZERTY): the screens
        const n = event.nativeScanCode - 10;
        if (n >= 0 && n < Math.min(9, Displays.list.length)) {
            selectScreen(n);
            event.accepted = true;
            return;
        }
        if (nav.navigate(event))
            return;
        switch (event.key) {
        case Qt.Key_Escape:
            // Esc puts a trial back, then drops the draft, then closes
            if (trial)
                Displays.revert();
            else if (dirty)
                draft = {};
            else
                return;
            break;
        case Qt.Key_Tab:
            selectScreen(index + 1);
            break;
        case Qt.Key_Backtab:
            selectScreen(index - 1);
            break;
        case Qt.Key_H:
        case Qt.Key_Left:
            step(-1);
            break;
        case Qt.Key_L:
        case Qt.Key_Right:
            step(1);
            break;
        case Qt.Key_O:
        case Qt.Key_Space:
            if (!event.isAutoRepeat)
                toggle(display);
            break;
        case Qt.Key_M:
            if (display?.on)
                Displays.setMain(display);
            break;
        case Qt.Key_D:
            if (display?.changed && !trial)
                Displays.reset(display);
            break;
        case Qt.Key_Return:
        case Qt.Key_Enter:
            if (event.isAutoRepeat)
                break;
            if (trial)
                Displays.keep();
            else
                apply();
            break;
        default:
            return;
        }
        event.accepted = true;
    }

    PanelHeader {
        icon: Icons.shotMonitor
        title: "Displays"
        subtitle: `${Displays.onCount} of ${Fmt.plural(Displays.list.length, "screen")} on`

        Pill {
            visible: !view.trial && !view.dirty && (view.display?.changed ?? false)
            text: "Default"
            onClicked: Displays.reset(view.display)
        }
        Pill {
            visible: !view.trial && view.dirty
            text: "Discard"
            onClicked: view.draft = {}
        }
        Pill {
            visible: !view.trial && view.dirty
            primary: true
            text: "Apply"
            onClicked: view.apply()
        }
    }

    // ---------- the question ----------
    RowLayout {
        visible: view.trial
        Layout.fillWidth: true
        spacing: 8

        Txt {
            Layout.fillWidth: true
            variant: "row"
            color: Theme.gold
            text: `Keep this? Back as it was in ${Displays.remaining} s`
        }
        Pill {
            text: "Go back"
            onClicked: Displays.revert()
        }
        Pill {
            text: "Keep"
            primary: true
            onClicked: Displays.keep()
        }
    }

    // ---------- the screens ----------
    ColumnLayout {
        Layout.fillWidth: true
        spacing: 4

        Repeater {
            model: Displays.list.length

            delegate: DisplayCard {
                required property int index

                display: Displays.list[index] ?? ({})
                selected: view.index === index
                canToggle: !view.trial && (!display.on || Displays.onCount > 1)
                onSelectRequested: view.selectScreen(index)
                main: display.output === Displays.main
                onMainRequested: Displays.setMain(display)
                onToggled: if (canToggle)
                    view.toggle(display)
            }
        }
    }

    Divider {
        visible: view.rows.length > 0
    }

    // ---------- the selected one's settings ----------
    ColumnLayout {
        visible: view.rows.length > 0
        Layout.fillWidth: true
        spacing: 2
        opacity: view.trial ? 0.4 : 1
        enabled: !view.trial

        Repeater {
            model: view.rows.length

            delegate: OptionRow {
                required property int index
                readonly property var row: view.rows[index] ?? null

                label: row?.label ?? ""
                options: row?.options ?? []
                value: row ? view.valueOf(row) : undefined
                selected: nav.index === index
                onSelectRequested: nav.select(index)
                onPicked: value => view.choose(row, value)
            }
        }
    }

    Hint {
        text: view.trial ? "Enter keep • Esc go back" : !view.current ? "Tab screen • o turn it on • j k setting • h l choice • Esc close" : view.dirty ? "j k setting • h l choice • Enter apply • Esc discard" : "Tab screen • o on/off • m main • j k setting • h l choice" + (view.display?.changed ? " • d default" : "") + " • Esc close"
    }
}
