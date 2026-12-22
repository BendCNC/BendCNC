import QtQuick
import "../../core/Units.js" as Units
import "../../core/sheetmetal/CadPreviewGeometry.js" as Geometry

// Folded part from sheetMetalGraph: finished, or folded up to the selected
// stroke. Drag to orbit, wheel or buttons to zoom.
Item {
    id: view
    property var cadJson: null
    property var rows: []
    property int step: -1
    property bool upToStep: false
    property bool metric: false
    property real yawDeg: -35
    property real pitchDeg: 30
    property real zoom: 1

    readonly property string activeId: step >= 0 && step < rows.length ? Geometry.rowBendId(rows[step]) : ""
    readonly property var model: Geometry.foldedModel(cadJson, rows, upToStep ? step : -1, activeId)

    function setView(yaw, pitch) {
        yawDeg = yaw
        pitchDeg = pitch
        zoom = 1
    }

    clip: true
    onModelChanged: canvas.requestPaint()
    onYawDegChanged: canvas.requestPaint()
    onPitchDegChanged: canvas.requestPaint()
    onZoomChanged: canvas.requestPaint()

    Canvas {
        id: canvas
        anchors.fill: parent
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            var ctx = getContext("2d")
            ctx.reset()
            var m = view.model
            if (!m)
                return
            var cy = Math.cos(view.yawDeg * Math.PI / 180), sy = Math.sin(view.yawDeg * Math.PI / 180)
            var cp = Math.cos(view.pitchDeg * Math.PI / 180), sp = Math.sin(view.pitchDeg * Math.PI / 180)
            var span = Math.max(Math.hypot(m.size[0], m.size[1], m.size[2]), 1e-4)
            var scale = Math.min(width - 60, height - 90) / span * view.zoom
            function project(v) {
                var x = v[0] - m.center[0], y = v[1] - m.center[1], z = v[2] - m.center[2]
                var depth = sy * x + cy * y
                return [width / 2 + (cy * x - sy * y) * scale,
                        height / 2 - (cp * z - sp * -depth) * scale,
                        sp * -z + cp * depth]
            }
            var light = [0.35, -0.5, 0.8]
            var drawn = m.faces.map(function(face) {
                var rings = face.rings.map(function(ring) { return ring.map(project) })
                var depth = 0, nx = 0, ny = 0, nz = 0, outer = face.rings[0]
                for (var i = 0; i < outer.length; ++i) {
                    var a = outer[i], b = outer[(i + 1) % outer.length]
                    nx += (a[1] - b[1]) * (a[2] + b[2])
                    ny += (a[2] - b[2]) * (a[0] + b[0])
                    nz += (a[0] - b[0]) * (a[1] + b[1])
                    depth += rings[0][i][2]
                }
                var shade = Math.abs(nx * light[0] + ny * light[1] + nz * light[2])
                    / (Math.hypot(nx, ny, nz) || 1)
                return { rings: rings, depth: depth / outer.length, shade: shade, active: face.active, root: face.root }
            })
            drawn.sort(function(a, b) { return b.depth - a.depth })
            for (var d = 0; d < drawn.length; ++d) {
                var item = drawn[d]
                ctx.beginPath()
                for (var r = 0; r < item.rings.length; ++r) {
                    var pts = item.rings[r]
                    ctx.moveTo(pts[0][0], pts[0][1])
                    for (var k = 1; k < pts.length; ++k)
                        ctx.lineTo(pts[k][0], pts[k][1])
                    ctx.closePath()
                }
                var level = (78 + 122 * item.shade) / 255
                ctx.fillStyle = item.active ? Qt.rgba(level * 0.45, level * 0.78, level, 0.94)
                    : item.root ? Qt.rgba(level * 0.56, level * 0.76, level * 0.94, 0.94)
                    : Qt.rgba(level * 0.70, level * 0.78, level * 0.86, 0.94)
                ctx.fillRule = Qt.OddEvenFill
                ctx.fill()
                ctx.strokeStyle = item.active ? "#7DD3FC" : "#E2E8F0"
                ctx.lineWidth = item.active ? 1.8 : 1.1
                ctx.stroke()
            }
            ctx.strokeStyle = "#38BDF8"
            ctx.lineWidth = 3.5
            for (var h = 0; h < m.hinges.length; ++h) {
                var p = project(m.hinges[h][0]), q = project(m.hinges[h][1])
                ctx.beginPath()
                ctx.moveTo(p[0], p[1])
                ctx.lineTo(q[0], q[1])
                ctx.stroke()
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        property real lastX: 0
        property real lastY: 0
        preventStealing: true
        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
        onPressed: function(mouse) { lastX = mouse.x; lastY = mouse.y }
        onPositionChanged: function(mouse) {
            view.yawDeg += (mouse.x - lastX) * 0.55
            view.pitchDeg = Math.max(-85, Math.min(85, view.pitchDeg + (mouse.y - lastY) * 0.55))
            lastX = mouse.x
            lastY = mouse.y
        }
        onWheel: function(wheel) {
            view.zoom = Math.max(0.4, Math.min(4, view.zoom * (wheel.angleDelta.y > 0 ? 1.12 : 0.89)))
        }
    }

    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 18
        visible: view.model !== null
        renderType: Text.NativeRendering
        text: !view.model ? "" : qsTr("Envelope ") + view.model.size.map(function(v) {
            return Units.len(v, view.metric, 2)
        }).join(" \u00D7 ") + "  \u00B7  " + qsTr("%1 panels").arg(view.model.faces.length)
        color: "#CBD5E1"
        font.family: "Consolas"
        font.pixelSize: 11
        font.bold: true
    }

    Text {
        anchors.centerIn: parent
        visible: view.model === null
        renderType: Text.NativeRendering
        text: qsTr("No sheet metal geometry in this file")
        color: "#CBD5E1"
        font.pixelSize: 14
        font.bold: true
    }
}
