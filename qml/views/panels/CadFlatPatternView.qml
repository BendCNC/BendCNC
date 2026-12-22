import QtQuick
import "../../core/Units.js" as Units
import "../../core/sheetmetal/CadPreviewGeometry.js" as Geometry

// Flat pattern of the loaded CAD file with cutouts and bend lines. The active
// bend is matched by id, never by position: the sequence can be reordered.
Item {
    id: view
    property var cadJson: null
    property var rows: []
    property string activeId: ""
    property bool metric: false
    property bool mini: false
    property real zoom: 1

    readonly property var flat: Geometry.flatPattern(cadJson)
    readonly property real pad: mini ? 10 : 60
    readonly property real pxPerIn: flat
        ? Math.max(0.01, Math.min((width - pad * 2) / Math.max(flat.width, 1e-6),
                                  (height - pad * 2) / Math.max(flat.length, 1e-6))) * zoom : 1

    function px(x) { return width / 2 + (x - (flat.minX + flat.maxX) / 2) * pxPerIn }
    // CAD Y points up; screen Y points down.
    function py(y) { return height / 2 - (y - (flat.minY + flat.maxY) / 2) * pxPerIn }

    readonly property var labels: {
        if (!flat || mini)
            return []
        var out = []
        for (var i = 0; i < flat.bendLines.length; ++i) {
            var line = flat.bendLines[i]
            if (line.segments.length === 0)
                continue
            var row = null
            for (var r = 0; r < rows.length && !row; ++r)
                if (rows[r].partialOf === undefined && Geometry.edgeMatches(line.edge, rows[r].id))
                    row = rows[r]
            var seg = line.segments[Math.floor(line.segments.length / 2)]
            out.push({ x: (px(seg[0].x) + px(seg[1].x)) / 2, y: (py(seg[0].y) + py(seg[1].y)) / 2,
                       active: Geometry.edgeMatches(line.edge, activeId),
                       text: (row ? row.id : line.id) + (row ? " \u00B7 " + row.angle + "\u00B0" : "")
                             + (line.down ? " \u2193" : " \u2191") })
        }
        return out
    }

    clip: true
    onFlatChanged: canvas.requestPaint()
    onActiveIdChanged: canvas.requestPaint()
    onPxPerInChanged: canvas.requestPaint()

    Canvas {
        id: canvas
        anchors.fill: parent
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            var ctx = getContext("2d")
            ctx.reset()
            var flat = view.flat
            if (!flat)
                return
            function trace(pts) {
                ctx.moveTo(view.px(pts[0].x), view.py(pts[0].y))
                for (var k = 1; k < pts.length; ++k)
                    ctx.lineTo(view.px(pts[k].x), view.py(pts[k].y))
                ctx.closePath()
            }
            ctx.beginPath()
            for (var i = 0; i < flat.loops.length; ++i)
                trace(flat.loops[i])
            ctx.fillRule = Qt.OddEvenFill
            ctx.fillStyle = view.mini ? "#E2E8F0" : "#33475B"
            ctx.fill()
            ctx.strokeStyle = view.mini ? "#475569" : "#E2E8F0"
            ctx.lineWidth = view.mini ? 1 : 1.6
            ctx.stroke()
            for (var pass = 0; pass < 2; ++pass) {
                for (var b = 0; b < flat.bendLines.length; ++b) {
                    var line = flat.bendLines[b]
                    var active = Geometry.edgeMatches(line.edge, view.activeId)
                    if (active !== (pass === 1))
                        continue
                    ctx.setLineDash(active ? [] : [6, 4])
                    ctx.lineWidth = active ? 3 : 1.4
                    ctx.strokeStyle = active ? (view.mini ? "#2D83B2" : "#38BDF8")
                        : (line.down ? "#F59E0B" : (view.mini ? "#0891B2" : "#22D3EE"))
                    for (var s = 0; s < line.segments.length; ++s) {
                        ctx.beginPath()
                        ctx.moveTo(view.px(line.segments[s][0].x), view.py(line.segments[s][0].y))
                        ctx.lineTo(view.px(line.segments[s][1].x), view.py(line.segments[s][1].y))
                        ctx.stroke()
                    }
                }
            }
        }
    }

    Repeater {
        model: view.labels
        Rectangle {
            required property var modelData
            x: Math.round(modelData.x - width / 2)
            y: Math.round(modelData.y - height / 2)
            z: modelData.active ? 2 : 1
            width: tag.implicitWidth + 12
            height: 20
            radius: 4
            color: modelData.active ? "#0284C7" : "#1E293B"
            border.color: modelData.active ? "#7DD3FC" : "#475569"
            Text {
                id: tag
                anchors.centerIn: parent
                renderType: Text.NativeRendering
                text: parent.modelData.text
                color: "#FFFFFF"
                font.family: "Consolas"
                font.pixelSize: 11
                font.bold: true
            }
        }
    }

    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 18
        visible: !view.mini && view.flat !== null
        renderType: Text.NativeRendering
        text: !view.flat ? "" : Units.len(view.flat.width, view.metric, 3) + " \u00D7 "
              + Units.len(view.flat.length, view.metric, 3) + "  \u00B7  "
              + qsTr("%1 cutouts").arg(view.flat.cutouts) + "  \u00B7  "
              + qsTr("%1 bend lines").arg(view.flat.bendLines.length)
              + "  \u00B7  " + qsTr("cyan = up, amber = down")
        color: "#CBD5E1"
        font.family: "Consolas"
        font.pixelSize: 11
        font.bold: true
    }

    Text {
        anchors.centerIn: parent
        visible: view.flat === null
        renderType: Text.NativeRendering
        text: qsTr("No flat pattern in this file")
        color: view.mini ? "#64748B" : "#CBD5E1"
        font.pixelSize: view.mini ? 11 : 14
        font.bold: true
    }
}
