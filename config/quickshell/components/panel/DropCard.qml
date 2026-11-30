import Quickshell
import QtQuick
import QtQuick.Shapes
import qs.config
import qs.services.shell

// A dropdown's card: one shape that flares out of the bar (concave corners where it meets it) and rounds
// off at the bottom, with a 1px outline. Stuck to a screen edge, that side stays square.
Item {
    id: root

    // "right":  stuck to the right screen edge (square outer corner, no flare there)
    // "left":   stuck to the left screen edge
    // "center": floating, rounded and flared on both sides
    property string edge: "right"

    readonly property color color: Theme.bg           // same as the bar
    readonly property color lineColor: Theme.line     // 1px outline
    readonly property real radius: Theme.radiusLarge   // rounded bottom corners
    readonly property real flare: 14                  // size of the concave corners at the bar

    // children declared inside a DropCard land in the card, on top of the shape
    default property alias content: holder.data

    // what each side actually gets, depending on the edge
    readonly property real fl: edge === "left" ? 0 : flare      // left flare
    readonly property real fr: edge === "right" ? 0 : flare     // right flare
    readonly property real rl: edge === "left" ? 0 : radius     // bottom-left radius
    readonly property real rr: edge === "right" ? 0 : radius    // bottom-right radius

    // room around the card for the line, which is drawn just outside the fill
    readonly property real pad: 2

    // one continuous silhouette, in the shape's own coordinates
    function build(w, h) {
        const ox = pad;
        const x0 = ox + fl;
        const x1 = ox + fl + w;

        let d = `M ${ox} 0`;
        if (fl > 0)
            d += ` A ${fl} ${fl} 0 0 1 ${x0} ${fl}`;
        d += ` L ${x0} ${h - rl}`;
        if (rl > 0)
            d += ` A ${rl} ${rl} 0 0 0 ${x0 + rl} ${h}`;
        d += ` L ${x1 - rr} ${h}`;
        if (rr > 0)
            d += ` A ${rr} ${rr} 0 0 0 ${x1} ${h - rr}`;
        d += ` L ${x1} ${fr}`;
        if (fr > 0)
            d += ` A ${fr} ${fr} 0 0 1 ${x1 + fr} 0`;
        return d;
    }

    function buildLine(w, h) {
        const o = 0.5;
        const ox = pad;
        const x0 = ox + fl;
        const x1 = ox + fl + w;

        let d = fl > 0 ? `M ${ox} ${o}` : `M ${x0 - o} 0`;
        if (fl > 0)
            d += ` A ${fl - o} ${fl - o} 0 0 1 ${x0 - o} ${fl}`;
        d += ` L ${x0 - o} ${h - rl}`;

        if (rl > 0)
            d += ` A ${rl + o} ${rl + o} 0 0 0 ${x0 + rl} ${h + o}`;
        else
            d += ` L ${x0 - o} ${h + o}`;
        d += ` L ${x1 - rr} ${h + o}`;
        if (rr > 0)
            d += ` A ${rr + o} ${rr + o} 0 0 0 ${x1 + o} ${h - rr}`;
        else
            d += ` L ${x1 + o} ${h + o}`;

        d += ` L ${x1 + o} ${fr}`;
        if (fr > 0)
            d += ` A ${fr - o} ${fr - o} 0 0 1 ${x1 + fr} ${o}`;
        return d;
    }

    readonly property string fillPath: build(width, height) + " Z"
    readonly property string linePath: buildLine(width, height)

    Shape {
        x: -root.fl - root.pad
        width: root.fl + root.width + root.fr + 2 * root.pad
        height: root.height + root.pad
        antialiasing: true
        layer.enabled: true
        layer.samples: 4

        // the line: a 2px stroke along the open outline (no top edge),
        // half of it hidden under the fill, leaving an exact 1px line outside
        ShapePath {
            fillColor: "transparent"
            strokeColor: root.lineColor
            strokeWidth: 1
            joinStyle: ShapePath.RoundJoin
            capStyle: ShapePath.FlatCap

            PathSvg {
                path: root.linePath
            }
        }

        // the card itself, painted on top of the stroke
        ShapePath {
            fillColor: root.color
            strokeColor: "transparent"

            PathSvg {
                path: root.fillPath
            }
        }
    }

    Item {
        id: holder
        anchors.fill: parent
    }

    // ---------- tell the bar where this card touches it ----------

    readonly property string screenName: root.QsWindow.window?.screen?.name ?? ""
    readonly property string gapKey: "card" + Math.random()

    // horizontal extent of the card, flares included, on the row `y` px below its top.
    // 0 is the body's left edge, `width` its right edge.
    function extentAt(y) {
        const h = height;
        let left = 0;
        let right = width;

        if (fl > 0 && y < fl)
            left = -fl + Math.sqrt(Math.max(0, fl * fl - (fl - y) * (fl - y)));
        else if (rl > 0 && y > h - rl)
            left = rl - Math.sqrt(Math.max(0, rl * rl - (y - (h - rl)) * (y - (h - rl))));

        if (fr > 0 && y < fr)
            right = width + fr - Math.sqrt(Math.max(0, fr * fr - (fr - y) * (fr - y)));
        else if (rr > 0 && y > h - rr)
            right = width - rr + Math.sqrt(Math.max(0, rr * rr - (y - (h - rr)) * (y - (h - rr))));

        return [left, right];
    }
    // the monitor the gap was last registered on, so it can always be cleared from there,
    // even if the window has since moved or is already gone
    property string reportedScreen: ""

    function clearGap() {
        if (reportedScreen !== "")
            BarState.clearGap(reportedScreen, gapKey);
    }

    function reportGap() {
        if (screenName === "")
            return;

        if (reportedScreen !== "" && reportedScreen !== screenName)
            clearGap();
        reportedScreen = screenName;

        const p = root.mapToItem(null, 0, 0);

        // how far the card has slid up under the bar (0 = fully dropped)
        const slid = Math.max(0, -p.y);

        // fully hidden: the bar's line is complete again, right now
        if (slid >= height) {
            clearGap();
            return;
        }

        // the outline is visible one row below the edge it crosses, so measure there
        const e = extentAt(Math.min(slid + 1, height));
        BarState.setGap(screenName, gapKey, p.x + e[0], p.x + e[1]);
    }

    onScreenNameChanged: reportGap()

    onXChanged: reportGap()
    onWidthChanged: reportGap()
    onHeightChanged: reportGap()

    // the slide animation moves the card's parent, so follow it frame by frame
    Connections {
        target: root.parent

        function onYChanged() {
            root.reportGap();
        }
    }

    Component.onCompleted: Qt.callLater(reportGap)
    Component.onDestruction: clearGap()
}
