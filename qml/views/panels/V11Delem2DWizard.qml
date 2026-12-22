pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../.." as Production

// V11 local QML prototype: Delem-style (DA-58T / DA-66T) 2D Graphical Bend Wizard.
// Designed to expand smoothly from CREATE BEND (864px) to full widescreen (1326px)
// over the Right Panel while designing a multi-bend part.
Rectangle {
    id: wizard
    property var appState: null
    property var dataStore: null
    signal closeRequested()
    signal generateRequested()

    // Step: 1 = DRAW PROFILE, 2 = TOOLING & SEQUENCE, 3 = GENERATE PROGRAM
    property int currentStep: 1

    // Part Properties
    property string partName: "Channel-Hat-12in"
    property int materialIndex: 0
    readonly property var fallbackMaterials: [
        { name: "A36 Mild Steel", kFactor: 0.38, tensile: 60, insideRadiusRule: 0.14, springback: 1.0 },
        { name: "SS304 Stainless", kFactor: 0.42, tensile: 70, insideRadiusRule: 0.20, springback: 3.0 },
        { name: "5052-H32 Aluminum", kFactor: 0.35, tensile: 33, insideRadiusRule: 0.15, springback: 1.0 }
    ]
    readonly property var materials: {
        if (dataStore && dataStore.materials && dataStore.materials.length > 0) {
            var out = []
            for (var i = 0; i < dataStore.materials.length; ++i) {
                var m = dataStore.materials[i]
                var tensPsi = Number(m.materialTensileStrengthPsi || m.tensileStrengthPsi || 60000)
                var rule = Number(m.insideRadiusRuleOfThumb || 0.16)
                out.push({
                    id: m.id || "",
                    name: m.name || "Material",
                    kFactor: Number(m.kFactor || 0.38),
                    tensile: tensPsi / 1000.0,
                    insideRadiusRule: (isFinite(rule) && rule > 0.05 && rule < 0.5) ? rule : 0.16,
                    springback: Number(m.materialSpringback || 1.0)
                })
            }
            return out
        }
        return fallbackMaterials
    }
    property real thickness: 0.0984
    property real bendLength: 12.0
    property string refMode: "outside" // "outside" | "inside"

    // Real BendCNC Tooling Catalog (from dataStore, with real DXF asset catalog fallback)
    property int punchIndex: 0
    readonly property var fallbackPunches: [
        { id: "3924", name: "Extreme Gooseneck 85\u00B0 Punch [3924]", height: 4.531, tipRadius: 0.031, isGooseneck: true, dxfRel: "assets/Punches/Extreme Gooseneck 85\u00B0 Punch [3924].dxf" },
        { id: "8392", name: "Gooseneck 88\u00B0 Punch [8392]", height: 4.530, tipRadius: 0.031, isGooseneck: true, dxfRel: "assets/Punches/Goodeneck 88\u00B0 Punch [8392].dxf" },
        { id: "3169", name: "Acute 30\u00B0 Punch [3169]", height: 4.134, tipRadius: 0.031, isGooseneck: false, dxfRel: "assets/Punches/Acute 30\u00B0 Punch [3169].dxf" },
        { id: "9302", name: "Standard 30\u00B0 Punch [9302]", height: 4.000, tipRadius: 0.031, isGooseneck: false, dxfRel: "assets/Punches/Standart 30\u00B0 Punch [9302].dxf" },
        { id: "2287", name: "Heavy Duty 35\u00B0 Punch [2287]", height: 4.500, tipRadius: 0.063, isGooseneck: false, dxfRel: "assets/Punches/Heavy Duty 35\u00B0 Punch [2287].dxf" }
    ]
    readonly property var punches: {
        if (dataStore && dataStore.punches && dataStore.punches.length > 0) {
            var out = []
            for (var i = 0; i < dataStore.punches.length; ++i) {
                var p = dataStore.punches[i]
                var nm = String(p.name || "Punch")
                var lo = nm.toLowerCase()
                var explicitRad = Number(p.tipRadiusInch || p.punchTipRadiusInch || p.radiusInch || 0)
                var defRad = (lo.indexOf("heavy") >= 0 || lo.indexOf("2287") >= 0 || lo.indexOf("35") >= 0) ? 0.063 : 0.031
                out.push({
                    id: String(p.id || ""),
                    name: nm,
                    height: Number(p.heightInch || p.height || 4.0),
                    tipRadius: (isFinite(explicitRad) && explicitRad > 0) ? explicitRad : defRad,
                    isGooseneck: lo.indexOf("gooseneck") >= 0 || lo.indexOf("goose") >= 0 || String(p.punchProfileType || "").toLowerCase().indexOf("goose") >= 0,
                    dxfRel: resolveToolDxfRel("punch", p.id, nm)
                })
            }
            return out
        }
        return fallbackPunches
    }

    property int dieIndex: 0
    readonly property var fallbackDies: [
        { id: "9858", name: "Acute 16.5mm 30\u00B0 Die [9858]", vOpen: 0.650, minAngle: 30, dxfRel: "assets/Dies/Acute 16.5mm 30\u00B0 Die [9858].dxf" },
        { id: "9355", name: "Acute 26mm 30\u00B0 Die [9355]", vOpen: 1.024, minAngle: 30, dxfRel: "assets/Dies/Acute 26mm 30\u00B0 Die [9355].dxf" },
        { id: "5623", name: "Acute 8mm 30\u00B0 Die [5623]", vOpen: 0.315, minAngle: 30, dxfRel: "assets/Dies/Acute 8mm 30\u00B0 Die [5623].dxf" },
        { id: "2285", name: "Acute 26mm 35\u00B0 Die [2285]", vOpen: 1.024, minAngle: 35, dxfRel: "assets/Dies/Acute 26mm 35\u00B0 Die [2285].dxf" },
        { id: "4387", name: "Standard 4-Way Die [4387]", vOpen: 0.630, minAngle: 85, dxfRel: "assets/Dies/Standart 4-Way Die [4387].dxf" }
    ]
    readonly property var dies: {
        if (dataStore && dataStore.dies && dataStore.dies.length > 0) {
            var out = []
            for (var i = 0; i < dataStore.dies.length; ++i) {
                var d = dataStore.dies[i]
                var nm = String(d.name || "Die")
                out.push({
                    id: String(d.id || ""),
                    name: nm,
                    vOpen: Number(d.vdieOpeningInch || d.vOpeningInch || d.vOpening || 0.630),
                    minAngle: Number(d.dieAngleDegree || 30.0),
                    height: Number(d.heightInch || d.height || 1.870),
                    dxfRel: resolveToolDxfRel("die", d.id, nm)
                })
            }
            return out
        }
        return fallbackDies
    }

    // =========================================================================
    // Real DXF / BCG Asset Loader (uses C++ fileIo.read() transparent .bcg)
    // =========================================================================
    property var dxfCache: ({})

    function resolveToolDxfRel(kind, idVal, nameVal) {
        var combined = (String(idVal || "") + " " + String(nameVal || "")).toLowerCase()
        if (kind === "punch") {
            if (combined.indexOf("3924") >= 0 || combined.indexOf("extreme") >= 0)
                return "assets/Punches/Extreme Gooseneck 85\u00B0 Punch [3924].dxf"
            if (combined.indexOf("8392") >= 0 || combined.indexOf("gooseneck") >= 0)
                return "assets/Punches/Goodeneck 88\u00B0 Punch [8392].dxf"
            if (combined.indexOf("3169") >= 0 || combined.indexOf("acute") >= 0)
                return "assets/Punches/Acute 30\u00B0 Punch [3169].dxf"
            if (combined.indexOf("2287") >= 0 || combined.indexOf("heavy") >= 0)
                return "assets/Punches/Heavy Duty 35\u00B0 Punch [2287].dxf"
            if (combined.indexOf("9302") >= 0 || combined.indexOf("standard") >= 0 || combined.indexOf("standart") >= 0)
                return "assets/Punches/Standart 30\u00B0 Punch [9302].dxf"
            return "assets/Punches/Standart 30\u00B0 Punch [9302].dxf"
        }
        if (kind === "die") {
            if (combined.indexOf("9858") >= 0 || combined.indexOf("16.5") >= 0)
                return "assets/Dies/Acute 16.5mm 30\u00B0 Die [9858].dxf"
            if (combined.indexOf("9355") >= 0 || combined.indexOf("26mm 30") >= 0)
                return "assets/Dies/Acute 26mm 30\u00B0 Die [9355].dxf"
            if (combined.indexOf("5623") >= 0 || combined.indexOf("8mm") >= 0)
                return "assets/Dies/Acute 8mm 30\u00B0 Die [5623].dxf"
            if (combined.indexOf("2285") >= 0 || combined.indexOf("26mm 35") >= 0)
                return "assets/Dies/Acute 26mm 35\u00B0 Die [2285].dxf"
            if (combined.indexOf("4387") >= 0 || combined.indexOf("4-way") >= 0 || combined.indexOf("4 way") >= 0)
                return "assets/Dies/Standart 4-Way Die [4387].dxf"
            return "assets/Dies/Acute 16.5mm 30\u00B0 Die [9858].dxf"
        }
        return ""
    }

    function readAssetText(relPath) {
        if (!relPath || typeof fileIo === "undefined" || fileIo === null)
            return ""
        var candidates = [relPath]
        if (typeof fileIo.appDir === "function") {
            var base = String(fileIo.appDir() || "")
            if (base.length > 0) {
                candidates.push(base + "/" + relPath)
                candidates.push(base + "/../" + relPath)
            }
        }
        for (var i = 0; i < candidates.length; ++i) {
            try {
                var txt = fileIo.read(candidates[i])
                if (txt && txt.length > 0)
                    return txt
            } catch (e) {}
        }
        return ""
    }

    function loadDxfModel(relPath) {
        if (!relPath) return null
        if (dxfCache[relPath] !== undefined) return dxfCache[relPath]
        var text = readAssetText(relPath)
        if (!text) {
            dxfCache[relPath] = null
            return null
        }
        var tokens = text.split(/\r?\n/)
        var lines = [], polylines = [], arcs = [], circles = []
        var bounds = { minX: Infinity, maxX: -Infinity, minY: Infinity, maxY: -Infinity }
        function inc(x, y) {
            bounds.minX = Math.min(bounds.minX, x); bounds.maxX = Math.max(bounds.maxX, x)
            bounds.minY = Math.min(bounds.minY, y); bounds.maxY = Math.max(bounds.maxY, y)
        }
        function collect(start) {
            var vals = ({}), next = start
            for (; next < tokens.length - 1; next += 2) {
                var c = String(tokens[next]).trim(), v = String(tokens[next + 1]).trim()
                if (c === "0") break
                if (!vals[c]) vals[c] = []
                vals[c].push(v)
            }
            return { vals: vals, next: next }
        }
        function num(vals, k, fb) {
            if (!vals[k] || !vals[k].length) return fb
            var n = Number(vals[k][0])
            return isFinite(n) ? n : fb
        }
        for (var i = 0; i < tokens.length - 1; i += 2) {
            if (String(tokens[i]).trim() !== "0") continue
            var t = String(tokens[i + 1]).trim()
            if (t === "LINE") {
                var b = collect(i + 2); i = b.next - 2
                var x1 = num(b.vals, "10", NaN), y1 = num(b.vals, "20", NaN)
                var x2 = num(b.vals, "11", NaN), y2 = num(b.vals, "21", NaN)
                if (isFinite(x1) && isFinite(y1) && isFinite(x2) && isFinite(y2)) {
                    lines.push({ x1: x1, y1: y1, x2: x2, y2: y2 }); inc(x1, y1); inc(x2, y2)
                }
            } else if (t === "ARC") {
                var ab = collect(i + 2); i = ab.next - 2
                var ax = num(ab.vals, "10", NaN), ay = num(ab.vals, "20", NaN), ar = num(ab.vals, "40", NaN)
                if (isFinite(ax) && isFinite(ay) && isFinite(ar) && ar > 0) {
                    arcs.push({ cx: ax, cy: ay, r: ar, a0: num(ab.vals, "50", 0), a1: num(ab.vals, "51", 0) })
                    inc(ax - ar, ay - ar); inc(ax + ar, ay + ar)
                }
            } else if (t === "CIRCLE") {
                var cb = collect(i + 2); i = cb.next - 2
                var cx0 = num(cb.vals, "10", NaN), cy0 = num(cb.vals, "20", NaN), cr = num(cb.vals, "40", NaN)
                if (isFinite(cx0) && isFinite(cy0) && isFinite(cr) && cr > 0) {
                    circles.push({ cx: cx0, cy: cy0, r: cr }); inc(cx0 - cr, cy0 - cr); inc(cx0 + cr, cy0 + cr)
                }
            } else if (t === "LWPOLYLINE") {
                var pStart = i + 2, pb = collect(pStart); i = pb.next - 2
                var pts = [], cur = null
                for (var pt = pStart; pt < pb.next; pt += 2) {
                    var pc = String(tokens[pt]).trim(), pv = Number(tokens[pt + 1])
                    if (pc === "10") {
                        if (cur && isFinite(cur.x) && isFinite(cur.y)) pts.push(cur)
                        cur = { x: pv, y: NaN }
                    } else if (pc === "20" && cur) {
                        cur.y = pv
                    }
                }
                if (cur && isFinite(cur.x) && isFinite(cur.y)) pts.push(cur)
                var closed = (Math.floor(num(pb.vals, "70", 0)) & 1) === 1
                if (pts.length > 1) {
                    for (var k = 0; k < pts.length; ++k) inc(pts[k].x, pts[k].y)
                    polylines.push({ points: pts, closed: closed })
                }
            }
        }
        if (!isFinite(bounds.minX)) {
            dxfCache[relPath] = null
            return null
        }
        var model = { lines: lines, polylines: polylines, arcs: arcs, circles: circles, bounds: bounds }
        dxfCache[relPath] = model
        return model
    }

    function findPunchTipX(model) {
        if (!model || !model.bounds) return 0
        var b = model.bounds
        var tol = Math.max(0.02, (b.maxY - b.minY) * 0.03)
        var sumX = 0, count = 0
        function checkPt(x, y) {
            if (y <= b.minY + tol) { sumX += x; count++ }
        }
        for (var p = 0; p < model.polylines.length; ++p) {
            var pts = model.polylines[p].points || []
            for (var k = 0; k < pts.length; ++k) checkPt(pts[k].x, pts[k].y)
        }
        for (var l = 0; l < model.lines.length; ++l) {
            checkPt(model.lines[l].x1, model.lines[l].y1)
            checkPt(model.lines[l].x2, model.lines[l].y2)
        }
        return count > 0 ? (sumX / count) : (b.minX + b.maxX) / 2
    }

    function drawDxfInCanvas(ctx, model, worldX, worldY, anchorX, anchorY, scale, strokeCol, fillCol, flipX) {
        if (!model) return false
        var dirX = flipX ? -1 : 1
        var sx = function(lx) { return worldX + (lx - anchorX) * scale * dirX }
        var sy = function(ly) { return worldY - (ly - anchorY) * scale }
        ctx.strokeStyle = strokeCol
        ctx.lineWidth = 1.6
        ctx.lineCap = "round"
        ctx.lineJoin = "round"

        for (var p = 0; p < model.polylines.length; ++p) {
            var poly = model.polylines[p]
            if (!poly.points || poly.points.length < 2) continue
            ctx.beginPath()
            ctx.moveTo(sx(poly.points[0].x), sy(poly.points[0].y))
            for (var k = 1; k < poly.points.length; ++k)
                ctx.lineTo(sx(poly.points[k].x), sy(poly.points[k].y))
            if (poly.closed) {
                ctx.closePath()
                if (fillCol) { ctx.fillStyle = fillCol; ctx.fill() }
            }
            ctx.stroke()
        }
        for (var l = 0; l < model.lines.length; ++l) {
            var ln = model.lines[l]
            ctx.beginPath()
            ctx.moveTo(sx(ln.x1), sy(ln.y1))
            ctx.lineTo(sx(ln.x2), sy(ln.y2))
            ctx.stroke()
        }
        for (var a = 0; a < model.arcs.length; ++a) {
            var ar = model.arcs[a]
            var steps = 16
            var a0 = ar.a0 * Math.PI / 180
            var a1 = ar.a1 * Math.PI / 180
            while (a1 <= a0) a1 += Math.PI * 2
            ctx.beginPath()
            for (var s = 0; s <= steps; ++s) {
                var ang = a0 + (a1 - a0) * (s / steps)
                var px = sx(ar.cx + ar.r * Math.cos(ang))
                var py = sy(ar.cy + ar.r * Math.sin(ang))
                if (s === 0) ctx.moveTo(px, py)
                else ctx.lineTo(px, py)
            }
            ctx.stroke()
        }
        for (var c = 0; c < model.circles.length; ++c) {
            var ci = model.circles[c]
            ctx.beginPath()
            ctx.arc(sx(ci.cx), sy(ci.cy), ci.r * scale, 0, Math.PI * 2)
            ctx.stroke()
        }
        return true
    }

    // 2D Profile Model: flanges (N+1) and bends (N)
    // Each flange: { len: real }
    // Each bend:   { angle: real (included angle 30..170), dir: "up"|"down" }
    property var flanges: [
        { len: 1.00 },
        { len: 1.50 },
        { len: 2.50 },
        { len: 1.50 },
        { len: 1.00 }
    ]
    property var bends: [
        { angle: 90.0, dir: "down" },
        { angle: 90.0, dir: "up" },
        { angle: 90.0, dir: "up" },
        { angle: 90.0, dir: "down" }
    ]
    property int selectedFlange: 2
    property int selectedBend: 1
    property string step1SelectionKind: "flange" // "flange" | "bend"
    property string activeDrawEnd: "end" // "start" | "end" (which open tip holds the red dot)
    property real baseHeadingRad: 0.0
    property bool touchDrawEnabled: true
    property var undoStack: []
    property var redoStack: []

    function captureProfileSnapshot() {
        var fCopy = []
        for (var i = 0; i < flanges.length; ++i)
            fCopy.push(Object.assign({}, flanges[i]))
        var bCopy = []
        for (var j = 0; j < bends.length; ++j)
            bCopy.push(Object.assign({}, bends[j]))
        return {
            flanges: fCopy,
            bends: bCopy,
            baseHeadingRad: baseHeadingRad,
            activeDrawEnd: activeDrawEnd,
            selectedFlange: selectedFlange,
            selectedBend: selectedBend,
            step1SelectionKind: step1SelectionKind
        }
    }

    function pushUndoSnapshot() {
        var st = undoStack.slice()
        st.push(captureProfileSnapshot())
        if (st.length > 40)
            st.shift()
        undoStack = st
        redoStack = []
    }

    function restoreProfileSnapshot(snap) {
        if (!snap) return
        baseHeadingRad = Number(snap.baseHeadingRad || 0.0)
        activeDrawEnd = String(snap.activeDrawEnd || "end")
        flanges = snap.flanges ? snap.flanges.slice() : [{ len: 2.00 }]
        bends = snap.bends ? snap.bends.slice() : []
        selectedFlange = Math.max(0, Math.min(Number(snap.selectedFlange || 0), flanges.length - 1))
        selectedBend = bends.length > 0 ? Math.max(0, Math.min(Number(snap.selectedBend || 0), bends.length - 1)) : 0
        step1SelectionKind = String(snap.step1SelectionKind || "flange")
        stepOverrides = ({})
        autoComputeSequence()
    }

    function undoProfile() {
        if (undoStack.length === 0) return
        var r = redoStack.slice()
        r.push(captureProfileSnapshot())
        if (r.length > 40)
            r.shift()
        redoStack = r
        var u = undoStack.slice()
        var prev = u.pop()
        undoStack = u
        restoreProfileSnapshot(prev)
    }

    function redoProfile() {
        if (redoStack.length === 0) return
        var u = undoStack.slice()
        u.push(captureProfileSnapshot())
        if (u.length > 40)
            u.shift()
        undoStack = u
        var r = redoStack.slice()
        var next = r.pop()
        redoStack = r
        restoreProfileSnapshot(next)
    }

    // Touch Numeric Keypad, Touch Text Keyboard & Material Picker Overlay State
    property bool keypadOpen: false
    property bool textKeyboardOpen: false
    property string textKeyboardText: ""
    property bool textKeyboardShift: true
    property bool materialPickerOpen: false
    property string keypadTarget: "" // "thickness" | "width" | "flange" | "angle"
    property string keypadTitle: ""
    property string keypadUnit: "\""
    property string keypadText: ""
    property real keypadMin: 0.01
    property real keypadMax: 100.0
    property var keypadPresets: []

    function openKeypad(target) {
        keypadTarget = target
        if (target === "thickness") {
            keypadTitle = qsTr("MATERIAL THICKNESS")
            keypadUnit = "in"
            keypadText = Number(thickness).toFixed(4)
            keypadMin = 0.015
            keypadMax = 0.500
            keypadPresets = [
                { lbl: "16ga (0.060\")", val: 0.0598 },
                { lbl: "14ga (0.075\")", val: 0.0747 },
                { lbl: "12ga (0.105\")", val: 0.1046 },
                { lbl: "11ga (0.120\")", val: 0.1196 },
                { lbl: "3/16\" (0.188\")", val: 0.1875 }
            ]
        } else if (target === "width") {
            keypadTitle = qsTr("PART BEND WIDTH")
            keypadUnit = "in"
            keypadText = Number(bendLength).toFixed(2)
            keypadMin = 0.5
            keypadMax = 96.0
            keypadPresets = [
                { lbl: "6.0\"", val: 6.0 },
                { lbl: "12.0\"", val: 12.0 },
                { lbl: "24.0\"", val: 24.0 },
                { lbl: "36.0\"", val: 36.0 },
                { lbl: "48.0\"", val: 48.0 }
            ]
        } else if (target === "flange") {
            var curF = flanges[Math.min(selectedFlange, flanges.length - 1)]
            var curRef = flangeRef(selectedFlange)
            keypadTitle = qsTr("FLANGE F%1 (%2)").arg(selectedFlange + 1).arg(curRef.toUpperCase())
            keypadUnit = "in"
            keypadText = Number(curF ? curF.len : 1.0).toFixed(3)
            keypadMin = 0.25
            keypadMax = 24.0
            keypadPresets = [
                { lbl: "0.75\"", val: 0.75 },
                { lbl: "1.00\"", val: 1.00 },
                { lbl: "1.50\"", val: 1.50 },
                { lbl: "2.00\"", val: 2.00 },
                { lbl: "3.00\"", val: 3.00 }
            ]
        } else if (target === "angle") {
            var curB = bends[Math.min(selectedBend, bends.length - 1)]
            keypadTitle = qsTr("BEND B%1 ANGLE").arg(selectedBend + 1)
            keypadUnit = "\u00B0"
            keypadText = Number(curB ? curB.angle : 90.0).toFixed(1)
            keypadMin = 30.0
            keypadMax = 170.0
            keypadPresets = [
                { lbl: "45\u00B0", val: 45.0 },
                { lbl: "60\u00B0", val: 60.0 },
                { lbl: "90\u00B0", val: 90.0 },
                { lbl: "120\u00B0", val: 120.0 },
                { lbl: "135\u00B0", val: 135.0 }
            ]
        } else if (target === "stepX") {
            var autoX = backgaugeMetricsForStep(keypadStepIdx).x
            var curX = backgaugeXForStep(keypadStepIdx)
            keypadTitle = qsTr("STEP %1 BACKGAUGE X (MANUAL)").arg(keypadStepIdx + 1)
            keypadUnit = "in"
            keypadText = Number(curX).toFixed(3)
            keypadMin = 0.25
            keypadMax = 24.0
            keypadPresets = [
                { lbl: "AUTO (" + autoX.toFixed(2) + "\")", val: -9999 },
                { lbl: "-0.10\"", val: Math.max(0.25, curX - 0.10) },
                { lbl: "+0.10\"", val: curX + 0.10 },
                { lbl: "+0.25\"", val: curX + 0.25 }
            ]
        } else if (target === "stepR") {
            var autoR = backgaugeMetricsForStep(keypadStepIdx).r
            var curR = backgaugeRForStep(keypadStepIdx)
            keypadTitle = qsTr("STEP %1 BACKGAUGE R (MANUAL)").arg(keypadStepIdx + 1)
            keypadUnit = "in"
            keypadText = Number(curR).toFixed(3)
            keypadMin = -2.50
            keypadMax = 2.50
            keypadPresets = [
                { lbl: "AUTO (" + autoR.toFixed(2) + "\")", val: -9999 },
                { lbl: "0.00\"", val: 0.0 },
                { lbl: "-0.25\"", val: -0.25 },
                { lbl: "-0.50\"", val: -0.50 },
                { lbl: "+0.50\"", val: 0.50 }
            ]
        } else if (target === "bumpRadius") {
            var cb = bends[Math.min(selectedBend, bends.length - 1)]
            keypadTitle = qsTr("BUMP B%1 TARGET RADIUS").arg(selectedBend + 1)
            keypadUnit = "in"
            keypadText = Number(cb && cb.bumpRadius ? cb.bumpRadius : 0.75).toFixed(2)
            keypadMin = 0.25
            keypadMax = 6.0
            keypadPresets = [
                { lbl: "0.50\"", val: 0.50 },
                { lbl: "0.75\"", val: 0.75 },
                { lbl: "1.00\"", val: 1.00 },
                { lbl: "1.50\"", val: 1.50 },
                { lbl: "2.00\"", val: 2.00 }
            ]
        }
        keypadOpen = true
    }

    function openStepKeypad(target, stepIdx) {
        keypadStepIdx = stepIdx
        openKeypad(target)
    }

    function applyKeypadValue(val) {
        var n = Number(val)
        if (!isFinite(n)) return
        if ((keypadTarget === "stepX" || keypadTarget === "stepR") && n < -9000) {
            // Reset to AUTO planner value
            var nextOv = Object.assign({}, stepOverrides)
            if (nextOv[keypadStepIdx]) {
                var entry = Object.assign({}, nextOv[keypadStepIdx])
                if (keypadTarget === "stepX") delete entry.x
                if (keypadTarget === "stepR") delete entry.r
                if (entry.x === undefined && entry.r === undefined) delete nextOv[keypadStepIdx]
                else nextOv[keypadStepIdx] = entry
            }
            stepOverrides = nextOv
            keypadOpen = false
            return
        }
        n = Math.max(keypadMin, Math.min(keypadMax, n))
        if (keypadTarget === "thickness") {
            thickness = Math.round(n * 10000) / 10000
        } else if (keypadTarget === "width") {
            bendLength = Math.round(n * 100) / 100
        } else if (keypadTarget === "flange") {
            var nf = flanges.slice()
            var fi = Math.min(selectedFlange, nf.length - 1)
            nf[fi] = { len: Math.round(n * 1000) / 1000, ref: flangeRef(fi) }
            flanges = nf
        } else if (keypadTarget === "angle" && bends.length > 0) {
            var nb = bends.slice()
            var bi = Math.min(selectedBend, nb.length - 1)
            nb[bi] = Object.assign({}, nb[bi], { angle: Math.round(n * 10) / 10 })
            bends = nb
        } else if (keypadTarget === "bumpRadius" && bends.length > 0) {
            var nbb = bends.slice()
            var bbi = Math.min(selectedBend, nbb.length - 1)
            var rad = Math.round(n * 100) / 100
            var hits = Math.max(3, Math.min(12, Math.round(rad * 6)))
            nbb[bbi] = Object.assign({}, nbb[bbi], { bendType: "bump", bumpRadius: rad, bumpSteps: hits })
            bends = nbb
        } else if (keypadTarget === "stepX" || keypadTarget === "stepR") {
            var ov = Object.assign({}, stepOverrides)
            var cur = ov[keypadStepIdx] ? Object.assign({}, ov[keypadStepIdx]) : ({})
            if (keypadTarget === "stepX") cur.x = Math.round(n * 1000) / 1000
            else cur.r = Math.round(n * 1000) / 1000
            ov[keypadStepIdx] = cur
            stepOverrides = ov
        }
        keypadOpen = false
    }

    // Per-flange Outside / Inside reference helpers (live from thickness & adjacent bend angles)
    function flangeRef(idx) {
        if (idx < 0 || idx >= flanges.length || !flanges[idx]) return refMode
        return (flanges[idx].ref === "inside" || flanges[idx].ref === "outside") ? flanges[idx].ref : refMode
    }

    function flangeWallOffset(idx) {
        var offset = 0
        if (idx > 0 && idx - 1 < bends.length) {
            var thL = Math.max(5, Math.min(165, 180 - Number(bends[idx - 1].angle || 90))) * Math.PI / 180
            offset += thickness * Math.tan(thL / 2)
        }
        if (idx < bends.length) {
            var thR = Math.max(5, Math.min(165, 180 - Number(bends[idx].angle || 90))) * Math.PI / 180
            offset += thickness * Math.tan(thR / 2)
        }
        return offset
    }

    function flangeOutsideLen(idx) {
        if (idx < 0 || idx >= flanges.length) return 1.0
        var v = Number(flanges[idx].len || 1.0)
        return flangeRef(idx) === "outside" ? v : (v + flangeWallOffset(idx))
    }

    function flangeInsideLen(idx) {
        if (idx < 0 || idx >= flanges.length) return 1.0
        var v = Number(flanges[idx].len || 1.0)
        return Math.max(0.05, flangeRef(idx) === "inside" ? v : (v - flangeWallOffset(idx)))
    }

    function setFlangeRef(idx, newRef) {
        if (idx < 0 || idx >= flanges.length) return
        if (flangeRef(idx) === newRef) return
        var converted = (newRef === "inside") ? flangeInsideLen(idx) : flangeOutsideLen(idx)
        var nf = flanges.slice()
        nf[idx] = { len: Math.max(0.10, Math.round(converted * 1000) / 1000), ref: newRef }
        flanges = nf
    }

    function setAllFlangesRef(newRef) {
        refMode = newRef
        var nf = []
        for (var i = 0; i < flanges.length; ++i) {
            var converted = (newRef === "inside") ? flangeInsideLen(i) : flangeOutsideLen(i)
            nf.push({ len: Math.max(0.10, Math.round(converted * 1000) / 1000), ref: newRef })
        }
        flanges = nf
    }

    // Sequence Model: array of { bendIdx: int, flipped: bool (punch 180 deg) }
    property var sequence: [
        { bendIdx: 0, flipped: false },
        { bendIdx: 3, flipped: false },
        { bendIdx: 1, flipped: false },
        { bendIdx: 2, flipped: false }
    ]
    property int activeSeqStep: {
        for (var arg of Qt.application.arguments) {
            if (arg.indexOf("--modal-preview-wizard-seq=") === 0)
                return Math.max(0, parseInt(arg.substring("--modal-preview-wizard-seq=".length), 10) || 0)
        }
        return 0
    }
    property bool simAtDepth: Qt.application.arguments.indexOf("--modal-preview-wizard-depth=1") >= 0
    // Optional per-step manual X / R overrides: { [stepIdx]: { x: real, r: real } }
    property var stepOverrides: ({})
    property int keypadStepIdx: 0
    property string simViewMode: {
        for (var arg of Qt.application.arguments) {
            if (arg.indexOf("--modal-preview-wizard-view=") === 0)
                return arg.substring("--modal-preview-wizard-view=".length)
        }
        return "2D"
    }
    property string tagStyleMode: {
        for (var arg of Qt.application.arguments) {
            if (arg.indexOf("--modal-preview-tag-style=") === 0)
                return arg.substring("--modal-preview-tag-style=".length).toUpperCase()
        }
        return "HYBRID" // "CLASSIC" | "STENCIL" | "EDGE" | "HYBRID"
    }
    property bool wizardTagsVisible: true
    property var livePartGeomRef: null
    property var liveView3DRef: null
    property var livePunchNodeRef: null
    property var livePartModelRef: null
    property string liveCameraOrientation: "ISO_TOP_LEFT"
    property bool simPlaying: false
    property string generatedBanner: ""

    // Live compiled bends array fed directly into Production.RunExecutionCanvas + LiveScene3D!
    readonly property var compiledProgramBends: {
        var out = []
        var pObj = punches[Math.min(punchIndex, punches.length - 1)] || { id: "", name: "" }
        var dObj = dies[Math.min(dieIndex, dies.length - 1)] || { id: "", name: "", vOpen: 0.63 }
        var mObj = materials[Math.min(materialIndex, materials.length - 1)] || { name: "A36 Mild Steel" }
        for (var i = 0; i < sequence.length; ++i) {
            var st = sequence[i]
            var b = bends[Math.min(st.bendIdx, bends.length - 1)] || { angle: 90, dir: "up" }
            var bgX = backgaugeXForStep(i)
            var bgR = backgaugeRForStep(i)
            out.push({
                name: "B" + (i + 1),
                punch: pObj.name,
                punchId: pObj.id,
                die: dObj.name,
                dieId: dObj.id,
                vdieValue: Number(dObj.vOpen || 0.63),
                angle: Number(b.angle || 90),
                desiredBendAngle: Number(b.angle || 90),
                thickness: Number(thickness || 0.0984),
                width: Number(bendLength || 12.0),
                bendLength: Number(bendLength || 12.0),
                x: bgX,
                backGaugeXPosition: bgX,
                r: bgR,
                backGaugeRPosition: bgR,
                tonnage: estTonnage,
                speed: 100,
                material: mObj.name,
                unfoldPlanned: true,
                unfoldPunchMirror: st.flipped === true
            })
        }
        return out
    }

    readonly property var compiledSelectedBend: {
        if (compiledProgramBends.length === 0) return ({})
        return compiledProgramBends[Math.min(activeSeqStep, compiledProgramBends.length - 1)]
    }

    // Compiles our live 2D profile (flanges + bends + sequence) into a 100%
    // spec-compliant V5 sheetMetalGraph preview JSON consumed directly by
    // Production.RunExecutionCanvas and LiveScene3D (Qt Quick 3D)!
    readonly property string compiledPreviewJson: {
        var W = Math.max(1.0, Number(bendLength || 12.0))
        // Compute flat strip spans [y0, y1] for each flange using true outside lengths
        var yCuts = [0.0]
        var acc = 0.0
        for (var i = 0; i < flanges.length; ++i) {
            var segLen = Math.max(0.25, flangeOutsideLen(i))
            if (i > 0) segLen -= bendDeduction(Number(bends[i - 1].angle || 90), bends[i - 1]) * 0.5
            if (i < bends.length) segLen -= bendDeduction(Number(bends[i].angle || 90), bends[i]) * 0.5
            acc += Math.max(0.2, segLen)
            yCuts.push(Math.round(acc * 10000) / 10000)
        }
        var L = yCuts[yCuts.length - 1]
        var totalArea = W * L

        // Map profile bend index -> 1-based sequence order
        var seqOrderByBend = []
        for (var k = 0; k < bends.length; ++k) seqOrderByBend.push(k + 1)
        for (var s = 0; s < sequence.length; ++s) {
            var bIdx = sequence[s].bendIdx
            if (bIdx >= 0 && bIdx < seqOrderByBend.length)
                seqOrderByBend[bIdx] = s + 1
        }

        // Build V5 Panels (P0 = root, P1..PN chained along Y)
        var panels = []
        for (var pi = 0; pi < flanges.length; ++pi) {
            var y0 = yCuts[pi], y1 = yCuts[pi + 1]
            var ownerId = pi === 0 ? null : ("B" + seqOrderByBend[pi - 1])
            panels.push({
                panelId: "P" + pi,
                parentPanelId: pi === 0 ? null : ("P" + (pi - 1)),
                ownerBendId: ownerId,
                geometryAuthority: "planar-subdivision-v5",
                outerLoop: [
                    { x_in: 0, y_in: y0 },
                    { x_in: W, y_in: y0 },
                    { x_in: W, y_in: y1 },
                    { x_in: 0, y_in: y1 }
                ],
                holeLoops: []
            })
        }

        // Build V5 BendEdges (tree edges P_i -> P_{i+1}) & preview bends[]
        var bendEdges = []
        var outBends = []
        for (var bi = 0; bi < bends.length; ++bi) {
            var b = bends[bi] || { angle: 90, dir: "up" }
            var seqNum = seqOrderByBend[bi]
            var bId = "B" + seqNum
            var ySplit = yCuts[bi + 1]
            var incDeg = Math.max(20, Math.min(175, Number(b.angle || 90)))
            var foldDeg = Math.max(5, Math.min(160, 180 - incDeg))
            var dirStr = b.dir === "down" ? "DOWN" : "UP"
            var hStart = { x_in: 0, y_in: ySplit }
            var hEnd = { x_in: W, y_in: ySplit }
            var bIr = bendInsideRadius(b)
            var bandRadiusIn = Math.max(0.025, Math.min(bIr, Number(thickness || 0.0984) * 1.25))
            bendEdges.push({
                bendId: bId,
                sourceBendId: bId,
                operationRelationCount: 1,
                operationRelationIndex: 0,
                parentPanelId: "P" + bi,
                childPanelId: "P" + (bi + 1),
                hingeStart: hStart,
                hingeEnd: hEnd,
                hingeSegments: [[hStart, hEnd]],
                sequenceHint: seqNum,
                bendAngleDegrees: incDeg,
                foldAngleDegrees: foldDeg,
                insideRadius_in: bandRadiusIn,
                thickness_in: Number(thickness || 0.0984),
                kFactor: kFactor,
                childSideSign: 1,
                direction: dirStr
            })
            var leftLeg = ySplit
            var rightLeg = Math.max(0.05, L - ySplit)
            // Planner operator-support rule (sequence-operator-support.mjs):
            // Larger branch (majorBranch) MUST face the operator (+X in LIVE),
            // smaller branch (minorBranch) goes to the backgauge (-X in LIVE).
            var gaugeSide = (leftLeg <= rightLeg) ? "NEG" : "POS"
            var bgX = backgaugeXForStep(seqNum - 1)
            outBends.push({
                id: bId,
                name: bId,
                sequence: seqNum,
                axis: "X",
                angle_deg: incDeg,
                angle: incDeg,
                direction: dirStr,
                closest_side: gaugeSide,
                closestSide: gaugeSide,
                contourLeftLegFlat_in: Math.round(leftLeg * 10000) / 10000,
                contourRightLegFlat_in: Math.round(rightLeg * 10000) / 10000,
                contourSpanStartX_in: 0.0,
                contourSpanEndX_in: L,
                thickness_in: Number(thickness || 0.0984),
                bend_radius_in: insideRadius,
                length_in: W,
                start_x_in: 0,
                start_y_in: ySplit,
                end_x_in: W,
                end_y_in: ySplit,
                mid_x_in: W / 2,
                mid_y_in: ySplit,
                reference_distance_in: bgX,
                reference_type: "EDGE"
            })
        }
        outBends.sort(function(a, c) { return a.sequence - c.sequence })

        var outerLoop = [
            { x_in: 0, y_in: 0 },
            { x_in: W, y_in: 0 },
            { x_in: W, y_in: L },
            { x_in: 0, y_in: L }
        ]
        return JSON.stringify({
            programName: partName,
            topologySchemaVersion: 5,
            generator: {
                id: "com.bendcnc.export",
                version: "1.1.0",
                revision: "2026-08-06-compound-operation-relations-v5",
                topologySchemaVersion: 5
            },
            flatPattern: {
                width_in: W,
                length_in: L,
                preview2d: {
                    surfaceType: "plane",
                    loops: [{ outer: true, points: outerLoop }],
                    loopIntegrity: [{ loopIndex: 0, discontinuityCount: 0, closureGap_in: 0.0 }]
                }
            },
            sheetMetalGraph: {
                schemaVersion: 5,
                geometryAuthority: "planar-subdivision-v5",
                rootPanelId: "P0",
                materialBoundary: {
                    outerLoop: outerLoop,
                    holeLoops: []
                },
                panels: panels,
                bendEdges: bendEdges,
                diagnostics: {
                    status: "qualified",
                    rootSelectionAmbiguous: false,
                    expectedMaterialArea_in2: totalArea,
                    partitionArea_in2: totalArea,
                    partitionAreaError_in2: 0.0
                }
            },
            bends: outBends
        })
    }

    // =========================================================================
    // Bend Allowance / Deduction & Kinematics Math
    // Uses real Die V-opening * Material insideRadiusRuleOfThumb vs Punch Tip Radius,
    // plus per-bend BUMP R radius when configured.
    // =========================================================================
    readonly property real punchTipRadius: {
        var p = punches[Math.min(punchIndex, punches.length - 1)]
        return p && isFinite(Number(p.tipRadius)) ? Number(p.tipRadius) : 0.031
    }
    readonly property real airBendRadiusRule: {
        var m = materials[Math.min(materialIndex, materials.length - 1)]
        return m && isFinite(Number(m.insideRadiusRule)) ? Number(m.insideRadiusRule) : 0.16
    }
    readonly property real insideRadius: {
        var d = dies[Math.min(dieIndex, dies.length - 1)]
        var m = materials[Math.min(materialIndex, materials.length - 1)]
        var v = d ? Number(d.vOpen || 0.630) : 0.630
        var tensileKsi = m && isFinite(Number(m.tensile)) ? Number(m.tensile) : 60.0
        // Matches BendCNC Planner (AppState.qml:6165): V * insideRadiusRuleOfThumb * (tensilePsi / 60000)
        var naturalIr = v * airBendRadiusRule * (tensileKsi / 60.0)
        return Number(Math.max(punchTipRadius, naturalIr).toFixed(4))
    }
    readonly property real outsideRadius: Number((insideRadius + thickness).toFixed(4))
    readonly property real dieMinFlange90: {
        var d = dies[Math.min(dieIndex, dies.length - 1)]
        var v = d ? Number(d.vOpen || 0.630) : 0.630
        return Number((v / Math.SQRT2).toFixed(3))
    }
    readonly property real dieMinAngleDeg: {
        var d = dies[Math.min(dieIndex, dies.length - 1)]
        return d && isFinite(Number(d.minAngle)) ? Number(d.minAngle) : 30.0
    }
    function minFlangeForDie(includedAngleDeg) {
        var d = dies[Math.min(dieIndex, dies.length - 1)]
        var v = d ? Number(d.vOpen || 0.630) : 0.630
        var ang = Math.max(30, Math.min(165, Number(includedAngleDeg || 90)))
        return v / (2.0 * Math.sin((ang * Math.PI / 180.0) / 2.0))
    }
    readonly property real kFactor: materials[Math.min(materialIndex, materials.length - 1)].kFactor

    function bendInsideRadius(bendObj) {
        if (bendObj && bendObj.bendType === "bump" && isFinite(Number(bendObj.bumpRadius)) && Number(bendObj.bumpRadius) > 0)
            return Number(bendObj.bumpRadius)
        return insideRadius
    }

    function bendOutsideRadius(bendObj) {
        return bendInsideRadius(bendObj) + thickness
    }

    function bendDeduction(includedAngle, bendObj) {
        const ir = bendInsideRadius(bendObj)
        const theta = Math.max(5, Math.min(165, 180 - includedAngle))
        const rad = theta * Math.PI / 180
        const ba = rad * (ir + kFactor * thickness)
        const ossb = Math.tan(rad / 2) * (ir + thickness)
        return 2 * ossb - ba
    }

    readonly property real flatBlankLength: {
        var total = 0
        for (var i = 0; i < flanges.length; ++i)
            total += flangeOutsideLen(i)
        for (var b = 0; b < bends.length; ++b)
            total -= bendDeduction(Number(bends[b].angle || 90), bends[b])
        return Math.max(0.2, total)
    }

    readonly property real estTonnage: {
        const v = dies[dieIndex].vOpen
        const tens = materials[materialIndex].tensile
        // Air bending force approximation in US tons
        const tons = (1.33 * (tens / 60.0) * 575 * thickness * thickness * (bendLength / 12.0)) / Math.max(0.15, v)
        return Math.max(0.4, Math.min(25.0, tons))
    }

    // =========================================================================
    // FULL 2D PLANNER ENGINE (Kinematic Pose, Collision, Backgauge X/R, Solver)
    // Matches sequence-planner rules: Operator Support, LARGEST_FACE/ON_DIE R,
    // Punch/Gooseneck-Cavity/Die/Table collision, and Optimal Sequence Search.
    // =========================================================================
    function stepGaugeSideIsNeg(bi) {
        var negFlat = 0, posFlat = 0
        for (var i = 0; i <= bi; ++i) negFlat += flangeOutsideLen(i)
        for (var j = bi + 1; j < flanges.length; ++j) posFlat += flangeOutsideLen(j)
        return negFlat <= posFlat
    }

    // Exact V5 flat panel length for flange i (matches compiledPreviewJson yCuts[] 1:1!)
    function panelFlatLen(i) {
        var segLen = Math.max(0.25, flangeOutsideLen(i))
        if (i > 0) segLen -= bendDeduction(Number(bends[i - 1].angle || 90), bends[i - 1]) * 0.5
        if (i < bends.length) segLen -= bendDeduction(Number(bends[i].angle || 90), bends[i]) * 0.5
        return Math.max(0.2, segLen)
    }

    // Builds exact 2D cross-section segments in LIVE coordinates (X+ = operator, X- = backgauge, Y+ = up)
    // using the EXACT same flat panel spans as compiledPreviewJson so X/R match the 3D mesh with ZERO gap!
    function simulateStepProfile(stepIdx, bendProgress, seqOverride) {
        var seq = seqOverride || sequence
        if (stepIdx < 0 || stepIdx >= seq.length) return []
        var bi = seq[stepIdx].bendIdx
        if (bi < 0 || bi >= bends.length) return []

        var bentBefore = ({})
        for (var k = 0; k < stepIdx; ++k)
            bentBefore[seq[k].bendIdx] = true

        var gaugeNeg = stepGaugeSideIsNeg(bi)
        var t = Math.max(0, Math.min(1, Number(bendProgress || 0)))
        var actFoldRad = (180 - Number(bends[bi].angle || 90)) * Math.PI / 180 * t
        var halfRise = actFoldRad * 0.5
        // On a press brake, the active bend ALWAYS folds UPWARD (+halfRise) into the punch.
        // If bends[bi].dir === "down", the operator turns the sheet over, so prior bends with
        // the SAME dir point UP (+1) and prior bends with the OPPOSITE dir point DOWN (-1).
        var activeDir = bends[bi].dir
        var segs = []

        // Walk NEG branch (flanges bi, bi-1, ..., 0)
        var negDirX = gaugeNeg ? -1 : 1
        var curX = 0, curY = 0
        var heading = (negDirX > 0) ? halfRise : (Math.PI - halfRise)
        for (var li = bi; li >= 0; --li) {
            var lenL = panelFlatLen(li)
            var nx = curX + lenL * Math.cos(heading)
            var ny = curY + lenL * Math.sin(heading)
            segs.push({ x0: curX, y0: curY, x1: nx, y1: ny, side: gaugeNeg ? "gauge" : "operator", flangeIdx: li })
            curX = nx; curY = ny
            if (li > 0 && bentBefore[li - 1]) {
                var lb = bends[li - 1]
                var lFold = (180 - Number(lb.angle || 90)) * Math.PI / 180
                var lSign = (lb.dir === activeDir) ? 1 : -1
                heading += (negDirX < 0) ? (-lSign * lFold) : (lSign * lFold)
            }
        }

        // Walk POS branch (flanges bi+1, ..., N)
        var posDirX = gaugeNeg ? 1 : -1
        curX = 0; curY = 0
        heading = (posDirX > 0) ? halfRise : (Math.PI - halfRise)
        for (var ri = bi + 1; ri < flanges.length; ++ri) {
            var lenR = panelFlatLen(ri)
            var rx = curX + lenR * Math.cos(heading)
            var ry = curY + lenR * Math.sin(heading)
            segs.push({ x0: curX, y0: curY, x1: rx, y1: ry, side: gaugeNeg ? "operator" : "gauge", flangeIdx: ri })
            curX = rx; curY = ry
            if (ri < bends.length && bentBefore[ri]) {
                var rb = bends[ri]
                var rFold = (180 - Number(rb.angle || 90)) * Math.PI / 180
                var rSign = (rb.dir === activeDir) ? 1 : -1
                heading += (posDirX > 0) ? (rSign * rFold) : (-rSign * rFold)
            }
        }
        return segs
    }

    function getPunchDxfPolygon(pObj, flipped) {
        if (!pObj || !pObj.dxfRel) return null
        var model = loadDxfModel(pObj.dxfRel)
        if (!model || !model.bounds) return null
        var tipX = findPunchTipX(model)
        var minY = model.bounds.minY
        var dirX = flipped ? -1 : 1
        // Find largest closed polyline (the outer punch contour)
        var bestPoly = null
        for (var p = 0; p < model.polylines.length; ++p) {
            var pts = model.polylines[p].points || []
            if (pts.length >= 3 && (!bestPoly || pts.length > bestPoly.length))
                bestPoly = pts
        }
        if (bestPoly) {
            var out = []
            for (var k = 0; k < bestPoly.length; ++k) {
                out.push({
                    x: (bestPoly[k].x - tipX) * dirX,
                    y: (bestPoly[k].y - minY)
                })
            }
            return out
        }
        // Fallback: chain LINE entities into bounding slices if DXF uses individual LINEs
        var b = model.bounds
        return [
            { x: (b.minX - tipX) * dirX, y: 0.25 },
            { x: (b.maxX - tipX) * dirX, y: 0.25 },
            { x: (b.maxX - tipX) * dirX, y: b.maxY - minY },
            { x: (b.minX - tipX) * dirX, y: b.maxY - minY }
        ]
    }

    function pointInPoly(px, py, poly) {
        if (!poly || poly.length < 3) return false
        var inside = false
        for (var i = 0, j = poly.length - 1; i < poly.length; j = i++) {
            var xi = poly[i].x, yi = poly[i].y
            var xj = poly[j].x, yj = poly[j].y
            var intersect = ((yi > py) !== (yj > py))
                && (px < (xj - xi) * (py - yi) / ((yj - yi) || 1e-9) + xi)
            if (intersect) inside = !inside
        }
        return inside
    }

    function segIntersectsPoly(s, poly) {
        if (!poly || poly.length < 3) return false
        var steps = 10
        for (var i = 1; i < steps; ++i) {
            var u = i / steps
            var px = s.x0 + (s.x1 - s.x0) * u
            var py = s.y0 + (s.y1 - s.y0) * u
            // Ignore tiny contact zone right at the punch tip (y < 0.22")
            if (py < 0.22) continue
            if (pointInPoly(px, py, poly))
                return true
        }
        return false
    }

    function segIntersectsBox(s, minX, maxX, minY, maxY) {
        var steps = 8
        for (var i = 1; i <= steps; ++i) {
            var u = i / steps
            var px = s.x0 + (s.x1 - s.x0) * u
            var py = s.y0 + (s.y1 - s.y0) * u
            if (px >= minX && px <= maxX && py >= minY && py <= maxY)
                return true
        }
        return false
    }

    // Evaluates real geometric collisions against the ACTUAL Punch DXF contour & Die envelope
    function evaluateStepCollisions(stepIdx, seqOverride) {
        var seq = seqOverride || sequence
        if (stepIdx < 0 || stepIdx >= seq.length)
            return { any: false, punch: false, die: false, vDieShort: false, reason: "" }
        var st = seq[stepIdx]
        var bi = st.bendIdx
        if (bi < 0 || bi >= bends.length)
            return { any: false, punch: false, die: false, vDieShort: false, reason: "" }

        var pObj = punches[Math.min(punchIndex, punches.length - 1)] || { height: 4.0, isGooseneck: false, dxfRel: "" }
        var dObj = dies[Math.min(dieIndex, dies.length - 1)] || { vOpen: 0.63 }
        var isGoose = pObj.isGooseneck === true
        var punchH = Number(pObj.height || 4.0)
        var vOpen = Number(dObj.vOpen || 0.63)
        var dieHalfW = Math.max(0.50, vOpen * 1.05)
        var dieH = 2.0
        var punchPoly = getPunchDxfPolygon(pObj, st.flipped === true)

        // Check Die minimum flange length (V / (2 * sin(angle/2)), = 0.7071 * V at 90 deg)
        // and Die minimum angle (dieAngleDegree: 30, 35, or 85 deg)
        var targetAng = Number(bends[bi].angle || 90)
        var dieMinAng = Number(dObj.minAngle || 30)
        var angleTooSharp = targetAng < (dieMinAng - 0.5)
        var leftLen = flangeOutsideLen(bi)
        var rightLen = flangeOutsideLen(bi + 1)
        var minLeg = Math.min(leftLen, rightLen)
        var reqMinFlange = minFlangeForDie(targetAng)
        var vDieShort = minLeg < (reqMinFlange - 0.005)

        var punchHit = false
        var dieHit = false
        var samples = [0.0, 0.5, 1.0]
        for (var si = 0; si < samples.length; ++si) {
            var segs = simulateStepProfile(stepIdx, samples[si], seq)
            for (var k = 0; k < segs.length; ++k) {
                var s = segs[k]
                var isActiveLeg = (s.flangeIdx === bi || s.flangeIdx === bi + 1)
                if (!isActiveLeg) {
                    if (punchPoly && punchPoly.length >= 3) {
                        if (segIntersectsPoly(s, punchPoly))
                            punchHit = true
                    } else if (isGoose) {
                        if (segIntersectsBox(s, -0.18, 0.18, 0.25, 0.95))
                            punchHit = true
                        var spineMinX = st.flipped ? -0.72 : 0.08
                        var spineMaxX = st.flipped ? -0.08 : 0.72
                        if (segIntersectsBox(s, spineMinX, spineMaxX, 0.90, punchH))
                            punchHit = true
                    } else {
                        if (segIntersectsBox(s, -0.32, 0.32, 0.25, punchH))
                            punchHit = true
                    }
                    // Die body & press table below die shoulders
                    if (segIntersectsBox(s, -dieHalfW, dieHalfW, -dieH, -0.10))
                        dieHit = true
                    if (segIntersectsBox(s, -12.0, 12.0, -8.0, -dieH - 0.10))
                        dieHit = true
                }
            }
        }

        var reason = ""
        if (punchHit)
            reason = isGoose ? qsTr("Return hits gooseneck — try FLIP") : qsTr("Return hits punch — use Gooseneck")
        else if (dieHit)
            reason = qsTr("Downward flange hits die or table")
        else if (angleTooSharp)
            reason = qsTr("Bend %1\u00B0 < Die min %2\u00B0 — use Acute Die").arg(targetAng.toFixed(0)).arg(dieMinAng.toFixed(0))
        else if (vDieShort)
            reason = qsTr("Flange %1\" < Die min %2\" — use narrower V-Die").arg(minLeg.toFixed(2)).arg(reqMinFlange.toFixed(2))
        return { any: punchHit || dieHit || angleTooSharp || vDieShort, punch: punchHit, die: dieHit, angleTooSharp: angleTooSharp, vDieShort: vDieShort, reason: reason }
    }

    function backgaugeMetricsForStep(stepIdx, seqOverride) {
        var seq = seqOverride || sequence
        if (stepIdx < 0 || stepIdx >= seq.length) return { x: 1.0, r: 0.0 }
        var bi = seq[stepIdx].bendIdx
        if (bi < 0 || bi >= bends.length) return { x: 1.0, r: 0.0 }

        var segs = simulateStepProfile(stepIdx, 0.0, seq)
        var maxRear = 0.25
        for (var i = 0; i < segs.length; ++i) {
            if (segs[i].side !== "gauge") continue
            maxRear = Math.max(maxRear, -segs[i].x0, -segs[i].x1)
        }
        // Check if the rear-most edge is a vertical bent flange (adds outer sheet half-thickness)
        var minY = 1e9, maxY = -1e9
        for (var k = 0; k < segs.length; ++k) {
            var s = segs[k]
            if (s.side !== "gauge") continue
            if (Math.abs(-s.x0 - maxRear) <= 0.08) { minY = Math.min(minY, s.y0); maxY = Math.max(maxY, s.y0) }
            if (Math.abs(-s.x1 - maxRear) <= 0.08) { minY = Math.min(minY, s.y1); maxY = Math.max(maxY, s.y1) }
        }
        var isVerticalFace = (maxY > minY + 0.12)
        // panelFlatLen() already matches yCuts[] in compiledPreviewJson 1:1 (no double BD subtraction!)
        var bgX = Math.max(0.25, Math.round((maxRear + (isVerticalFace ? thickness * 0.5 : 0.0)) * 1000) / 1000)

        var dObj = dies[Math.min(dieIndex, dies.length - 1)] || { vOpen: 0.63 }
        var dieHalfW = Math.max(0.55, Number(dObj.vOpen || 0.63) * 1.15)
        if (bgX <= dieHalfW + 0.15)
            return { x: bgX, r: 0.0 }

        var fingerFaceHalfH = 0.20
        var bgR = -0.15
        if (isVerticalFace) {
            var centerY = (minY + maxY) * 0.5
            bgR = Math.max(-2.5, Math.min(2.5, Math.round((centerY - fingerFaceHalfH) * 1000) / 1000))
        }
        return { x: bgX, r: bgR }
    }

    function backgaugeXForStep(stepIdx) {
        var ov = stepOverrides[stepIdx]
        if (ov && ov.x !== undefined && isFinite(Number(ov.x)))
            return Number(ov.x)
        return backgaugeMetricsForStep(stepIdx).x
    }

    function backgaugeRForStep(stepIdx) {
        var ov = stepOverrides[stepIdx]
        if (ov && ov.r !== undefined && isFinite(Number(ov.r)))
            return Number(ov.r)
        return backgaugeMetricsForStep(stepIdx).r
    }

    function stepHasManualX(stepIdx) {
        return !!(stepOverrides[stepIdx] && stepOverrides[stepIdx].x !== undefined)
    }

    function stepHasManualR(stepIdx) {
        return !!(stepOverrides[stepIdx] && stepOverrides[stepIdx].r !== undefined)
    }

    function stepHasCollision(stepIdx) {
        return evaluateStepCollisions(stepIdx).any
    }

    function stepCollisionReason(stepIdx) {
        return evaluateStepCollisions(stepIdx).reason
    }

    readonly property bool anyCollision: {
        for (var i = 0; i < sequence.length; ++i)
            if (stepHasCollision(i)) return true
        return false
    }

    readonly property string plannerStatusSummary: {
        for (var i = 0; i < sequence.length; ++i) {
            var c = evaluateStepCollisions(i)
            if (c.any) return "B" + (sequence[i].bendIdx + 1) + ": " + c.reason
        }
        if (estTonnage > 12.5)
            return qsTr("Estimated tonnage (%1 T) exceeds 12.5 T limit.").arg(estTonnage.toFixed(1))
        return qsTr("All %1 bends verified clear (Punch, Die, Table, Operator Support & R-axis).").arg(sequence.length)
    }

    // =========================================================================
    // Profile Manipulation Helpers
    // =========================================================================
    function loadTemplate(kind) {
        pushUndoSnapshot()
        generatedBanner = ""
        baseHeadingRad = 0.0
        activeDrawEnd = "end"
        if (kind === "L") {
            partName = "L-Bracket-12in"
            flanges = [{ len: 2.00 }, { len: 3.00 }]
            bends = [{ angle: 90.0, dir: "up" }]
        } else if (kind === "U") {
            partName = "U-Channel-12in"
            baseHeadingRad = Math.PI / 2 // Start F1 going down -> F2 flat bottom -> F3 going up (true upright U)
            flanges = [{ len: 1.50 }, { len: 3.00 }, { len: 1.50 }]
            bends = [{ angle: 90.0, dir: "up" }, { angle: 90.0, dir: "up" }]
        } else if (kind === "Z") {
            partName = "Z-Offset-12in"
            flanges = [{ len: 1.50 }, { len: 2.00 }, { len: 1.50 }]
            bends = [{ angle: 90.0, dir: "up" }, { angle: 90.0, dir: "down" }]
        } else if (kind === "HAT") {
            partName = "Hat-Channel-12in"
            flanges = [{ len: 1.00 }, { len: 1.50 }, { len: 2.50 }, { len: 1.50 }, { len: 1.00 }]
            bends = [
                { angle: 90.0, dir: "down" },
                { angle: 90.0, dir: "up" },
                { angle: 90.0, dir: "up" },
                { angle: 90.0, dir: "down" }
            ]
        } else if (kind === "CBOX") {
            partName = "C-Return-12in"
            flanges = [{ len: 0.75 }, { len: 1.75 }, { len: 2.75 }, { len: 1.75 }, { len: 0.75 }]
            bends = [
                { angle: 90.0, dir: "up" },
                { angle: 90.0, dir: "up" },
                { angle: 90.0, dir: "up" },
                { angle: 90.0, dir: "up" }
            ]
        } else if (kind === "HEML") {
            partName = "Hem-L-Bracket-12in"
            baseHeadingRad = 0.0
            flanges = [{ len: 2.00 }, { len: 2.50 }, { len: 0.60 }]
            bends = [
                { angle: 90.0, dir: "up", bendType: "air" },
                { angle: 30.0, dir: "up", bendType: "hem" }
            ]
        } else if (kind === "JCHAN") {
            partName = "J-Channel-12in"
            baseHeadingRad = Math.PI / 2
            flanges = [{ len: 2.25 }, { len: 1.50 }, { len: 0.85 }, { len: 0.50 }]
            bends = [
                { angle: 90.0, dir: "up" },
                { angle: 90.0, dir: "up" },
                { angle: 90.0, dir: "up" }
            ]
        } else if (kind === "DRIP") {
            partName = "Drip-Edge-12in"
            baseHeadingRad = 0.0
            flanges = [{ len: 2.25 }, { len: 1.25 }, { len: 0.65 }, { len: 0.50 }]
            bends = [
                { angle: 90.0, dir: "down" },
                { angle: 135.0, dir: "up" },
                { angle: 45.0, dir: "down" }
            ]
        }
        selectedFlange = Math.min(1, flanges.length - 1)
        selectedBend = 0
        autoComputeSequence()
    }

    function appendSegment(angleDeg, dirStr) {
        if (flanges.length >= 8) return
        pushUndoSnapshot()
        var nf = flanges.slice()
        var nb = bends.slice()
        if (activeDrawEnd === "start") {
            var turn = (180 - Number(angleDeg || 90)) * Math.PI / 180
            var newBaseH = baseHeadingRad + (dirStr === "up" ? turn : -turn)
            while (newBaseH > Math.PI) newBaseH -= Math.PI * 2
            while (newBaseH < -Math.PI) newBaseH += Math.PI * 2
            baseHeadingRad = newBaseH
            nf.unshift({ len: 1.50, ref: refMode })
            nb.unshift({ angle: angleDeg, dir: dirStr })
            flanges = nf
            bends = nb
            selectedFlange = 0
            selectedBend = 0
            step1SelectionKind = "flange"
            activeDrawEnd = "start"
        } else {
            nf.push({ len: 1.50, ref: refMode })
            nb.push({ angle: angleDeg, dir: dirStr })
            flanges = nf
            bends = nb
            selectedFlange = flanges.length - 1
            selectedBend = bends.length - 1
            step1SelectionKind = "flange"
            activeDrawEnd = "end"
        }
        autoComputeSequence()
    }

    function headingToArrow(rad) {
        var deg = rad * 180 / Math.PI
        while (deg < 0) deg += 360
        deg = deg % 360
        var arrows = ["\u2192", "\u2198", "\u2193", "\u2199", "\u2190", "\u2196", "\u2191", "\u2197"]
        return arrows[Math.round(deg / 45) % 8]
    }

    readonly property var addFlangeButtons: {
        var endH = baseHeadingRad
        for (var i = 0; i < bends.length; ++i) {
            var t = (180 - Number(bends[i].angle || 90)) * Math.PI / 180
            endH += (bends[i].dir === "up" ? -t : t)
        }
        var defs = [
            { ang: 45,  dir: "up" },
            { ang: 90,  dir: "up" },
            { ang: 135, dir: "up" },
            { ang: 45,  dir: "down" },
            { ang: 90,  dir: "down" },
            { ang: 135, dir: "down" }
        ]
        var out = []
        for (var k = 0; k < defs.length; ++k) {
            var d = defs[k]
            var turn = (180 - d.ang) * Math.PI / 180
            var resH = (activeDrawEnd === "start")
                ? (baseHeadingRad + Math.PI + (d.dir === "up" ? turn : -turn))
                : (endH + (d.dir === "up" ? -turn : turn))
            out.push({
                lbl: headingToArrow(resH) + " " + d.ang + "\u00B0",
                ang: d.ang,
                dir: d.dir
            })
        }
        return out
    }

    function removeLastSegment() {
        if (flanges.length <= 1) return
        pushUndoSnapshot()
        if (activeDrawEnd === "start") {
            if (bends.length > 0) {
                var turn = (180 - Number(bends[0].angle || 90)) * Math.PI / 180
                var nextH = baseHeadingRad + (bends[0].dir === "up" ? -turn : turn)
                while (nextH > Math.PI) nextH -= Math.PI * 2
                while (nextH < -Math.PI) nextH += Math.PI * 2
                baseHeadingRad = nextH
            }
            flanges = flanges.slice(1)
            bends = bends.length > 0 ? bends.slice(1) : []
            selectedFlange = 0
            selectedBend = 0
        } else {
            flanges = flanges.slice(0, flanges.length - 1)
            bends = bends.length > 0 ? bends.slice(0, bends.length - 1) : []
            selectedFlange = Math.min(selectedFlange, flanges.length - 1)
            selectedBend = Math.max(0, Math.min(selectedBend, bends.length - 1))
        }
        autoComputeSequence()
    }

    function resetSketch() {
        pushUndoSnapshot()
        generatedBanner = ""
        partName = "Custom-Profile-12in"
        flanges = [{ len: 2.00 }]
        bends = []
        selectedFlange = 0
        selectedBend = 0
        step1SelectionKind = "flange"
        activeDrawEnd = "end"
        baseHeadingRad = 0.0
        sequence = []
        activeSeqStep = 0
    }

    function prependFreehandSegment(lenIn, angleDeg, dirStr, newBaseHeadingRad) {
        if (flanges.length >= 8) return
        pushUndoSnapshot()
        var nf = [{ len: Math.max(0.25, Math.min(16.0, Math.round(lenIn * 4) / 4)) }].concat(flanges.slice())
        var nb = [{ angle: Math.max(30.0, Math.min(170.0, Math.round(angleDeg * 2) / 2)), dir: dirStr }].concat(bends.slice())
        baseHeadingRad = newBaseHeadingRad
        flanges = nf
        bends = nb
        selectedFlange = 0
        selectedBend = 0
        step1SelectionKind = "flange"
        activeDrawEnd = "start"
        autoComputeSequence()
    }

    function updateFirstSegmentFromDrag(lenIn, angleDeg, dirStr, newBaseHeadingRad) {
        var nf = flanges.slice()
        nf[0] = { len: Math.max(0.25, Math.min(16.0, Math.round(lenIn * 4) / 4)) }
        if (isFinite(newBaseHeadingRad))
            baseHeadingRad = newBaseHeadingRad
        flanges = nf
        if (bends.length > 0 && isFinite(angleDeg)) {
            var nb = bends.slice()
            nb[0] = {
                angle: Math.max(30.0, Math.min(170.0, Math.round(angleDeg * 2) / 2)),
                dir: dirStr
            }
            bends = nb
        }
    }

    function appendFreehandSegment(lenIn, angleDeg, dirStr) {
        if (flanges.length >= 8) return
        pushUndoSnapshot()
        var nf = flanges.slice()
        var nb = bends.slice()
        nf.push({ len: Math.max(0.25, Math.min(16.0, Math.round(lenIn * 4) / 4)) })
        nb.push({ angle: Math.max(30.0, Math.min(170.0, Math.round(angleDeg * 2) / 2)), dir: dirStr })
        flanges = nf
        bends = nb
        selectedFlange = flanges.length - 1
        selectedBend = bends.length - 1
        step1SelectionKind = "flange"
        autoComputeSequence()
    }

    function updateLastSegmentFromDrag(lenIn, angleDeg, dirStr) {
        var nf = flanges.slice()
        nf[nf.length - 1] = { len: Math.max(0.25, Math.min(16.0, Math.round(lenIn * 4) / 4)) }
        flanges = nf
        if (bends.length > 0 && isFinite(angleDeg)) {
            var nb = bends.slice()
            nb[nb.length - 1] = {
                angle: Math.max(30.0, Math.min(170.0, Math.round(angleDeg * 2) / 2)),
                dir: dirStr
            }
            bends = nb
        }
    }

    function updateSelectedFlange(delta) {
        pushUndoSnapshot()
        var nf = flanges.slice()
        var cur = Number(nf[selectedFlange].len || 1.0)
        nf[selectedFlange] = {
            len: Math.max(0.25, Math.min(16.0, Math.round((cur + delta) * 1000) / 1000)),
            ref: flangeRef(selectedFlange)
        }
        flanges = nf
    }

    function updateSelectedBendAngle(delta) {
        if (selectedBend < 0 || selectedBend >= bends.length) return
        pushUndoSnapshot()
        var nb = bends.slice()
        var cur = Number(nb[selectedBend].angle || 90.0)
        nb[selectedBend] = {
            angle: Math.max(30.0, Math.min(170.0, Math.round((cur + delta) * 10) / 10)),
            dir: nb[selectedBend].dir
        }
        bends = nb
    }

    function setSelectedBendType(newType) {
        if (selectedBend < 0 || selectedBend >= bends.length) return
        pushUndoSnapshot()
        var nb = bends.slice()
        var cur = Object.assign({}, nb[selectedBend])
        cur.bendType = newType
        if (newType === "hem") {
            cur.angle = 30.0
        } else if (newType === "bump") {
            if (!cur.bumpRadius) cur.bumpRadius = 0.75
            if (!cur.bumpSteps) cur.bumpSteps = 5
            if (cur.angle < 45) cur.angle = 90.0
        } else if (cur.angle <= 30.0) {
            cur.angle = 90.0
        }
        nb[selectedBend] = cur
        bends = nb
    }

    function splitSelectedFlange() {
        if (flanges.length >= 8 || selectedFlange < 0 || selectedFlange >= flanges.length) return
        pushUndoSnapshot()
        var fi = selectedFlange
        var half = Math.max(0.40, Math.round((Number(flanges[fi].len || 1.0) * 0.5) * 100) / 100)
        var fRef = flangeRef(fi)
        var nf = flanges.slice()
        nf.splice(fi, 1, { len: half, ref: fRef }, { len: half, ref: fRef })
        var nb = bends.slice()
        nb.splice(fi, 0, { angle: 90.0, dir: "up", bendType: "air" })
        flanges = nf
        bends = nb
        selectedBend = fi
        step1SelectionKind = "bend"
        stepOverrides = ({})
        autoComputeSequence()
    }

    function deleteSelectedFlange() {
        if (flanges.length <= 1 || selectedFlange < 0 || selectedFlange >= flanges.length) return
        pushUndoSnapshot()
        var fi = selectedFlange
        var nf = flanges.slice()
        nf.splice(fi, 1)
        var nb = bends.slice()
        if (nb.length > 0)
            nb.splice(Math.min(fi, nb.length - 1), 1)
        flanges = nf
        bends = nb
        selectedFlange = Math.max(0, Math.min(fi, flanges.length - 1))
        selectedBend = Math.max(0, Math.min(selectedBend, bends.length - 1))
        stepOverrides = ({})
        autoComputeSequence()
    }

    function toggleSelectedBendDir() {
        if (selectedBend < 0 || selectedBend >= bends.length) return
        pushUndoSnapshot()
        var nb = bends.slice()
        nb[selectedBend] = Object.assign({}, nb[selectedBend], {
            dir: nb[selectedBend].dir === "up" ? "down" : "up"
        })
        bends = nb
    }

    // Real Planner Auto-Sequence Solver:
    // Searches candidate bend orders + gooseneck punch flip orientations,
    // optimizing for: 0 collisions > minimum operator end-turns > outside-in flat gauging.
    function autoComputeSequence() {
        var n = bends.length
        if (n === 0) { sequence = []; activeSeqStep = 0; return }
        var pObj = punches[Math.min(punchIndex, punches.length - 1)] || { isGooseneck: false }
        var isGoose = pObj.isGooseneck === true

        function evalOrder(order) {
            var seq = []
            var collisions = 0
            var turns = 0
            var flips = 0
            var prevNeg = null
            for (var s = 0; s < order.length; ++s) {
                var bi = order[s]
                var cand = { bendIdx: bi, flipped: false }
                seq.push(cand)
                var c0 = evaluateStepCollisions(s, seq)
                if (c0.any && isGoose) {
                    seq[s] = { bendIdx: bi, flipped: true }
                    var c1 = evaluateStepCollisions(s, seq)
                    if (!c1.any) {
                        flips++
                    } else {
                        seq[s] = cand
                        collisions++
                    }
                } else if (c0.any) {
                    collisions++
                }
                var curNeg = stepGaugeSideIsNeg(bi)
                if (prevNeg !== null && curNeg !== prevNeg) turns++
                prevNeg = curNeg
            }
            // Prefer outside-in slightly when collision-free & turns tie
            var centerBias = 0
            for (var k = 0; k < order.length; ++k)
                centerBias += Math.abs(order[k] - (n - 1) / 2) * (order.length - k)
            var score = collisions * 10000 + flips * 40 + turns * 10 - centerBias * 0.1
            return { seq: seq, score: score }
        }

        var best = null
        if (n <= 6) {
            // Exact permutation search (<= 720 permutations, < 2ms)
            var indices = []
            for (var i = 0; i < n; ++i) indices.push(i)
            function permute(prefix, rem) {
                if (rem.length === 0) {
                    var res = evalOrder(prefix)
                    if (!best || res.score < best.score) best = res
                    return
                }
                for (var r = 0; r < rem.length; ++r) {
                    var nextRem = rem.slice(0, r).concat(rem.slice(r + 1))
                    permute(prefix.concat([rem[r]]), nextRem)
                }
            }
            permute([], indices)
        } else {
            // Outside-in fallback for 7+ bends
            var ord = [], left = 0, right = n - 1
            while (left <= right) {
                ord.push(left)
                if (left !== right) ord.push(right)
                left++; right--
            }
            best = evalOrder(ord)
        }
        sequence = best ? best.seq : []
        activeSeqStep = 0
    }

    function moveSeqStep(idx, dir) {
        var target = idx + dir
        if (target < 0 || target >= sequence.length) return
        var ns = sequence.slice()
        var tmp = ns[idx]
        ns[idx] = ns[target]
        ns[target] = tmp
        sequence = ns
        activeSeqStep = target
    }

    function toggleSeqFlip(idx) {
        if (idx < 0 || idx >= sequence.length) return
        var ns = sequence.slice()
        ns[idx] = { bendIdx: ns[idx].bendIdx, flipped: !ns[idx].flipped }
        sequence = ns
    }

    color: "#E5E7EB"
    clip: true

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        // =====================================================================
        // TOP WIZARD BAR (50px, #1E232A)
        // =====================================================================
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 50
            color: "#1E232A"

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                spacing: 12

                // Back / Collapse Button
                Rectangle {
                    Layout.preferredHeight: 32
                    implicitWidth: backLbl.implicitWidth + 20
                    radius: 6
                    color: backMouse.pressed ? "#334155" : "#2A313C"
                    border.color: "#475569"
                    border.width: 1
                    Text {
                        id: backLbl
                        anchors.centerIn: parent
                        renderType: Text.NativeRendering
                        text: "\u2190  " + qsTr("CREATE BEND")
                        color: "#F8FAFC"
                        font.family: "Segoe UI"
                        font.bold: true
                        font.pixelSize: 11
                    }
                    MouseArea {
                        id: backMouse
                        anchors.fill: parent
                        onClicked: wizard.closeRequested()
                    }
                }

                ColumnLayout {
                    spacing: 0
                    Text {
                        renderType: Text.NativeRendering
                        text: qsTr("2D PROFILE WIZARD")
                        color: "#FFFFFF"
                        font.family: "Segoe UI"
                        font.bold: true
                        font.pixelSize: 14
                        font.letterSpacing: 0.4
                    }
                    Text {
                        renderType: Text.NativeRendering
                        text: wizard.partName + "  \u00B7  " + wizard.bends.length + " BENDS"
                        color: "#94A3B8"
                        font.family: "Consolas"
                        font.bold: true
                        font.pixelSize: 10
                    }
                }

                Item { Layout.fillWidth: true }

                // 3-Step Interactive Stepper
                RowLayout {
                    spacing: 6
                    Repeater {
                        model: [
                            { num: 1, label: qsTr("1. DRAW PROFILE") },
                            { num: 2, label: qsTr("2. TOOLING & SEQUENCE") },
                            { num: 3, label: qsTr("3. GENERATE PROGRAM") }
                        ]
                        delegate: Rectangle {
                            id: stepPill
                            required property var modelData
                            readonly property bool active: wizard.currentStep === modelData.num
                            readonly property bool done: wizard.currentStep > modelData.num
                            Layout.preferredHeight: 30
                            implicitWidth: stepPillTxt.implicitWidth + 22
                            radius: 6
                            color: active ? "#2D83B2" : (done ? "#14532D" : "#2A313C")
                            border.color: active ? "#38BDF8" : (done ? "#22C55E" : "#3E4652")
                            border.width: 1

                            Text {
                                id: stepPillTxt
                                anchors.centerIn: parent
                                renderType: Text.NativeRendering
                                text: (stepPill.done ? "\u2713 " : "") + stepPill.modelData.label
                                color: stepPill.active ? "#FFFFFF" : (stepPill.done ? "#DCFCE7" : "#CBD5E1")
                                font.family: "Segoe UI"
                                font.bold: true
                                font.pixelSize: 11
                            }

                            MouseArea {
                                anchors.fill: parent
                                onClicked: wizard.currentStep = stepPill.modelData.num
                            }
                        }
                    }
                }

                Item { Layout.fillWidth: true }

                // Live Flat Blank Readout Pill
                Rectangle {
                    Layout.preferredHeight: 32
                    implicitWidth: flatRow.implicitWidth + 20
                    radius: 6
                    color: "#14181F"
                    border.color: "#334155"
                    border.width: 1

                    RowLayout {
                        id: flatRow
                        anchors.centerIn: parent
                        spacing: 8
                        Text {
                            renderType: Text.NativeRendering
                            text: qsTr("FLAT BLANK")
                            color: "#94A3B8"
                            font.family: "Segoe UI"
                            font.bold: true
                            font.pixelSize: 10
                        }
                        Text {
                            renderType: Text.NativeRendering
                            text: wizard.flatBlankLength.toFixed(3) + "\""
                            color: "#38BDF8"
                            font.family: "Consolas"
                            font.bold: true
                            font.pixelSize: 13
                        }
                    }
                }

                // Primary Next / Generate CTA
                Rectangle {
                    Layout.preferredHeight: 32
                    implicitWidth: ctaLbl.implicitWidth + 24
                    radius: 6
                    color: wizard.currentStep < 3
                        ? (ctaMouse.pressed ? "#1E5F82" : "#2D83B2")
                        : (ctaMouse.pressed ? "#14532D" : "#15803D")

                    Text {
                        id: ctaLbl
                        anchors.centerIn: parent
                        renderType: Text.NativeRendering
                        text: wizard.currentStep === 1 ? qsTr("SEQUENCE  \u2192")
                            : (wizard.currentStep === 2 ? qsTr("REVIEW  \u2192") : qsTr("\u2713  GENERATE PROGRAM"))
                        color: "#FFFFFF"
                        font.family: "Segoe UI"
                        font.bold: true
                        font.pixelSize: 11
                    }

                    MouseArea {
                        id: ctaMouse
                        anchors.fill: parent
                        onClicked: {
                            if (wizard.currentStep < 3)
                                wizard.currentStep++
                            else {
                                wizard.generatedBanner = qsTr("Generated %1 bends into program '%2' — ready for RUN & CREATE BEND.")
                                    .arg(wizard.sequence.length).arg(wizard.partName)
                                wizard.generateRequested()
                            }
                        }
                    }
                }
            }
        }

        // =====================================================================
        // STEP 1 & STEP 2: 3-ZONE WIDESCREEN STUDIO (220px | ~746px | 360px)
        // =====================================================================
        RowLayout {
            visible: wizard.currentStep === 1 || wizard.currentStep === 2
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.margins: 10
            spacing: 10

            // -----------------------------------------------------------------
            // LEFT PALETTE (220px)
            // -----------------------------------------------------------------
            Rectangle {
                Layout.preferredWidth: 220
                Layout.fillHeight: true
                radius: 8
                color: "#FFFFFF"
                border.color: "#CBD5E1"
                border.width: 1

                // STEP 1 LEFT PALETTE: Quick Shapes + 8-Dir Pad + Part Setup
                ColumnLayout {
                    visible: wizard.currentStep === 1
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 10

                    Text {
                        renderType: Text.NativeRendering
                        text: qsTr("QUICK TEMPLATES")
                        color: "#475569"
                        font.family: "Segoe UI"
                        font.bold: true
                        font.pixelSize: 11
                        font.letterSpacing: 0.6
                    }

                    GridLayout {
                        Layout.fillWidth: true
                        columns: 2
                        rowSpacing: 6
                        columnSpacing: 6

                        Repeater {
                            model: [
                                { k: "L", lbl: "L-Bend (1)" },
                                { k: "U", lbl: "U-Channel (2)" },
                                { k: "Z", lbl: "Z-Offset (2)" },
                                { k: "HAT", lbl: "Hat (4)" },
                                { k: "CBOX", lbl: "C-Return (4)" },
                                { k: "HEML", lbl: "Hem-L (2)" },
                                { k: "JCHAN", lbl: "J-Channel (3)" },
                                { k: "DRIP", lbl: "Drip-Edge (3)" }
                            ]
                            delegate: Rectangle {
                                id: tplBtn
                                required property var modelData
                                Layout.fillWidth: true
                                Layout.preferredHeight: 30
                                radius: 5
                                color: tplMouse.pressed ? "#E0F2FE" : "#F8FAFC"
                                border.color: "#CBD5E1"
                                border.width: 1
                                Text {
                                    anchors.centerIn: parent
                                    renderType: Text.NativeRendering
                                    text: tplBtn.modelData.lbl
                                    color: "#1E293B"
                                    font.family: "Segoe UI"
                                    font.bold: true
                                    font.pixelSize: 11
                                }
                                MouseArea {
                                    id: tplMouse
                                    anchors.fill: parent
                                    onClicked: wizard.loadTemplate(tplBtn.modelData.k)
                                }
                            }
                        }
                    }

                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: "#E2E8F0" }

                    Text {
                        renderType: Text.NativeRendering
                        text: qsTr("ADD FLANGE (AT %1)").arg(wizard.activeDrawEnd === "start" ? "F1" : ("F" + wizard.flanges.length))
                        color: "#475569"
                        font.family: "Segoe UI"
                        font.bold: true
                        font.pixelSize: 11
                        font.letterSpacing: 0.6
                    }

                    GridLayout {
                        Layout.fillWidth: true
                        columns: 3
                        rowSpacing: 5
                        columnSpacing: 5

                        Repeater {
                            model: wizard.addFlangeButtons
                            delegate: Rectangle {
                                id: dirBtn
                                required property var modelData
                                Layout.fillWidth: true
                                Layout.preferredHeight: 32
                                radius: 5
                                color: dirMouse.pressed ? "#2D83B2" : "#F1F5F9"
                                border.color: "#CBD5E1"
                                border.width: 1
                                Text {
                                    anchors.centerIn: parent
                                    renderType: Text.NativeRendering
                                    text: dirBtn.modelData.lbl
                                    color: dirMouse.pressed ? "#FFFFFF" : "#0F172A"
                                    font.family: "Consolas"
                                    font.bold: true
                                    font.pixelSize: 11
                                }
                                MouseArea {
                                    id: dirMouse
                                    anchors.fill: parent
                                    onClicked: wizard.appendSegment(dirBtn.modelData.ang, dirBtn.modelData.dir)
                                }
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 32
                        radius: 5
                        color: wizard.flanges.length > 1 ? "#FEF2F2" : "#F8FAFC"
                        border.color: wizard.flanges.length > 1 ? "#FECACA" : "#E2E8F0"
                        border.width: 1
                        Text {
                            anchors.centerIn: parent
                            renderType: Text.NativeRendering
                            text: wizard.activeDrawEnd === "start"
                                ? qsTr("REMOVE START FLANGE (F1)")
                                : qsTr("REMOVE LAST FLANGE (F%1)").arg(wizard.flanges.length)
                            color: wizard.flanges.length > 1 ? "#B91C1C" : "#94A3B8"
                            font.family: "Segoe UI"
                            font.bold: true
                            font.pixelSize: 10
                        }
                        MouseArea {
                            anchors.fill: parent
                            enabled: wizard.flanges.length > 1
                            onClicked: wizard.removeLastSegment()
                        }
                    }

                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: "#E2E8F0" }

                    Text {
                        renderType: Text.NativeRendering
                        text: qsTr("PART PROPERTIES")
                        color: "#475569"
                        font.family: "Segoe UI"
                        font.bold: true
                        font.pixelSize: 11
                        font.letterSpacing: 0.6
                    }

                    // Material Cycle Button
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 34
                        radius: 5
                        color: "#F8FAFC"
                        border.color: "#CBD5E1"
                        border.width: 1
                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 8
                            Text {
                                Layout.fillWidth: true
                                renderType: Text.NativeRendering
                                text: wizard.materials[wizard.materialIndex].name
                                color: "#0F172A"
                                font.family: "Segoe UI"
                                font.bold: true
                                font.pixelSize: 11
                                elide: Text.ElideRight
                            }
                            Text { renderType: Text.NativeRendering; text: "\u25BE"; color: "#64748B"; font.pixelSize: 11 }
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: wizard.materialPickerOpen = true
                        }
                    }

                    // Thickness + Bend Length Editable Touch Inputs (open Touch Keypad)
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 46
                            radius: 6
                            color: thickMouse.pressed ? "#E0F2FE" : "#F0F9FF"
                            border.color: "#2D83B2"
                            border.width: 1
                            ColumnLayout {
                                anchors.centerIn: parent
                                spacing: 1
                                Text { Layout.alignment: Qt.AlignHCenter; renderType: Text.NativeRendering; text: qsTr("THICKNESS"); color: "#0369A1"; font.bold: true; font.pixelSize: 9 }
                                Text { Layout.alignment: Qt.AlignHCenter; renderType: Text.NativeRendering; text: wizard.thickness.toFixed(4) + "\""; color: "#0F172A"; font.family: "Consolas"; font.bold: true; font.pixelSize: 12 }
                            }
                            MouseArea {
                                id: thickMouse
                                anchors.fill: parent
                                onClicked: wizard.openKeypad("thickness")
                            }
                        }
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 46
                            radius: 6
                            color: widthMouse.pressed ? "#E0F2FE" : "#F0F9FF"
                            border.color: "#2D83B2"
                            border.width: 1
                            ColumnLayout {
                                anchors.centerIn: parent
                                spacing: 1
                                Text { Layout.alignment: Qt.AlignHCenter; renderType: Text.NativeRendering; text: qsTr("WIDTH"); color: "#0369A1"; font.bold: true; font.pixelSize: 9 }
                                Text { Layout.alignment: Qt.AlignHCenter; renderType: Text.NativeRendering; text: wizard.bendLength.toFixed(1) + "\""; color: "#0F172A"; font.family: "Consolas"; font.bold: true; font.pixelSize: 12 }
                            }
                            MouseArea {
                                id: widthMouse
                                anchors.fill: parent
                                onClicked: wizard.openKeypad("width")
                            }
                        }
                    }

                    Text {
                        renderType: Text.NativeRendering
                        text: qsTr("SET ALL SEGMENTS REF")
                        color: "#475569"
                        font.family: "Segoe UI"
                        font.bold: true
                        font.pixelSize: 9
                        font.letterSpacing: 0.6
                    }

                    // Apply Outside / Inside to ALL Segments (individual segments can be overridden in Selected Flange)
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 4
                        Repeater {
                            model: [
                                { k: "outside", lbl: "ALL OUT" },
                                { k: "inside", lbl: "ALL IN" }
                            ]
                            delegate: Rectangle {
                                id: refBtn
                                required property var modelData
                                readonly property bool on: wizard.refMode === modelData.k
                                Layout.fillWidth: true
                                Layout.preferredHeight: 34
                                radius: 5
                                color: on ? "#1E232A" : "#F1F5F9"
                                border.color: on ? "#2D83B2" : "#CBD5E1"
                                border.width: on ? 2 : 1
                                Text {
                                    anchors.centerIn: parent
                                    renderType: Text.NativeRendering
                                    text: refBtn.modelData.lbl
                                    color: refBtn.on ? "#FFFFFF" : "#475569"
                                    font.family: "Segoe UI"
                                    font.bold: true
                                    font.pixelSize: 10
                                }
                                MouseArea { anchors.fill: parent; onClicked: wizard.setAllFlangesRef(refBtn.modelData.k) }
                            }
                        }
                    }

                    Item { Layout.fillHeight: true }
                }

                // STEP 2 LEFT PALETTE: Tooling Selection + Collision Status
                ColumnLayout {
                    visible: wizard.currentStep === 2
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 10

                    Text {
                        renderType: Text.NativeRendering
                        text: qsTr("UPPER TOOL (PUNCH)")
                        color: "#475569"
                        font.family: "Segoe UI"
                        font.bold: true
                        font.pixelSize: 11
                        font.letterSpacing: 0.6
                    }

                    Flickable {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 175
                        contentWidth: width
                        contentHeight: punchListCol.implicitHeight
                        clip: true

                        ColumnLayout {
                            id: punchListCol
                            width: parent.width
                            spacing: 5
                            Repeater {
                                model: wizard.punches
                                delegate: Rectangle {
                                    id: pCard
                                    required property var modelData
                                    required property int index
                                    readonly property bool on: wizard.punchIndex === index
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 38
                                    radius: 6
                                    color: on ? "#F0F9FF" : "#F8FAFC"
                                    border.color: on ? "#2D83B2" : "#CBD5E1"
                                    border.width: on ? 2 : 1
                                    ColumnLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 8
                                        anchors.rightMargin: 8
                                        spacing: 0
                                        Item { Layout.fillHeight: true }
                                        Text {
                                            Layout.fillWidth: true
                                            elide: Text.ElideRight
                                            renderType: Text.NativeRendering
                                            text: pCard.modelData.name
                                            color: pCard.on ? "#0F172A" : "#334155"
                                            font.family: "Segoe UI"
                                            font.bold: true
                                            font.pixelSize: 10
                                        }
                                        Text {
                                            renderType: Text.NativeRendering
                                            text: "H " + Number(pCard.modelData.height || 4.0).toFixed(2) + "\" \u00B7 DXF"
                                            color: "#64748B"
                                            font.family: "Consolas"
                                            font.pixelSize: 9
                                        }
                                        Item { Layout.fillHeight: true }
                                    }
                                    MouseArea { anchors.fill: parent; onClicked: wizard.punchIndex = pCard.index }
                                }
                            }
                        }
                    }

                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: "#E2E8F0" }

                    Text {
                        renderType: Text.NativeRendering
                        text: qsTr("LOWER TOOL (DIE)")
                        color: "#475569"
                        font.family: "Segoe UI"
                        font.bold: true
                        font.pixelSize: 11
                        font.letterSpacing: 0.6
                    }

                    Flickable {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 155
                        contentWidth: width
                        contentHeight: dieListCol.implicitHeight
                        clip: true

                        ColumnLayout {
                            id: dieListCol
                            width: parent.width
                            spacing: 5
                            Repeater {
                                model: wizard.dies
                                delegate: Rectangle {
                                    id: dCard
                                    required property var modelData
                                    required property int index
                                    readonly property bool on: wizard.dieIndex === index
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 32
                                    radius: 6
                                    color: on ? "#F0F9FF" : "#F8FAFC"
                                    border.color: on ? "#2D83B2" : "#CBD5E1"
                                    border.width: on ? 2 : 1
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.leftMargin: 8
                                        anchors.rightMargin: 8
                                        elide: Text.ElideRight
                                        renderType: Text.NativeRendering
                                        text: dCard.modelData.name
                                        color: dCard.on ? "#0F172A" : "#334155"
                                        font.family: "Segoe UI"
                                        font.bold: true
                                        font.pixelSize: 10
                                    }
                                    MouseArea { anchors.fill: parent; onClicked: wizard.dieIndex = dCard.index }
                                }
                            }
                        }
                    }

                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: "#E2E8F0" }

                    // Live Tooling-Derived Internal / External Bend Radius Card
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 46
                        radius: 6
                        color: "#F8FAFC"
                        border.color: "#CBD5E1"
                        border.width: 1
                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 6
                            ColumnLayout {
                                spacing: 1
                                Text { renderType: Text.NativeRendering; text: qsTr("INTERNAL R"); color: "#64748B"; font.bold: true; font.pixelSize: 8 }
                                Text { renderType: Text.NativeRendering; text: wizard.insideRadius.toFixed(3) + "\""; color: "#0369A1"; font.family: "Consolas"; font.bold: true; font.pixelSize: 12 }
                            }
                            Rectangle { Layout.preferredWidth: 1; Layout.preferredHeight: 24; color: "#CBD5E1" }
                            ColumnLayout {
                                spacing: 1
                                Text { renderType: Text.NativeRendering; text: qsTr("EXTERNAL R"); color: "#64748B"; font.bold: true; font.pixelSize: 8 }
                                Text { renderType: Text.NativeRendering; text: wizard.outsideRadius.toFixed(3) + "\""; color: "#0F172A"; font.family: "Consolas"; font.bold: true; font.pixelSize: 12 }
                            }
                            Item { Layout.fillWidth: true }
                            ColumnLayout {
                                spacing: 1
                                Text { Layout.alignment: Qt.AlignRight; renderType: Text.NativeRendering; text: "MIN " + wizard.dieMinFlange90.toFixed(2) + "\""; color: "#64748B"; font.family: "Consolas"; font.bold: true; font.pixelSize: 9 }
                                Text { Layout.alignment: Qt.AlignRight; renderType: Text.NativeRendering; text: "\u2265" + wizard.dieMinAngleDeg.toFixed(0) + "\u00B0 \u00B7 K" + wizard.kFactor.toFixed(2); color: "#64748B"; font.family: "Consolas"; font.bold: true; font.pixelSize: 9 }
                            }
                        }
                    }

                    // 2D Collision Summary Card
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: colCol.implicitHeight + 18
                        radius: 6
                        color: wizard.anyCollision ? "#FEF2F2" : "#F0FDF4"
                        border.color: wizard.anyCollision ? "#FECACA" : "#BBF7D0"
                        border.width: 1

                        ColumnLayout {
                            id: colCol
                            anchors.fill: parent
                            anchors.margins: 9
                            spacing: 4
                            Text {
                                renderType: Text.NativeRendering
                                text: wizard.anyCollision ? qsTr("\u26A0 PUNCH COLLISION") : qsTr("\u2713 COLLISION CHECK CLEAR")
                                color: wizard.anyCollision ? "#B91C1C" : "#15803D"
                                font.family: "Segoe UI"
                                font.bold: true
                                font.pixelSize: 11
                            }
                            Text {
                                Layout.fillWidth: true
                                wrapMode: Text.WordWrap
                                renderType: Text.NativeRendering
                                text: wizard.plannerStatusSummary
                                color: wizard.anyCollision ? "#991B1B" : "#166534"
                                font.family: "Segoe UI"
                                font.pixelSize: 11
                            }
                        }
                    }

                    Item { Layout.fillHeight: true }
                }
            }

            // -----------------------------------------------------------------
            // CENTER INTERACTIVE 2D CANVAS (~746px wide)
            // -----------------------------------------------------------------
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: 8
                color: "#14181F"
                border.color: "#334155"
                border.width: 1
                clip: true

                // STEP 1 CANVAS: Delem-style Interactive 2D Profile Sketcher
                // Tap any LINE (flange) to edit length, tap any CORNER (bend) to edit angle/dir,
                // tap empty canvas to draw a new flange from the red endpoint, or drag the red dot!
                Item {
                    visible: wizard.currentStep === 1
                    anchors.fill: parent

                    Canvas {
                        id: profileCanvas
                        anchors.fill: parent
                        property var fModel: wizard.flanges
                        property var bModel: wizard.bends
                        property int selF: wizard.selectedFlange
                        property int selB: wizard.selectedBend
                        property string selKind: wizard.step1SelectionKind
                        property string drawEnd: wizard.activeDrawEnd
                        property real baseH: wizard.baseHeadingRad
                        property string dimRef: wizard.refMode
                        property real thickRef: wizard.thickness
                        property real userZoom: 1.0
                        property real panX: 0.0
                        property real panY: 0.0
                        property int hoverFlange: -1
                        property int hoverBend: -1
                        property string hoverEndpoint: "" // "" | "start" | "end"
                        property bool draggingEndpoint: false
                        property real pointerX: -1
                        property real pointerY: -1
                        property bool pointerInside: false

                        onFModelChanged: requestPaint()
                        onBModelChanged: requestPaint()
                        onSelFChanged: requestPaint()
                        onSelBChanged: requestPaint()
                        onSelKindChanged: requestPaint()
                        onDrawEndChanged: requestPaint()
                        onBaseHChanged: requestPaint()
                        onDimRefChanged: requestPaint()
                        onThickRefChanged: requestPaint()
                        onUserZoomChanged: requestPaint()
                        onPanXChanged: requestPaint()
                        onPanYChanged: requestPaint()
                        onHoverFlangeChanged: requestPaint()
                        onHoverBendChanged: requestPaint()
                        onHoverEndpointChanged: requestPaint()
                        onDraggingEndpointChanged: requestPaint()
                        onWidthChanged: requestPaint()
                        onHeightChanged: requestPaint()

                        function computeLayout() {
                            var pts = [{ x: 0, y: 0 }]
                            var headings = []
                            var heading = wizard.baseHeadingRad
                            for (var i = 0; i < fModel.length; ++i) {
                                headings.push(heading)
                                var len = wizard.flangeOutsideLen(i)
                                var prev = pts[pts.length - 1]
                                pts.push({
                                    x: prev.x + len * Math.cos(heading),
                                    y: prev.y + len * Math.sin(heading)
                                })
                                if (i < bModel.length) {
                                    var turn = (180 - Number(bModel[i].angle || 90)) * Math.PI / 180
                                    heading += (bModel[i].dir === "up" ? -turn : turn)
                                }
                            }
                            var minX = pts[0].x, maxX = pts[0].x, minY = pts[0].y, maxY = pts[0].y
                            for (var p = 1; p < pts.length; ++p) {
                                minX = Math.min(minX, pts[p].x); maxX = Math.max(maxX, pts[p].x)
                                minY = Math.min(minY, pts[p].y); maxY = Math.max(maxY, pts[p].y)
                            }
                            var spanX = Math.max(2.5, maxX - minX)
                            var spanY = Math.max(2.0, maxY - minY)
                            var padX = 105, padY = 105
                            var baseScale = Math.min((width - padX * 2) / spanX, (height - padY * 2) / spanY)
                            var scale = Math.max(16, Math.min(260, Math.max(20, Math.min(110, baseScale)) * userZoom))
                            var ox = (width - (maxX - minX) * scale) / 2 - minX * scale + panX
                            var oy = (height - (maxY - minY) * scale) / 2 - minY * scale + panY
                            var sPts = []
                            for (var k = 0; k < pts.length; ++k)
                                sPts.push({ x: ox + pts[k].x * scale, y: oy + pts[k].y * scale })
                            return { pts: pts, sPts: sPts, headings: headings, scale: scale, ox: ox, oy: oy }
                        }

                        function pointToSegDist(px, py, ax, ay, bx, by) {
                            var vx = bx - ax, vy = by - ay
                            var l2 = vx * vx + vy * vy
                            if (l2 < 1e-6) return Math.hypot(px - ax, py - ay)
                            var t = Math.max(0, Math.min(1, ((px - ax) * vx + (py - ay) * vy) / l2))
                            return Math.hypot(px - (ax + t * vx), py - (ay + t * vy))
                        }

                        function snapDelemTurn(rawTurnDeg) {
                            // rawTurnDeg in (-180, 180]: negative = UP (CCW on screen), positive = DOWN (CW)
                            var sign = rawTurnDeg < 0 ? "up" : "down"
                            var absTurn = Math.abs(rawTurnDeg)
                            var incDeg = 180 - absTurn
                            // Snap common press brake angles cleanly (90, 45, 135, 60, 120)
                            if (Math.abs(incDeg - 90) <= 14) incDeg = 90
                            else if (Math.abs(incDeg - 45) <= 8) incDeg = 45
                            else if (Math.abs(incDeg - 135) <= 8) incDeg = 135
                            else if (Math.abs(incDeg - 60) <= 6) incDeg = 60
                            else if (Math.abs(incDeg - 120) <= 6) incDeg = 120
                            incDeg = Math.max(30, Math.min(165, Math.round(incDeg)))
                            return { angle: incDeg, dir: sign }
                        }

                        function computeSegmentFromPoint(originPt, prevHeading, tx, ty, scale) {
                            var dx = tx - originPt.x, dy = ty - originPt.y
                            var distPx = Math.hypot(dx, dy)
                            var lenIn = Math.max(0.50, Math.min(12.0, distPx / Math.max(20, scale)))
                            var targetHeading = Math.atan2(dy, dx)
                            var delta = targetHeading - prevHeading
                            while (delta > Math.PI) delta -= Math.PI * 2
                            while (delta < -Math.PI) delta += Math.PI * 2
                            var snapped = snapDelemTurn(delta * 180 / Math.PI)
                            return { len: Math.round(lenIn * 4) / 4, angle: snapped.angle, dir: snapped.dir, distPx: distPx }
                        }

                        function computeStartSegmentFromPoint(startPt, nextHeading, tx, ty, scale) {
                            // User tapped (tx, ty) to draw from startPt (free outer tip of F1)
                            // Forward heading of new F0 is from (tx, ty) -> startPt
                            var dx = startPt.x - tx, dy = startPt.y - ty
                            var distPx = Math.hypot(dx, dy)
                            var lenIn = Math.max(0.50, Math.min(12.0, distPx / Math.max(20, scale)))
                            var newHeading = Math.atan2(dy, dx)
                            var delta = nextHeading - newHeading
                            while (delta > Math.PI) delta -= Math.PI * 2
                            while (delta < -Math.PI) delta += Math.PI * 2
                            var snapped = snapDelemTurn(delta * 180 / Math.PI)
                            var turnRad = (180 - snapped.angle) * Math.PI / 180
                            var snappedNewHeading = nextHeading - (snapped.dir === "up" ? -turnRad : turnRad)
                            return { len: Math.round(lenIn * 4) / 4, angle: snapped.angle, dir: snapped.dir, distPx: distPx, newHeading: snappedNewHeading }
                        }

                        function hitTest(mx, my) {
                            var lay = computeLayout()
                            var sPts = lay.sPts
                            // 1. Both open endpoints (start tip of F1 and end tip of Fn)
                            var first = sPts[0]
                            var last = sPts[sPts.length - 1]
                            var dFirst = Math.hypot(mx - first.x, my - first.y)
                            var dLast = Math.hypot(mx - last.x, my - last.y)
                            if (wizard.activeDrawEnd === "start") {
                                if (dFirst <= 20) return { kind: "endpoint", end: "start", index: 0, lay: lay }
                                if (dLast <= 20) return { kind: "endpoint", end: "end", index: fModel.length - 1, lay: lay }
                            } else {
                                if (dLast <= 20) return { kind: "endpoint", end: "end", index: fModel.length - 1, lay: lay }
                                if (dFirst <= 20) return { kind: "endpoint", end: "start", index: 0, lay: lay }
                            }
                            // 2. Corners / Bend vertices (and their angle tags)
                            for (var b = 0; b < bModel.length; ++b) {
                                var bp = sPts[b + 1]
                                if (Math.hypot(mx - bp.x, my - bp.y) <= 22 || Math.hypot(mx - bp.x, my - (bp.y - 20)) <= 24)
                                    return { kind: "bend", index: b, lay: lay }
                            }
                            // 3. Lines / Flanges (and their dimension pills)
                            var bestF = -1, bestDist = 20
                            for (var f = 0; f < fModel.length; ++f) {
                                var p0 = sPts[f], p1 = sPts[f + 1]
                                var d = pointToSegDist(mx, my, p0.x, p0.y, p1.x, p1.y)
                                var midx = (p0.x + p1.x) / 2, midy = (p0.y + p1.y) / 2
                                var dx = p1.x - p0.x, dy = p1.y - p0.y
                                var segLen = Math.max(1, Math.hypot(dx, dy))
                                var lx = midx + (-dy / segLen) * 24, ly = midy + (dx / segLen) * 24
                                var dPill = Math.hypot(mx - lx, my - ly)
                                var eff = Math.min(d, dPill <= 24 ? 6 : 999)
                                if (eff < bestDist) {
                                    bestDist = eff
                                    bestF = f
                                }
                            }
                            if (bestF >= 0)
                                return { kind: "flange", index: bestF, lay: lay }
                            return { kind: "empty", index: -1, lay: lay }
                        }

                        // Label text is drawn by QML Text (NativeRendering) above the canvas:
                        // Canvas fillText is grayscale-AA raster and looks soft on scaled displays.
                        property var textLabels: []
                        Repeater {
                            model: profileCanvas.textLabels
                            Text {
                                required property var modelData
                                x: Math.round(modelData.x - implicitWidth / 2)
                                y: Math.round(modelData.y - implicitHeight / 2)
                                text: modelData.t
                                color: modelData.c
                                font.family: "Consolas"
                                font.bold: true
                                font.pixelSize: modelData.s
                                renderType: Text.NativeRendering
                            }
                        }

                        onPaint: {
                            var ctx = getContext("2d")
                            ctx.reset()
                            var lbls = []
                            ctx.fillStyle = "#14181F"
                            ctx.fillRect(0, 0, width, height)

                            // Subtle CAD grid
                            ctx.strokeStyle = "rgba(56, 189, 248, 0.06)"
                            ctx.lineWidth = 1
                            for (var gx = 0; gx < width; gx += 28) {
                                ctx.beginPath(); ctx.moveTo(gx + 0.5, 0); ctx.lineTo(gx + 0.5, height); ctx.stroke()
                            }
                            for (var gy = 0; gy < height; gy += 28) {
                                ctx.beginPath(); ctx.moveTo(0, gy + 0.5); ctx.lineTo(width, gy + 0.5); ctx.stroke()
                            }

                            var lay = computeLayout()
                            var sPts = lay.sPts
                            var firstPt = sPts[0]
                            var lastPt = sPts[sPts.length - 1]
                            var activePt = (wizard.activeDrawEnd === "start") ? firstPt : lastPt
                            var inactivePt = (wizard.activeDrawEnd === "start") ? lastPt : firstPt

                            // Live Delem ghost preview line when hovering empty space in Touch-to-Draw mode
                            if (wizard.touchDrawEnabled && pointerInside && !draggingEndpoint
                                    && hoverFlange < 0 && hoverBend < 0 && hoverEndpoint === ""
                                    && fModel.length < 8 && pointerX >= 0) {
                                var gx2 = 0, gy2 = 0, ghost = null
                                if (wizard.activeDrawEnd === "start") {
                                    var nextH = lay.headings[0]
                                    ghost = computeStartSegmentFromPoint(firstPt, nextH, pointerX, pointerY, lay.scale)
                                    gx2 = firstPt.x - ghost.len * lay.scale * Math.cos(ghost.newHeading)
                                    gy2 = firstPt.y - ghost.len * lay.scale * Math.sin(ghost.newHeading)
                                } else {
                                    var prevH = lay.headings[lay.headings.length - 1]
                                    ghost = computeSegmentFromPoint(lastPt, prevH, pointerX, pointerY, lay.scale)
                                    var gTurn = (180 - ghost.angle) * Math.PI / 180
                                    var gHead = prevH + (ghost.dir === "up" ? -gTurn : gTurn)
                                    gx2 = lastPt.x + ghost.len * lay.scale * Math.cos(gHead)
                                    gy2 = lastPt.y + ghost.len * lay.scale * Math.sin(gHead)
                                }
                                if (ghost && ghost.distPx >= 24) {
                                    ctx.save()
                                    ctx.setLineDash([6, 5])
                                    ctx.strokeStyle = "rgba(248, 113, 113, 0.75)"
                                    ctx.lineWidth = 3
                                    ctx.beginPath()
                                    ctx.moveTo(activePt.x, activePt.y)
                                    ctx.lineTo(gx2, gy2)
                                    ctx.stroke()
                                    ctx.setLineDash([])
                                    var gTxt = "+ " + ghost.len.toFixed(2) + "\"  \u00B7  " + ghost.angle.toFixed(0) + "\u00B0 " + (ghost.dir === "up" ? "\u2191" : "\u2193")
                                    ctx.font = "bold 10px Consolas"
                                    var gtw = ctx.measureText(gTxt).width + 12
                                    ctx.fillStyle = "rgba(127, 29, 29, 0.9)"
                                    ctx.strokeStyle = "#F87171"
                                    ctx.lineWidth = 1
                                    ctx.beginPath()
                                    ctx.roundedRect(gx2 - gtw / 2, gy2 - 26, gtw, 19, 4, 4)
                                    ctx.fill(); ctx.stroke()
                                    ctx.fillStyle = "#FEF2F2"
                                    ctx.textAlign = "center"
                                    ctx.textBaseline = "middle"
                                    lbls.push({ t: gTxt, x: gx2, y: gy2 - 16.5, c: "#FEF2F2", s: 10 })
                                    ctx.restore()
                                }
                            }

                            // Draw flanges (tap line to select & edit length)
                            ctx.lineCap = "round"
                            ctx.lineJoin = "round"
                            for (var f = 0; f < fModel.length; ++f) {
                                var p0 = sPts[f], p1 = sPts[f + 1]
                                var isSel = (f === selF && selKind === "flange")
                                var isHov = (f === hoverFlange)
                                if (isSel || isHov) {
                                    ctx.strokeStyle = isSel ? "rgba(56, 189, 248, 0.28)" : "rgba(56, 189, 248, 0.16)"
                                    ctx.lineWidth = 16
                                    ctx.beginPath()
                                    ctx.moveTo(p0.x, p0.y)
                                    ctx.lineTo(p1.x, p1.y)
                                    ctx.stroke()
                                }
                                ctx.strokeStyle = isSel ? "#38BDF8" : (isHov ? "#7DD3FC" : "#E2E8F0")
                                ctx.lineWidth = isSel ? 7 : 5
                                ctx.beginPath()
                                ctx.moveTo(p0.x, p0.y)
                                ctx.lineTo(p1.x, p1.y)
                                ctx.stroke()

                                // Flange dimension label pill (clickable)
                                var mx = (p0.x + p1.x) / 2
                                var my = (p0.y + p1.y) / 2
                                var dx = p1.x - p0.x, dy = p1.y - p0.y
                                var dist = Math.max(1, Math.hypot(dx, dy))
                                var nx = -dy / dist, ny = dx / dist
                                var lx = mx + nx * 24, ly = my + ny * 24

                                var outV = wizard.flangeOutsideLen(f)
                                var inV = wizard.flangeInsideLen(f)
                                var fRef = wizard.flangeRef(f)
                                var refTag = (fRef === "outside") ? "OUT" : "IN"
                                var txt = isSel
                                    ? (fRef === "inside"
                                        ? ("F" + (f + 1) + " IN " + inV.toFixed(2) + "\" \u00B7 OUT " + outV.toFixed(2) + "\"")
                                        : ("F" + (f + 1) + " OUT " + outV.toFixed(2) + "\" \u00B7 IN " + inV.toFixed(2) + "\""))
                                    : ("F" + (f + 1) + " " + refTag + " " + Number(fModel[f].len).toFixed(2) + "\"")
                                ctx.font = "bold 11px Consolas"
                                var tw = ctx.measureText(txt).width + 14
                                ctx.fillStyle = isSel ? "#0369A1" : (isHov ? "#1E3A5F" : "#1E293B")
                                ctx.strokeStyle = isSel ? "#38BDF8" : (isHov ? "#7DD3FC" : "#475569")
                                ctx.lineWidth = isSel ? 1.8 : 1
                                ctx.beginPath()
                                ctx.roundedRect(lx - tw / 2, ly - 11, tw, 22, 5, 5)
                                ctx.fill(); ctx.stroke()
                                ctx.fillStyle = "#FFFFFF"
                                ctx.textAlign = "center"
                                ctx.textBaseline = "middle"
                                lbls.push({ t: txt, x: lx, y: ly, c: "#FFFFFF", s: 11 })
                            }

                            // Draw corners / bend vertices & angle pills (tap corner to select & edit angle)
                            for (var b = 0; b < bModel.length; ++b) {
                                var bp = sPts[b + 1]
                                var isSelB = (b === selB && selKind === "bend")
                                var isHovB = (b === hoverBend)
                                if (isSelB || isHovB) {
                                    ctx.strokeStyle = isSelB ? "rgba(245, 158, 11, 0.55)" : "rgba(245, 158, 11, 0.30)"
                                    ctx.lineWidth = 3
                                    ctx.beginPath()
                                    ctx.arc(bp.x, bp.y, 15, 0, Math.PI * 2)
                                    ctx.stroke()
                                }
                                ctx.fillStyle = isSelB ? "#F59E0B" : (isHovB ? "#FBBF24" : "#94A3B8")
                                ctx.strokeStyle = isSelB ? "#FEF3C7" : "#0F172A"
                                ctx.lineWidth = 2
                                ctx.beginPath()
                                ctx.arc(bp.x, bp.y, isSelB ? 8 : 6, 0, Math.PI * 2)
                                ctx.fill(); ctx.stroke()

                                var bType = bModel[b].bendType || "air"
                                var bTxt = bType === "hem"
                                    ? ("B" + (b + 1) + " HEM 30\u00B0")
                                    : (bType === "bump"
                                        ? ("B" + (b + 1) + " BUMP R" + Number(bModel[b].bumpRadius || 0.75).toFixed(2) + "\"")
                                        : ("B" + (b + 1) + " " + Number(bModel[b].angle).toFixed(1) + "\u00B0"))
                                ctx.font = "bold 10px Consolas"
                                var btw = ctx.measureText(bTxt).width + 10
                                ctx.fillStyle = isSelB ? "#B45309" : (isHovB ? "#451A03" : "rgba(15, 23, 42, 0.85)")
                                ctx.strokeStyle = isSelB ? "#FBBF24" : "#475569"
                                ctx.lineWidth = isSelB ? 1.5 : 1
                                ctx.beginPath()
                                ctx.roundedRect(bp.x - btw / 2, bp.y - 31, btw, 18, 4, 4)
                                ctx.fill(); ctx.stroke()
                                ctx.fillStyle = isSelB ? "#FEF3C7" : "#CBD5E1"
                                ctx.textAlign = "center"
                                ctx.textBaseline = "middle"
                                lbls.push({ t: bTxt, x: bp.x, y: bp.y - 22, c: isSelB ? "#FEF3C7" : "#CBD5E1", s: 10 })
                            }
                            textLabels = lbls

                            // Opposite open endpoint dot (clickable to switch active draw end!)
                            var inactiveHover = (hoverEndpoint !== "" && hoverEndpoint !== wizard.activeDrawEnd)
                            if (inactiveHover) {
                                ctx.strokeStyle = "rgba(56, 189, 248, 0.45)"
                                ctx.lineWidth = 3
                                ctx.beginPath()
                                ctx.arc(inactivePt.x, inactivePt.y, 13, 0, Math.PI * 2)
                                ctx.stroke()
                            }
                            ctx.fillStyle = inactiveHover ? "#38BDF8" : "#334155"
                            ctx.strokeStyle = "#CBD5E1"
                            ctx.lineWidth = 1.8
                            ctx.beginPath()
                            ctx.arc(inactivePt.x, inactivePt.y, 5.5, 0, Math.PI * 2)
                            ctx.fill(); ctx.stroke()

                            // Delem-style red active endpoint dot (draggable!)
                            if (hoverEndpoint === wizard.activeDrawEnd || draggingEndpoint) {
                                ctx.strokeStyle = "rgba(239, 68, 68, 0.55)"
                                ctx.lineWidth = 3
                                ctx.beginPath()
                                ctx.arc(activePt.x, activePt.y, 15, 0, Math.PI * 2)
                                ctx.stroke()
                            }
                            ctx.fillStyle = "#EF4444"
                            ctx.strokeStyle = "#FFFFFF"
                            ctx.lineWidth = 2.2
                            ctx.beginPath()
                            ctx.arc(activePt.x, activePt.y, draggingEndpoint ? 9 : 7.5, 0, Math.PI * 2)
                            ctx.fill(); ctx.stroke()
                        }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: (profileCanvas.hoverEndpoint !== "" || profileCanvas.draggingEndpoint)
                                ? Qt.SizeAllCursor
                                : ((profileCanvas.hoverFlange >= 0 || profileCanvas.hoverBend >= 0) ? Qt.PointingHandCursor : Qt.CrossCursor)

                            onEntered: profileCanvas.pointerInside = true
                            onExited: {
                                profileCanvas.pointerInside = false
                                profileCanvas.hoverFlange = -1
                                profileCanvas.hoverBend = -1
                                profileCanvas.hoverEndpoint = ""
                                profileCanvas.requestPaint()
                            }

                            onPositionChanged: function(mouse) {
                                profileCanvas.pointerX = mouse.x
                                profileCanvas.pointerY = mouse.y
                                if (profileCanvas.draggingEndpoint) {
                                    var lay = profileCanvas.computeLayout()
                                    var sPts = lay.sPts
                                    if (wizard.activeDrawEnd === "start") {
                                        var anchorPt = sPts[1]
                                        if (wizard.flanges.length === 1) {
                                            var dPx0 = Math.hypot(mouse.x - anchorPt.x, mouse.y - anchorPt.y)
                                            wizard.updateFirstSegmentFromDrag(dPx0 / Math.max(20, lay.scale), NaN, "up", NaN)
                                        } else {
                                            var nextH = lay.headings[1]
                                            var res0 = profileCanvas.computeStartSegmentFromPoint(anchorPt, nextH, mouse.x, mouse.y, lay.scale)
                                            wizard.updateFirstSegmentFromDrag(res0.len, res0.angle, res0.dir, res0.newHeading)
                                        }
                                    } else {
                                        var originPt = sPts[sPts.length - 2]
                                        if (wizard.flanges.length === 1) {
                                            var dPx = Math.hypot(mouse.x - originPt.x, mouse.y - originPt.y)
                                            wizard.updateLastSegmentFromDrag(dPx / Math.max(20, lay.scale), NaN, "up")
                                        } else {
                                            var prevH = lay.headings[lay.headings.length - 2]
                                            var res = profileCanvas.computeSegmentFromPoint(originPt, prevH, mouse.x, mouse.y, lay.scale)
                                            wizard.updateLastSegmentFromDrag(res.len, res.angle, res.dir)
                                        }
                                    }
                                    profileCanvas.requestPaint()
                                    return
                                }
                                var hit = profileCanvas.hitTest(mouse.x, mouse.y)
                                profileCanvas.hoverEndpoint = (hit.kind === "endpoint") ? hit.end : ""
                                profileCanvas.hoverBend = (hit.kind === "bend") ? hit.index : -1
                                profileCanvas.hoverFlange = (hit.kind === "flange") ? hit.index : -1
                                profileCanvas.requestPaint()
                            }

                            onPressed: function(mouse) {
                                var hit = profileCanvas.hitTest(mouse.x, mouse.y)
                                if (hit.kind === "endpoint") {
                                    wizard.pushUndoSnapshot()
                                    wizard.activeDrawEnd = hit.end
                                    profileCanvas.draggingEndpoint = true
                                    wizard.selectedFlange = (hit.end === "start") ? 0 : (wizard.flanges.length - 1)
                                    if (wizard.bends.length > 0)
                                        wizard.selectedBend = (hit.end === "start") ? 0 : (wizard.bends.length - 1)
                                    wizard.step1SelectionKind = "flange"
                                } else if (hit.kind === "bend") {
                                    wizard.selectedBend = hit.index
                                    wizard.step1SelectionKind = "bend"
                                } else if (hit.kind === "flange") {
                                    wizard.selectedFlange = hit.index
                                    wizard.step1SelectionKind = "flange"
                                    if (wizard.bends.length > 0)
                                        wizard.selectedBend = Math.min(hit.index, wizard.bends.length - 1)
                                    // Moving selection to F1 moves the red active dot to the start tip;
                                    // moving selection to Fn moves it to the end tip!
                                    if (hit.index === 0)
                                        wizard.activeDrawEnd = "start"
                                    else if (hit.index === wizard.flanges.length - 1)
                                        wizard.activeDrawEnd = "end"
                                } else if (hit.kind === "empty" && wizard.touchDrawEnabled && wizard.flanges.length < 8) {
                                    var sPts = hit.lay.sPts
                                    if (wizard.activeDrawEnd === "start") {
                                        var firstPt = sPts[0]
                                        var nextH = hit.lay.headings[0]
                                        var seg0 = profileCanvas.computeStartSegmentFromPoint(firstPt, nextH, mouse.x, mouse.y, hit.lay.scale)
                                        if (seg0.distPx >= 24)
                                            wizard.prependFreehandSegment(seg0.len, seg0.angle, seg0.dir, seg0.newHeading)
                                    } else {
                                        var lastPt = sPts[sPts.length - 1]
                                        var prevH = hit.lay.headings[hit.lay.headings.length - 1]
                                        var seg = profileCanvas.computeSegmentFromPoint(lastPt, prevH, mouse.x, mouse.y, hit.lay.scale)
                                        if (seg.distPx >= 24)
                                            wizard.appendFreehandSegment(seg.len, seg.angle, seg.dir)
                                    }
                                }
                                profileCanvas.requestPaint()
                            }

                            onWheel: function(wheel) {
                                var factor = wheel.angleDelta.y > 0 ? 1.15 : 0.87
                                profileCanvas.userZoom = Math.max(0.5, Math.min(3.0, profileCanvas.userZoom * factor))
                            }

                            onReleased: {
                                if (profileCanvas.draggingEndpoint) {
                                    profileCanvas.draggingEndpoint = false
                                    wizard.autoComputeSequence()
                                    profileCanvas.requestPaint()
                                }
                            }
                        }
                    }

                    // Top Delem Touch-Sketcher Action Bar (NEW SKETCH · UNDO · TOUCH DRAW · Active Selection Pill)
                    RowLayout {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 10
                        spacing: 6

                        Rectangle {
                            Layout.preferredHeight: 28
                            implicitWidth: newSkLbl.implicitWidth + 16
                            radius: 5
                            color: "#E61E293B"
                            border.color: "#475569"
                            border.width: 1
                            Text {
                                id: newSkLbl
                                anchors.centerIn: parent
                                renderType: Text.NativeRendering
                                text: "\u2715  " + qsTr("NEW SKETCH")
                                color: "#F8FAFC"
                                font.family: "Segoe UI"
                                font.bold: true
                                font.pixelSize: 10
                            }
                            MouseArea { anchors.fill: parent; onClicked: wizard.resetSketch() }
                        }

                        Rectangle {
                            Layout.preferredHeight: 28
                            implicitWidth: undoLbl.implicitWidth + 14
                            radius: 5
                            color: "#E61E293B"
                            border.color: "#475569"
                            border.width: 1
                            opacity: wizard.undoStack.length > 0 ? 1.0 : 0.40
                            Text {
                                id: undoLbl
                                anchors.centerIn: parent
                                renderType: Text.NativeRendering
                                text: "\u21B6 " + qsTr("UNDO")
                                color: "#F8FAFC"
                                font.family: "Segoe UI"
                                font.bold: true
                                font.pixelSize: 10
                            }
                            MouseArea {
                                anchors.fill: parent
                                enabled: wizard.undoStack.length > 0
                                onClicked: wizard.undoProfile()
                            }
                        }

                        Rectangle {
                            Layout.preferredHeight: 28
                            implicitWidth: redoLbl.implicitWidth + 14
                            radius: 5
                            color: "#E61E293B"
                            border.color: "#475569"
                            border.width: 1
                            opacity: wizard.redoStack.length > 0 ? 1.0 : 0.40
                            Text {
                                id: redoLbl
                                anchors.centerIn: parent
                                renderType: Text.NativeRendering
                                text: "\u21B7 " + qsTr("REDO")
                                color: "#F8FAFC"
                                font.family: "Segoe UI"
                                font.bold: true
                                font.pixelSize: 10
                            }
                            MouseArea {
                                anchors.fill: parent
                                enabled: wizard.redoStack.length > 0
                                onClicked: wizard.redoProfile()
                            }
                        }

                        Rectangle {
                            Layout.preferredHeight: 28
                            implicitWidth: splitLbl.implicitWidth + 14
                            radius: 5
                            color: "#E61E293B"
                            border.color: "#38BDF8"
                            border.width: 1
                            opacity: wizard.flanges.length < 8 ? 1.0 : 0.45
                            Text {
                                id: splitLbl
                                anchors.centerIn: parent
                                renderType: Text.NativeRendering
                                text: "+  " + qsTr("SPLIT")
                                color: "#38BDF8"
                                font.family: "Segoe UI"
                                font.bold: true
                                font.pixelSize: 10
                            }
                            MouseArea { anchors.fill: parent; enabled: wizard.flanges.length < 8; onClicked: wizard.splitSelectedFlange() }
                        }

                        Rectangle {
                            Layout.preferredHeight: 28
                            implicitWidth: delSegLbl.implicitWidth + 14
                            radius: 5
                            color: "#E61E293B"
                            border.color: "#F87171"
                            border.width: 1
                            opacity: wizard.flanges.length > 1 ? 1.0 : 0.45
                            Text {
                                id: delSegLbl
                                anchors.centerIn: parent
                                renderType: Text.NativeRendering
                                text: "\u2715  " + qsTr("DEL")
                                color: "#FCA5A5"
                                font.family: "Segoe UI"
                                font.bold: true
                                font.pixelSize: 10
                            }
                            MouseArea { anchors.fill: parent; enabled: wizard.flanges.length > 1; onClicked: wizard.deleteSelectedFlange() }
                        }

                        Rectangle {
                            Layout.preferredHeight: 28
                            implicitWidth: tdLbl.implicitWidth + 16
                            radius: 5
                            color: wizard.touchDrawEnabled ? "#0369A1" : "#E61E293B"
                            border.color: wizard.touchDrawEnabled ? "#38BDF8" : "#475569"
                            border.width: 1
                            Text {
                                id: tdLbl
                                anchors.centerIn: parent
                                renderType: Text.NativeRendering
                                text: wizard.touchDrawEnabled ? "\u270E  TOUCH DRAW: ON" : "\u270E  TOUCH DRAW: OFF"
                                color: "#FFFFFF"
                                font.family: "Segoe UI"
                                font.bold: true
                                font.pixelSize: 10
                            }
                            MouseArea { anchors.fill: parent; onClicked: wizard.touchDrawEnabled = !wizard.touchDrawEnabled }
                        }

                        Item { Layout.fillWidth: true }

                        // Active Selection Context Badge (Line vs Corner)
                        Rectangle {
                            Layout.preferredHeight: 28
                            implicitWidth: selBadgeLbl.implicitWidth + 18
                            radius: 5
                            color: wizard.step1SelectionKind === "bend" ? "#B45309" : "#0369A1"
                            border.color: wizard.step1SelectionKind === "bend" ? "#FBBF24" : "#38BDF8"
                            border.width: 1
                            Text {
                                id: selBadgeLbl
                                anchors.centerIn: parent
                                renderType: Text.NativeRendering
                                text: wizard.step1SelectionKind === "bend" && wizard.bends.length > 0
                                    ? qsTr("CORNER B%1  \u00B7  %2\u00B0 %3")
                                        .arg(wizard.selectedBend + 1)
                                        .arg(Number(wizard.bends[Math.min(wizard.selectedBend, wizard.bends.length - 1)].angle).toFixed(1))
                                        .arg(wizard.bends[Math.min(wizard.selectedBend, wizard.bends.length - 1)].dir === "up" ? "\u2191 UP" : "\u2193 DOWN")
                                    : qsTr("LINE F%1  \u00B7  %2\"")
                                        .arg(wizard.selectedFlange + 1)
                                        .arg(Number(wizard.flanges[Math.min(wizard.selectedFlange, wizard.flanges.length - 1)].len).toFixed(3))
                                color: "#FFFFFF"
                                font.family: "Consolas"
                                font.bold: true
                                font.pixelSize: 10
                            }
                        }
                    }

                    // Touch Zoom Controls (Bottom-Right above HUD)
                    RowLayout {
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.rightMargin: 12
                        anchors.bottomMargin: 48
                        spacing: 4

                        Rectangle {
                            Layout.preferredWidth: 32; Layout.preferredHeight: 28; radius: 5
                            color: "#E61E293B"; border.color: "#475569"; border.width: 1
                            Text { anchors.centerIn: parent; renderType: Text.NativeRendering; text: "\u2212"; color: "#F8FAFC"; font.bold: true; font.pixelSize: 13 }
                            MouseArea { anchors.fill: parent; onClicked: profileCanvas.userZoom = Math.max(0.5, profileCanvas.userZoom / 1.25) }
                        }
                        Rectangle {
                            Layout.preferredWidth: 44; Layout.preferredHeight: 28; radius: 5
                            color: "#E61E293B"; border.color: "#475569"; border.width: 1
                            Text { anchors.centerIn: parent; renderType: Text.NativeRendering; text: Math.round(profileCanvas.userZoom * 100) + "%"; color: "#CBD5E1"; font.family: "Consolas"; font.bold: true; font.pixelSize: 10 }
                            MouseArea { anchors.fill: parent; onClicked: { profileCanvas.userZoom = 1.0; profileCanvas.panX = 0; profileCanvas.panY = 0 } }
                        }
                        Rectangle {
                            Layout.preferredWidth: 32; Layout.preferredHeight: 28; radius: 5
                            color: "#E61E293B"; border.color: "#475569"; border.width: 1
                            Text { anchors.centerIn: parent; renderType: Text.NativeRendering; text: "+"; color: "#F8FAFC"; font.bold: true; font.pixelSize: 13 }
                            MouseArea { anchors.fill: parent; onClicked: profileCanvas.userZoom = Math.min(3.0, profileCanvas.userZoom * 1.25) }
                        }
                    }

                    // Bottom HUD Overlay
                    Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.margins: 10
                        height: 30
                        radius: 6
                        color: "#D90F141B"
                        border.color: "#2A3441"
                        border.width: 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            Text {
                                renderType: Text.NativeRendering
                                text: qsTr("TAP CANVAS = DRAW  \u00B7  TAP LINE = LENGTH  \u00B7  TAP CORNER = ANGLE  \u00B7  DRAG \u25CF = RESIZE")
                                color: "#94A3B8"
                                font.family: "Consolas"
                                font.bold: true
                                font.pixelSize: 10
                            }
                            Item { Layout.fillWidth: true }
                            Text {
                                renderType: Text.NativeRendering
                                text: qsTr("\u25CF RED DOT = ACTIVE ENDPOINT")
                                color: "#F87171"
                                font.family: "Consolas"
                                font.bold: true
                                font.pixelSize: 10
                            }
                        }
                    }
                }

                // STEP 2 CANVAS: REAL Production RunExecutionCanvas (2D) + LiveScene3D (Qt Quick 3D)!
                Item {
                    visible: wizard.currentStep === 2
                    anchors.fill: parent

                    Production.RunExecutionCanvas {
                        id: wizardRunCanvas
                        anchors.fill: parent
                        sceneMode: "LIVE"
                        liveProjectionMode: "SIDE"
                        live3DActive: wizardLive3DLoader.status === Loader.Ready
                        liveCameraOrientation: wizard.liveCameraOrientation
                        liveStatusCardVisible: false
                        toolingAppearance: "SOLID"
                        onToolingAppearanceToggleRequested: toolingAppearance = (toolingAppearance === "TRANSLUCENT" ? "SOLID" : "TRANSLUCENT")
                        backgaugeFingerStyle: "ORIGINAL"
                        liveBendBadgesVisible: wizard.wizardTagsVisible && wizard.tagStyleMode === "CLASSIC"
                        metricUnits: false
                        guides: false
                        running: wizard.currentStep === 2 && wizard.simPlaying
                        simulatedPlayback: wizard.currentStep === 2 && wizard.simPlaying
                        simulatedFullSequence: true
                        simJogRamSpeedIpm: 5
                        simBendRamSpeedIpm: 5
                        physicalExecutionPhase: (wizard.simAtDepth && !wizard.simPlaying) ? "BEND_MOVE" : ""
                        physicalStartPosition: 0.0
                        physicalClampPosition: -1.0
                        physicalFinalPosition: -1.45
                        physicalRamPosition: (wizard.simAtDepth && !wizard.simPlaying) ? -1.45 : 0.0
                        backGaugeEnabled: true
                        backGaugeRetractDistanceIn: 2.0
                        backGaugeBumpOffDistanceIn: 0.25
                        autoClampDwellSeconds: 0
                        punchCoverageSideToleranceIn: 0
                        flatPatternContourRenderer: "classic"
                        onSimulatedCycleCompleted: {
                            if (wizard.sequence.length > 1)
                                wizard.activeSeqStep = (wizard.activeSeqStep + 1) % wizard.sequence.length
                        }
                        programName: wizard.partName
                        programPreviewJson: wizard.compiledPreviewJson
                        selectedBendIndex: wizard.activeSeqStep
                        selectedBend: wizard.compiledSelectedBend
                        programBends: wizard.compiledProgramBends
                        punchCatalog: wizard.dataStore && wizard.dataStore.punches ? wizard.dataStore.punches : []
                        dieCatalog: wizard.dataStore && wizard.dataStore.dies ? wizard.dataStore.dies : []
                        onRunRenderFrameChanged: {
                            var p = parsePreview()
                            if (p)
                                v5PreviewValidationError(p)
                            if (wizardLive3DLoader.status === Loader.Ready && wizardLive3DLoader.item) {
                                wizardLive3DLoader.item.syncFrame()
                                wizardLive3DLoader.parent.syncPunchContactFlush()
                            }
                        }
                        onSelectedBendIndexChanged: {
                            seqSwitchSyncTimer.restart()
                        }
                    }

                    Timer {
                        id: seqSwitchSyncTimer
                        interval: 60
                        repeat: false
                        onTriggered: {
                            if (wizardLive3DLoader.status === Loader.Ready && wizardLive3DLoader.item) {
                                wizardLive3DLoader.item.syncFrame()
                                wizardLive3DLoader.parent.syncPunchContactFlush()
                            }
                        }
                    }

                    Binding {
                        target: wizardRunCanvas
                        property: "physicalRamToTableOpening"
                        value: 8.25
                    }
                    Binding {
                        target: wizardRunCanvas
                        property: "physicalMaterialClampRatePercentage"
                        value: 5.0
                    }

                    // REAL Qt Quick 3D LiveScene3D (renders BOTH 2D Ortho Left Side & 3D ISO!)
                    function frameSideViewOnBendAction() {
                        if (wizardLive3DLoader.status !== Loader.Ready || !wizardLive3DLoader.item)
                            return
                        var live = wizardLive3DLoader.item
                        if (String(live.viewMode || "").indexOf("side") !== 0)
                            return
                        // Center directly on the bend action (x = 0, y = +0.5" = 5 scene units)
                        // and zoom out comfortably so punch, die, finger, and full part are clearly visible!
                        var maxSpanIn = Math.max(5.2, wizard.flatBlankLength * 0.78, wizard.backgaugeXForStep(wizard.activeSeqStep) * 1.65)
                        live.userAdjusted = true
                        live.applyFit(Qt.vector3d(0, 5, 0), maxSpanIn * 10, -120, 120)
                    }

                    Timer {
                        id: sideViewFrameTimer
                        interval: 180
                        repeat: false
                        onTriggered: parent.frameSideViewOnBendAction()
                    }

                    // Subtle Punch tone refinement (#637f9e vs default #8fabcc) + cache punchNode/partModel refs
                    function applyPunchTone(v3d) {
                        if (!v3d || !v3d.scene) return
                        var profileOrder = []
                        function walk(node) {
                            if (!node) return
                            if (node.geometry && node.materials && node.materials.length > 0) {
                                var gStr = String(node.geometry)
                                if (gStr.indexOf("LivePartMesh") >= 0)
                                    wizard.livePartModelRef = node
                                else if (gStr.indexOf("LiveProfileSolid") >= 0)
                                    profileOrder.push(node)
                            }
                            var kids = node.children || []
                            for (var k = 0; k < kids.length; ++k) walk(kids[k])
                        }
                        walk(v3d.scene)
                        // Order in LiveScene3D.qml: 0=table, 1=holder, 2=die, 3=punch
                        if (profileOrder.length > 3) {
                            wizard.livePunchNodeRef = profileOrder[3].parent
                            if (wizardRunCanvas.toolingAppearance !== "TRANSLUCENT") {
                                var mat = Qt.createQmlObject(
                                    'import QtQuick3D; DefaultMaterial { vertexColorsEnabled: false; cullMode: Material.NoCulling; lighting: DefaultMaterial.FragmentLighting; specularAmount: 0; diffuseColor: "#637f9e" }',
                                    wizard)
                                profileOrder[3].materials = [mat]
                            }
                        }
                    }

                    property real lastSimBendRawTipR: NaN

                    // Keep punch tip 100% flush with active bend bandTop during RUN / BEND, RUN / RETRACT, and AT DEPTH
                    // (avoids RunExecutionCanvas's -0.35" topChannelApexY clamp, retract jump, and stale over-penetration on sequence switch)
                    function syncPunchContactFlush() {
                        if (!wizard.livePunchNodeRef || !wizard.livePartGeomRef || !wizard.livePartModelRef)
                            return
                        var frame = wizardRunCanvas.live3DFrame()
                        if (!frame)
                            return
                        var phaseStr = String(frame.phase || "")
                        var isAtDepth = wizard.simAtDepth && !wizard.simPlaying
                        var isSimBend = (phaseStr === "RUN / BEND")
                        var isSimRetract = (phaseStr === "RUN / RETRACT")
                        if (!isAtDepth && !isSimBend && !isSimRetract) {
                            lastSimBendRawTipR = NaN
                            return
                        }
                        var anchors = wizard.livePartGeomRef.bendAnchors || []
                        for (var i = 0; i < anchors.length; ++i) {
                            var a = anchors[i]
                            if (a && a.active && a.bandTop !== undefined) {
                                var actualBandTop = a.bandTop + wizard.livePartModelRef.y
                                var targetY = actualBandTop * 10
                                if (isAtDepth) {
                                    wizard.livePunchNodeRef.y = targetY
                                } else if (isSimBend) {
                                    lastSimBendRawTipR = Number(frame.punchTipR)
                                    wizard.livePunchNodeRef.y = targetY
                                } else if (isSimRetract && isFinite(lastSimBendRawTipR) && actualBandTop < lastSimBendRawTipR) {
                                    // Smoothly remap retract from [lastSimBendRawTipR .. 2.15] to [actualBandTop .. 2.15] so there is zero jump
                                    var topR = 2.15
                                    var denom = Math.max(0.01, topR - lastSimBendRawTipR)
                                    var t = Math.max(0, Math.min(1, (Number(frame.punchTipR) - lastSimBendRawTipR) / denom))
                                    wizard.livePunchNodeRef.y = (actualBandTop + (topR - actualBandTop) * t) * 10
                                }
                                break
                            }
                        }
                    }

                    Loader {
                        id: wizardLive3DLoader
                        anchors.fill: parent
                        z: 3
                        active: wizard.currentStep === 2
                        source: "../../LiveScene3D.qml"
                        onLoaded: {
                            item.canvas = wizardRunCanvas
                            // Hide ONLY LiveScene3D's built-in left vertical strip & NOW pill (after layout settles, never View3D!)
                            Qt.callLater(function() {
                                if (!wizardLive3DLoader.item) return
                                var host = wizardLive3DLoader.item
                                for (var ci = 0; ci < host.children.length; ++ci) {
                                    var ch = host.children[ci]
                                    if (!ch) continue
                                    var isLeftStrip = (ch.x >= 2 && ch.x <= 16 && ch.y >= 30 && ch.y <= 55 && ch.width >= 40 && ch.width <= 95 && ch.height >= 150)
                                    var isNowPill = (ch.x >= 2 && ch.x <= 16 && ch.y >= 2 && ch.y <= 16 && ch.width >= 30 && ch.width <= 120 && ch.height >= 16 && ch.height <= 38)
                                    if (isLeftStrip || isNowPill)
                                        ch.visible = false
                                }
                                // Locate LivePartMesh (partGeom) inside View3D scene so our A/B/C tag overlay reads exact 3D hinge endpoints
                                function findPartGeom(node) {
                                    if (!node) return null
                                    if (node.geometry && node.geometry.bendAnchors !== undefined)
                                        return node.geometry
                                    var kids = node.children || []
                                    for (var k = 0; k < kids.length; ++k) {
                                        var found = findPartGeom(kids[k])
                                        if (found) return found
                                    }
                                    return null
                                }
                                for (var vi = 0; vi < host.children.length; ++vi) {
                                    var v3d = host.children[vi]
                                    if (v3d && v3d.scene) {
                                        wizard.liveView3DRef = v3d
                                        var pg = findPartGeom(v3d.scene)
                                        if (pg) wizard.livePartGeomRef = pg
                                        // Set side-view reference grid to 1" x 1" (scale 10 instead of 20)
                                        var sKids = v3d.scene.children || []
                                        for (var sk = 0; sk < sKids.length; ++sk) {
                                            var sn = sKids[sk]
                                            if (sn && sn.scale && Math.abs(sn.scale.x - 20) < 0.1
                                                    && Math.abs(sn.scale.y - 20) < 0.1
                                                    && Math.abs(sn.scale.z - 1) < 0.1
                                                    && Math.abs(sn.eulerRotation.x) < 1) {
                                                sn.scale = Qt.vector3d(10, 10, 1)
                                            }
                                        }
                                        wizardLive3DLoader.parent.applyPunchTone(v3d)
                                        break
                                    }
                                }
                            })
                            item.setViewMode((wizard.simViewMode === "2D") ? "side-left" : "iso")
                            if (wizard.simViewMode === "2D")
                                sideViewFrameTimer.restart()
                        }
                    }

                    // Integrated 3D Tag Overlay (STENCIL / EDGE / HYBRID — CLASSIC uses LiveScene3D's built-in badges)
                    Canvas {
                        id: integratedTagsCanvas
                        anchors.fill: parent
                        // Tag text as sharp QML Text (see profileCanvas.textLabels).
                        property var textLabels: []
                        Repeater {
                            model: integratedTagsCanvas.textLabels
                            Text {
                                required property var modelData
                                x: Math.round(modelData.x - implicitWidth / 2)
                                y: Math.round(modelData.y - implicitHeight / 2)
                                rotation: modelData.r || 0
                                text: modelData.t
                                color: modelData.c
                                style: modelData.o ? Text.Outline : Text.Normal
                                styleColor: modelData.o || "transparent"
                                font.family: "Consolas"
                                font.bold: true
                                font.pixelSize: modelData.s
                                renderType: (modelData.r || 0) === 0 ? Text.NativeRendering : Text.QtRendering
                            }
                        }
                        z: 6
                        visible: wizard.currentStep === 2 && wizard.wizardTagsVisible
                            && wizard.tagStyleMode !== "CLASSIC"
                            && wizardLive3DLoader.status === Loader.Ready
                        property int tick: wizardLive3DLoader.status === Loader.Ready && wizardLive3DLoader.item ? wizardLive3DLoader.item.badgeTick : 0
                        property string styleMode: wizard.tagStyleMode
                        property string vMode: wizardLive3DLoader.status === Loader.Ready && wizardLive3DLoader.item ? String(wizardLive3DLoader.item.viewMode || "") : ""
                        property var geomRef: wizard.livePartGeomRef
                        onTickChanged: requestPaint()
                        onStyleModeChanged: requestPaint()
                        onVModeChanged: requestPaint()
                        onGeomRefChanged: requestPaint()
                        onWidthChanged: requestPaint()
                        onHeightChanged: requestPaint()

                        onPaint: {
                            var ctx = getContext("2d")
                            ctx.reset()
                            var lbls = []
                            // Clear with a distinct array: re-assigning the same array object
                            // later would not emit textLabelsChanged and the Repeater stays empty.
                            textLabels = []
                            var live = wizardLive3DLoader.item
                            var pg = wizard.livePartGeomRef
                            if (!live || !pg || !pg.bendAnchors || live.transitioning) return
                            var anchors = pg.bendAnchors
                            var isSide = vMode.indexOf("side") === 0
                            var isIso = vMode === "iso"
                            var isTop = vMode === "top" || vMode === "top-ortho"
                            var m = styleMode.toUpperCase()
                            var isStencil = (m === "STENCIL" || m === "A")
                            var isEdge = (m === "EDGE" || m === "B")
                            var isHybrid = (m === "HYBRID" || m === "C")

                            // STENCIL (Option A): Surface Stencil ONLY in 3D ISO (hidden in 2D side)
                            if (isStencil && !isIso) return

                            for (var i = 0; i < anchors.length; ++i) {
                                var a = anchors[i]
                                if (!a) continue
                                var role = live.bendRole(a)
                                if (role === "now") continue
                                var p0 = live.screenOf(a.sx, a.sy, a.sz)
                                var p1 = live.screenOf(a.ex, a.ey, a.ez)
                                var pm = live.screenOf(a.x, a.y, a.z)
                                if (!isFinite(pm.x) || !isFinite(pm.y)) continue

                                var isNext = (role === "next")
                                var lbl = String(a.label || "") + (isNext ? " NEXT" : "")

                                if (isStencil || (isHybrid && (isIso || isTop))) {
                                    // SURFACE STENCIL: Engraved/printed directly along the 3D bend line on the sheet metal!
                                    var dx = p1.x - p0.x, dy = p1.y - p0.y
                                    var ang = Math.atan2(dy, dx)
                                    if (ang > Math.PI / 2) ang -= Math.PI
                                    else if (ang < -Math.PI / 2) ang += Math.PI

                                    var nearEnd = (p0.y >= p1.y) ? p0 : p1
                                    var farEnd = (p0.y >= p1.y) ? p1 : p0
                                    var tPos = isHybrid ? 0.22 : 0.30
                                    var tx = nearEnd.x + (farEnd.x - nearEnd.x) * tPos
                                    var ty = nearEnd.y + (farEnd.y - nearEnd.y) * tPos

                                    // Baseline 4 px above the bend line, rotated with it.
                                    var off = 4 + (isNext ? 6.5 : 6)
                                    lbls.push({ t: lbl, x: tx + Math.sin(ang) * off, y: ty - Math.cos(ang) * off,
                                        r: ang * 180 / Math.PI, s: isNext ? 11 : 10,
                                        c: isNext ? "#1D4ED8" : "#2B3442",
                                        o: isNext ? "#D9FFFFFF" : "#A6FFFFFF" })
                                } else if (isEdge) {
                                    // EDGE MINI-TAGS: Anchored outside the nearest free sheet edge with a subtle leader tick
                                    var eNear = (p0.y >= p1.y) ? p0 : p1
                                    var eFar = (p0.y >= p1.y) ? p1 : p0
                                    var edx = eNear.x - eFar.x, edy = eNear.y - eFar.y
                                    var elen = Math.max(1, Math.hypot(edx, edy))
                                    var ux = isSide ? 0 : (edx / elen)
                                    var uy = isSide ? -1 : (edy / elen)
                                    var ox = eNear.x + ux * (isSide ? 0 : 18)
                                    var oy = eNear.y + uy * (isSide ? 18 : 18)

                                    ctx.save()
                                    ctx.strokeStyle = isNext ? "rgba(59, 130, 246, 0.8)" : "rgba(148, 163, 184, 0.45)"
                                    ctx.lineWidth = 1.2
                                    ctx.beginPath()
                                    ctx.moveTo(eNear.x, eNear.y)
                                    ctx.lineTo(ox, oy)
                                    ctx.stroke()

                                    ctx.font = "bold 10px Consolas"
                                    var tw = ctx.measureText(lbl).width + 10
                                    var th = 18
                                    ctx.fillStyle = isNext ? "rgba(219, 234, 254, 0.92)" : "rgba(15, 23, 42, 0.65)"
                                    ctx.strokeStyle = isNext ? "#3B82F6" : "rgba(148, 163, 184, 0.55)"
                                    ctx.lineWidth = 1
                                    ctx.beginPath()
                                    ctx.roundedRect(ox - tw / 2, oy - th / 2, tw, th, 4, 4)
                                    ctx.fill(); ctx.stroke()
                                    ctx.restore()
                                    lbls.push({ t: lbl, x: ox, y: oy, s: 10, c: isNext ? "#1D4ED8" : "#CBD5E1" })
                                } else if (isHybrid && isSide) {
                                    // HYBRID 2D SIDE: Minimalist micro-markers floating slightly above bend vertex
                                    lbls.push({ t: String(a.label || ""), x: pm.x, y: pm.y - 16, s: 10,
                                        c: isNext ? "#38BDF8" : "#B8CBD5E1" })
                                }
                            }
                            textLabels = lbls
                        }
                    }

                    Connections {
                        target: wizardLive3DLoader.status === Loader.Ready ? wizardLive3DLoader.item : null
                        function onFramesSeenChanged() {
                            wizardLive3DLoader.parent.syncPunchContactFlush()
                            if (wizardLive3DLoader.item && wizardLive3DLoader.item.framesSeen <= 3
                                    && String(wizardLive3DLoader.item.viewMode || "").indexOf("side") === 0)
                                sideViewFrameTimer.restart()
                        }
                    }

                    // 3D ViewCube hidden for now (until camera orbit sync is wired)
                    Production.LiveIsometricViewCube {
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.rightMargin: 12
                        anchors.bottomMargin: 58
                        scale: 0.72
                        transformOrigin: Item.BottomRight
                        z: 8
                        visible: false
                        orientation: wizard.liveCameraOrientation
                        onOrientationRequested: function(ori) {
                            wizard.liveCameraOrientation = ori
                        }
                    }

                    // Unified Sleek Top HUD Bar (Step Pill · View Modes · Fit · Overlays)
                    Rectangle {
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.margins: 10
                        height: 36
                        radius: 7
                        z: 10
                        color: "#EB0F141B"
                        border.color: "#2A3441"
                        border.width: 1

                        readonly property var liveItem: wizardLive3DLoader.status === Loader.Ready ? wizardLive3DLoader.item : null
                        readonly property string curMode: liveItem ? String(liveItem.viewMode || "") : (wizard.simViewMode === "2D" ? "side-left" : "iso")

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 8
                            spacing: 6

                            // Step / Active Bend Pill
                            Rectangle {
                                Layout.preferredHeight: 24
                                implicitWidth: simBadgeRow.implicitWidth + 14
                                radius: 5
                                color: wizard.stepHasCollision(wizard.activeSeqStep) ? "#7F1D1D" : "#1E293B"
                                border.color: wizard.stepHasCollision(wizard.activeSeqStep) ? "#EF4444" : "#334155"
                                border.width: 1

                                RowLayout {
                                    id: simBadgeRow
                                    anchors.centerIn: parent
                                    spacing: 6
                                    Text {
                                        renderType: Text.NativeRendering
                                        text: qsTr("STEP %1/%2 \u00B7 B%3")
                                            .arg(wizard.activeSeqStep + 1)
                                            .arg(wizard.sequence.length)
                                            .arg(wizard.sequence.length > 0 ? (wizard.sequence[wizard.activeSeqStep].bendIdx + 1) : 1)
                                        color: "#FFFFFF"
                                        font.family: "Consolas"
                                        font.bold: true
                                        font.pixelSize: 10
                                    }
                                    Rectangle {
                                        visible: wizard.sequence.length > 0 && wizard.sequence[wizard.activeSeqStep].flipped
                                        Layout.preferredHeight: 16
                                        implicitWidth: flipLbl.implicitWidth + 8
                                        radius: 3
                                        color: "#F59E0B"
                                        Text {
                                            id: flipLbl
                                            anchors.centerIn: parent
                                            renderType: Text.NativeRendering
                                            text: "180\u00B0"
                                            color: "#1C1917"
                                            font.family: "Segoe UI"
                                            font.bold: true
                                            font.pixelSize: 9
                                        }
                                    }
                                }
                            }

                            Item { Layout.fillWidth: true }

                            // View Mode Segmented Control (2D L · 2D R · TOP · 3D ISO)
                            Rectangle {
                                Layout.preferredHeight: 26
                                implicitWidth: viewSegRow.implicitWidth + 4
                                radius: 5
                                color: "#141B24"
                                border.color: "#2D3B4E"
                                border.width: 1

                                RowLayout {
                                    id: viewSegRow
                                    anchors.centerIn: parent
                                    spacing: 2
                                    Repeater {
                                        model: [
                                            { id: "side-left", label: "2D L", is2d: true },
                                            { id: "side-right", label: "2D R", is2d: true },
                                            { id: "top-ortho", label: "TOP", is2d: false },
                                            { id: "iso", label: "3D ISO", is2d: false }
                                        ]
                                        delegate: Rectangle {
                                            id: vmBtn
                                            required property var modelData
                                            readonly property bool on: (wizardLive3DLoader.status === Loader.Ready && wizardLive3DLoader.item)
                                                ? String(wizardLive3DLoader.item.viewMode || "") === modelData.id
                                                : ((modelData.id === "side-left" && wizard.simViewMode === "2D") || (modelData.id === "iso" && wizard.simViewMode === "3D"))
                                            Layout.preferredHeight: 22
                                            implicitWidth: vmTxt.implicitWidth + 14
                                            radius: 4
                                            color: on ? "#2D83B2" : (vmMa.containsMouse ? "#1E293B" : "transparent")
                                            Text {
                                                id: vmTxt
                                                anchors.centerIn: parent
                                                renderType: Text.NativeRendering
                                                text: vmBtn.modelData.label
                                                color: vmBtn.on ? "#FFFFFF" : "#94A3B8"
                                                font.family: "Segoe UI"
                                                font.bold: true
                                                font.pixelSize: 10
                                            }
                                            MouseArea {
                                                id: vmMa
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                onClicked: {
                                                    wizard.simViewMode = vmBtn.modelData.is2d ? "2D" : "3D"
                                                    if (wizardLive3DLoader.status === Loader.Ready && wizardLive3DLoader.item) {
                                                        wizardLive3DLoader.item.setViewMode(vmBtn.modelData.id)
                                                        if (vmBtn.modelData.is2d)
                                                            sideViewFrameTimer.restart()
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            // Framing Group (ALL · PART · BEND)
                            Rectangle {
                                Layout.preferredHeight: 26
                                implicitWidth: fitSegRow.implicitWidth + 4
                                radius: 5
                                color: "#141B24"
                                border.color: "#2D3B4E"
                                border.width: 1

                                RowLayout {
                                    id: fitSegRow
                                    anchors.centerIn: parent
                                    spacing: 2
                                    Repeater {
                                        model: [
                                            { label: "ALL", fit: false, closeUp: false },
                                            { label: "PART", fit: true, closeUp: false },
                                            { label: "BEND", fit: true, closeUp: true }
                                        ]
                                        delegate: Rectangle {
                                            id: fitBtn
                                            required property var modelData
                                            readonly property bool on: wizardLive3DLoader.status === Loader.Ready && wizardLive3DLoader.item
                                                && wizardLive3DLoader.item.partOnly === modelData.fit
                                                && wizardLive3DLoader.item.bendCloseUp === modelData.closeUp
                                            Layout.preferredHeight: 22
                                            implicitWidth: fitTxt.implicitWidth + 12
                                            radius: 4
                                            color: on ? "#0F766E" : (fitMa.containsMouse ? "#1E293B" : "transparent")
                                            Text {
                                                id: fitTxt
                                                anchors.centerIn: parent
                                                renderType: Text.NativeRendering
                                                text: fitBtn.modelData.label
                                                color: fitBtn.on ? "#FFFFFF" : "#94A3B8"
                                                font.family: "Segoe UI"
                                                font.bold: true
                                                font.pixelSize: 10
                                            }
                                            MouseArea {
                                                id: fitMa
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                onClicked: {
                                                    if (wizardLive3DLoader.status === Loader.Ready && wizardLive3DLoader.item)
                                                        wizardLive3DLoader.item.fitView(fitBtn.modelData.fit, fitBtn.modelData.closeUp)
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            // Overlay Toggles (TAGS ON/OFF using Settings style · PUNCH)
                            RowLayout {
                                spacing: 4
                                Rectangle {
                                    readonly property bool on: wizard.wizardTagsVisible
                                    Layout.preferredHeight: 26
                                    implicitWidth: tagsTxt.implicitWidth + 14
                                    radius: 5
                                    color: on ? "#164E63" : "#141B24"
                                    border.color: on ? "#38BDF8" : "#2D3B4E"
                                    border.width: 1
                                    Text { id: tagsTxt; anchors.centerIn: parent; renderType: Text.NativeRendering; text: "TAGS"; color: parent.on ? "#E0F2FE" : "#94A3B8"; font.family: "Segoe UI"; font.bold: true; font.pixelSize: 10 }
                                    MouseArea {
                                        anchors.fill: parent
                                        onClicked: wizard.wizardTagsVisible = !wizard.wizardTagsVisible
                                    }
                                }
                                Rectangle {
                                    readonly property bool on: wizardRunCanvas.toolingAppearance !== "TRANSLUCENT"
                                    Layout.preferredHeight: 26
                                    implicitWidth: punchTogTxt.implicitWidth + 14
                                    radius: 5
                                    color: on ? "#164E63" : "#141B24"
                                    border.color: on ? "#38BDF8" : "#2D3B4E"
                                    border.width: 1
                                    Text { id: punchTogTxt; anchors.centerIn: parent; renderType: Text.NativeRendering; text: "PUNCH"; color: parent.on ? "#E0F2FE" : "#94A3B8"; font.family: "Segoe UI"; font.bold: true; font.pixelSize: 10 }
                                    MouseArea {
                                        anchors.fill: parent
                                        onClicked: wizardRunCanvas.toolingAppearanceToggleRequested()
                                    }
                                }
                            }
                        }
                    }

                    // Bottom Playback Controls
                    Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.margins: 10
                        height: 40
                        radius: 6
                        z: 10
                        color: "#F50F141B"
                        border.color: "#2A3441"
                        border.width: 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 8

                            Rectangle {
                                Layout.preferredWidth: 96
                                Layout.preferredHeight: 28
                                radius: 5
                                color: "#2A313C"
                                Text { anchors.centerIn: parent; renderType: Text.NativeRendering; text: "\u25C0  PREV"; color: "#F8FAFC"; font.bold: true; font.pixelSize: 11 }
                                MouseArea { anchors.fill: parent; onClicked: wizard.activeSeqStep = Math.max(0, wizard.activeSeqStep - 1) }
                            }

                            Rectangle {
                                Layout.preferredWidth: 96
                                Layout.preferredHeight: 28
                                radius: 5
                                color: "#2D83B2"
                                Text { anchors.centerIn: parent; renderType: Text.NativeRendering; text: "NEXT  \u25B6"; color: "#FFFFFF"; font.bold: true; font.pixelSize: 11 }
                                MouseArea { anchors.fill: parent; onClicked: wizard.activeSeqStep = Math.min(wizard.sequence.length - 1, wizard.activeSeqStep + 1) }
                            }

                            Rectangle {
                                Layout.preferredWidth: 112
                                Layout.preferredHeight: 28
                                radius: 5
                                color: wizard.simPlaying ? "#D97706" : "#15803D"
                                Text {
                                    anchors.centerIn: parent
                                    renderType: Text.NativeRendering
                                    text: wizard.simPlaying ? "\u23F8  PAUSE" : "\u25B6  PLAY SIM"
                                    color: "#FFFFFF"
                                    font.bold: true
                                    font.pixelSize: 11
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    onClicked: {
                                        wizard.simPlaying = !wizard.simPlaying
                                        if (wizard.simPlaying) wizard.simAtDepth = false
                                    }
                                }
                            }

                            Rectangle {
                                Layout.preferredWidth: 104
                                Layout.preferredHeight: 28
                                radius: 5
                                color: wizard.simAtDepth && !wizard.simPlaying ? "#0369A1" : "#2A313C"
                                border.color: wizard.simAtDepth && !wizard.simPlaying ? "#38BDF8" : "#475569"
                                border.width: 1
                                Text {
                                    anchors.centerIn: parent
                                    renderType: Text.NativeRendering
                                    text: wizard.simAtDepth && !wizard.simPlaying ? "\u2B07  AT DEPTH" : "\u2B07  DEPTH"
                                    color: "#FFFFFF"
                                    font.bold: true
                                    font.pixelSize: 10
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    onClicked: {
                                        wizard.simPlaying = false
                                        wizard.simAtDepth = !wizard.simAtDepth
                                    }
                                }
                            }

                            Item { Layout.fillWidth: true }
                        }
                    }
                }
            }

            // -----------------------------------------------------------------
            // RIGHT INSPECTOR (340px)
            // -----------------------------------------------------------------
            Rectangle {
                Layout.preferredWidth: 340
                Layout.fillHeight: true
                radius: 8
                color: "#FFFFFF"
                border.color: "#CBD5E1"
                border.width: 1

                // STEP 1 RIGHT INSPECTOR: Flange & Bend Dimension Editor
                ColumnLayout {
                    visible: wizard.currentStep === 1
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 10

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            Layout.fillWidth: true
                            renderType: Text.NativeRendering
                            text: qsTr("SELECTED FLANGE (F%1)").arg(wizard.selectedFlange + 1)
                            color: "#2D83B2"
                            font.family: "Segoe UI"
                            font.bold: true
                            font.pixelSize: 11
                            font.letterSpacing: 0.6
                        }
                        Rectangle {
                            Layout.preferredHeight: 22
                            implicitWidth: refPillLbl.implicitWidth + 14
                            radius: 4
                            color: wizard.flangeRef(wizard.selectedFlange) === "outside" ? "#0369A1" : "#0F766E"
                            Text {
                                id: refPillLbl
                                anchors.centerIn: parent
                                renderType: Text.NativeRendering
                                text: wizard.flangeRef(wizard.selectedFlange).toUpperCase()
                                color: "#FFFFFF"
                                font.family: "Segoe UI"
                                font.bold: true
                                font.pixelSize: 9
                            }
                            MouseArea {
                                anchors.fill: parent
                                onClicked: wizard.setFlangeRef(
                                    wizard.selectedFlange,
                                    wizard.flangeRef(wizard.selectedFlange) === "outside" ? "inside" : "outside")
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 5
                        SmallStepBtn { label: "-0.5"; onClicked: wizard.updateSelectedFlange(-0.5) }
                        SmallStepBtn { label: "-0.1"; onClicked: wizard.updateSelectedFlange(-0.1) }
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 42
                            radius: 6
                            color: flgValMouse.pressed ? "#E0F2FE" : "#F0F9FF"
                            border.color: wizard.flangeRef(wizard.selectedFlange) === "outside" ? "#2D83B2" : "#0F766E"
                            border.width: 2
                            Text {
                                anchors.centerIn: parent
                                renderType: Text.NativeRendering
                                text: (wizard.flanges[wizard.selectedFlange] ? Number(wizard.flanges[wizard.selectedFlange].len).toFixed(3) : "1.000") + "\""
                                color: "#0F172A"
                                font.family: "Consolas"
                                font.bold: true
                                font.pixelSize: 16
                            }
                            MouseArea {
                                id: flgValMouse
                                anchors.fill: parent
                                onClicked: wizard.openKeypad("flange")
                            }
                        }
                        SmallStepBtn { label: "+0.1"; onClicked: wizard.updateSelectedFlange(0.1) }
                        SmallStepBtn { label: "+0.5"; onClicked: wizard.updateSelectedFlange(0.5) }
                    }

                    // Per-Segment Dual Outside / Inside Selector & Live Comparison Bar
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        Rectangle {
                            readonly property bool isOut: wizard.flangeRef(wizard.selectedFlange) === "outside"
                            Layout.fillWidth: true
                            Layout.preferredHeight: 30
                            radius: 5
                            color: isOut ? "#E0F2FE" : "#F8FAFC"
                            border.color: isOut ? "#2D83B2" : "#E2E8F0"
                            border.width: isOut ? 2 : 1
                            Text {
                                anchors.centerIn: parent
                                renderType: Text.NativeRendering
                                text: "OUT: " + wizard.flangeOutsideLen(wizard.selectedFlange).toFixed(3) + "\""
                                color: parent.isOut ? "#0369A1" : "#475569"
                                font.family: "Consolas"
                                font.bold: true
                                font.pixelSize: 11
                            }
                            MouseArea { anchors.fill: parent; onClicked: wizard.setFlangeRef(wizard.selectedFlange, "outside") }
                        }
                        Rectangle {
                            readonly property bool isIn: wizard.flangeRef(wizard.selectedFlange) === "inside"
                            Layout.fillWidth: true
                            Layout.preferredHeight: 30
                            radius: 5
                            color: isIn ? "#CCFBF1" : "#F8FAFC"
                            border.color: isIn ? "#0F766E" : "#E2E8F0"
                            border.width: isIn ? 2 : 1
                            Text {
                                anchors.centerIn: parent
                                renderType: Text.NativeRendering
                                text: "IN: " + wizard.flangeInsideLen(wizard.selectedFlange).toFixed(3) + "\""
                                color: parent.isIn ? "#0F766E" : "#475569"
                                font.family: "Consolas"
                                font.bold: true
                                font.pixelSize: 11
                            }
                            MouseArea { anchors.fill: parent; onClicked: wizard.setFlangeRef(wizard.selectedFlange, "inside") }
                        }
                    }

                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: "#E2E8F0" }

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            Layout.fillWidth: true
                            renderType: Text.NativeRendering
                            text: qsTr("SELECTED BEND (B%1)").arg(wizard.selectedBend + 1)
                            color: "#D97706"
                            font.family: "Segoe UI"
                            font.bold: true
                            font.pixelSize: 11
                            font.letterSpacing: 0.6
                        }
                        Rectangle {
                            Layout.preferredWidth: 84
                            Layout.preferredHeight: 28
                            radius: 5
                            color: "#1E232A"
                            Text {
                                anchors.centerIn: parent
                                renderType: Text.NativeRendering
                                text: (wizard.bends[wizard.selectedBend] && wizard.bends[wizard.selectedBend].dir === "up") ? "\u2191 UP" : "\u2193 DOWN"
                                color: "#FBBF24"
                                font.family: "Segoe UI"
                                font.bold: true
                                font.pixelSize: 11
                            }
                            MouseArea { anchors.fill: parent; onClicked: wizard.toggleSelectedBendDir() }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 5
                        SmallStepBtn { label: "-5\u00B0"; onClicked: wizard.updateSelectedBendAngle(-5) }
                        SmallStepBtn { label: "-1\u00B0"; onClicked: wizard.updateSelectedBendAngle(-1) }
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 42
                            radius: 6
                            color: angValMouse.pressed ? "#FEF3C7" : "#FFFBEB"
                            border.color: "#D97706"
                            border.width: 2
                            Text {
                                anchors.centerIn: parent
                                renderType: Text.NativeRendering
                                text: (wizard.bends[wizard.selectedBend] ? Number(wizard.bends[wizard.selectedBend].angle).toFixed(1) : "90.0") + "\u00B0"
                                color: "#0F172A"
                                font.family: "Consolas"
                                font.bold: true
                                font.pixelSize: 16
                            }
                            MouseArea {
                                id: angValMouse
                                anchors.fill: parent
                                enabled: wizard.bends.length > 0
                                onClicked: wizard.openKeypad("angle")
                            }
                        }
                        SmallStepBtn { label: "+1\u00B0"; onClicked: wizard.updateSelectedBendAngle(1) }
                        SmallStepBtn { label: "+5\u00B0"; onClicked: wizard.updateSelectedBendAngle(5) }
                    }

                    // Delem Bend Type Selector (AIR · HEM · BUMP)
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 5
                        Repeater {
                            model: [
                                { k: "air", lbl: "AIR BEND" },
                                { k: "hem", lbl: "HEM 30\u00B0" },
                                { k: "bump", lbl: "BUMP R" }
                            ]
                            delegate: Rectangle {
                                id: btBtn
                                required property var modelData
                                readonly property string curType: (wizard.bends[wizard.selectedBend] && wizard.bends[wizard.selectedBend].bendType) ? wizard.bends[wizard.selectedBend].bendType : "air"
                                readonly property bool on: curType === modelData.k
                                Layout.fillWidth: true
                                Layout.preferredHeight: 28
                                radius: 5
                                color: on ? "#1E232A" : "#F8FAFC"
                                border.color: on ? "#D97706" : "#CBD5E1"
                                border.width: on ? 2 : 1
                                Text {
                                    anchors.centerIn: parent
                                    renderType: Text.NativeRendering
                                    text: btBtn.modelData.lbl
                                    color: btBtn.on ? "#FBBF24" : "#475569"
                                    font.family: "Segoe UI"
                                    font.bold: true
                                    font.pixelSize: 10
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    enabled: wizard.bends.length > 0
                                    onClicked: wizard.setSelectedBendType(btBtn.modelData.k)
                                }
                            }
                        }
                        Rectangle {
                            visible: wizard.bends[wizard.selectedBend] && wizard.bends[wizard.selectedBend].bendType === "bump"
                            Layout.preferredWidth: 86
                            Layout.preferredHeight: 28
                            radius: 5
                            color: "#FFFBEB"
                            border.color: "#D97706"
                            border.width: 1
                            Text {
                                anchors.centerIn: parent
                                renderType: Text.NativeRendering
                                text: "R" + Number(wizard.bends[wizard.selectedBend] ? (wizard.bends[wizard.selectedBend].bumpRadius || 0.75) : 0.75).toFixed(2)
                                    + "\" (" + (wizard.bends[wizard.selectedBend] ? (wizard.bends[wizard.selectedBend].bumpSteps || 5) : 5) + ")"
                                color: "#92400E"
                                font.family: "Consolas"
                                font.bold: true
                                font.pixelSize: 10
                            }
                            MouseArea { anchors.fill: parent; onClicked: wizard.openKeypad("bumpRadius") }
                        }
                    }

                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: "#E2E8F0" }

                    Text {
                        renderType: Text.NativeRendering
                        text: qsTr("PROFILE SEGMENTS (TAP TO EDIT)")
                        color: "#475569"
                        font.family: "Segoe UI"
                        font.bold: true
                        font.pixelSize: 10
                        font.letterSpacing: 0.6
                    }

                    // Scrollable Segment List (safe for up to 8 flanges on touchscreen)
                    Flickable {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        contentWidth: width
                        contentHeight: segListCol.implicitHeight
                        clip: true

                        ColumnLayout {
                            id: segListCol
                            width: parent.width
                            spacing: 4
                            Repeater {
                                model: wizard.flanges.length
                                delegate: Rectangle {
                                    id: segRow
                                    required property int index
                                    readonly property bool sel: wizard.selectedFlange === index
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 34
                                    radius: 5
                                    color: sel ? "#F0F9FF" : "#F8FAFC"
                                    border.color: sel ? "#2D83B2" : "#E2E8F0"
                                    border.width: 1

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 10
                                        anchors.rightMargin: 10
                                        Text {
                                            renderType: Text.NativeRendering
                                            text: "F" + (segRow.index + 1)
                                            color: "#2D83B2"
                                            font.family: "Consolas"
                                            font.bold: true
                                            font.pixelSize: 11
                                        }
                                        Text {
                                            Layout.fillWidth: true
                                            renderType: Text.NativeRendering
                                            text: wizard.flangeOutsideLen(segRow.index).toFixed(2) + "\" OUT \u00B7 "
                                                + wizard.flangeInsideLen(segRow.index).toFixed(2) + "\" IN"
                                            color: "#0F172A"
                                            font.family: "Consolas"
                                            font.bold: true
                                            font.pixelSize: 11
                                        }
                                        Text {
                                            visible: segRow.index < wizard.bends.length
                                            renderType: Text.NativeRendering
                                            text: segRow.index < wizard.bends.length
                                                ? ("B" + (segRow.index + 1) + " " + Number(wizard.bends[segRow.index].angle).toFixed(0) + "\u00B0")
                                                : qsTr("END")
                                            color: "#64748B"
                                            font.family: "Consolas"
                                            font.bold: true
                                            font.pixelSize: 10
                                        }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        onClicked: {
                                            wizard.selectedFlange = segRow.index
                                            wizard.step1SelectionKind = "flange"
                                            if (segRow.index === 0)
                                                wizard.activeDrawEnd = "start"
                                            else if (segRow.index === wizard.flanges.length - 1)
                                                wizard.activeDrawEnd = "end"
                                            if (wizard.bends.length > 0)
                                                wizard.selectedBend = Math.min(segRow.index, wizard.bends.length - 1)
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Live Tonnage, Radius & Blank Card
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 54
                        radius: 6
                        color: "#1E232A"
                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 6
                            ColumnLayout {
                                spacing: 1
                                Text { renderType: Text.NativeRendering; text: qsTr("FLAT BLANK"); color: "#94A3B8"; font.bold: true; font.pixelSize: 8 }
                                Text { renderType: Text.NativeRendering; text: wizard.flatBlankLength.toFixed(3) + "\""; color: "#38BDF8"; font.family: "Consolas"; font.bold: true; font.pixelSize: 13 }
                            }
                            Item { Layout.fillWidth: true }
                            ColumnLayout {
                                spacing: 1
                                Text { Layout.alignment: Qt.AlignHCenter; renderType: Text.NativeRendering; text: qsTr("IR / OR"); color: "#94A3B8"; font.bold: true; font.pixelSize: 8 }
                                Text { Layout.alignment: Qt.AlignHCenter; renderType: Text.NativeRendering; text: wizard.insideRadius.toFixed(2) + "\" / " + wizard.outsideRadius.toFixed(2) + "\""; color: "#E2E8F0"; font.family: "Consolas"; font.bold: true; font.pixelSize: 11 }
                            }
                            Item { Layout.fillWidth: true }
                            ColumnLayout {
                                spacing: 1
                                Text { Layout.alignment: Qt.AlignRight; renderType: Text.NativeRendering; text: qsTr("TONNAGE"); color: "#94A3B8"; font.bold: true; font.pixelSize: 8 }
                                Text { Layout.alignment: Qt.AlignRight; renderType: Text.NativeRendering; text: wizard.estTonnage.toFixed(1) + " T"; color: wizard.estTonnage > 12.5 ? "#F87171" : "#4ADE80"; font.family: "Consolas"; font.bold: true; font.pixelSize: 13 }
                            }
                        }
                    }
                }

                // STEP 2 RIGHT INSPECTOR: Auto-Compute + Bend Sequence Order
                ColumnLayout {
                    visible: wizard.currentStep === 2
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 10

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 38
                        radius: 6
                        color: computeMouse.pressed ? "#1E5F82" : "#2D83B2"
                        Text {
                            anchors.centerIn: parent
                            renderType: Text.NativeRendering
                            text: "\u2699  " + qsTr("AUTO COMPUTE SEQUENCE")
                            color: "#FFFFFF"
                            font.family: "Segoe UI"
                            font.bold: true
                            font.pixelSize: 12
                        }
                        MouseArea {
                            id: computeMouse
                            anchors.fill: parent
                            onClicked: wizard.autoComputeSequence()
                        }
                    }

                    Text {
                        renderType: Text.NativeRendering
                        text: qsTr("BEND SEQUENCE (TAP TO SIMULATE)")
                        color: "#475569"
                        font.family: "Segoe UI"
                        font.bold: true
                        font.pixelSize: 10
                        font.letterSpacing: 0.6
                    }

                    Flickable {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        contentWidth: width
                        contentHeight: seqListCol.implicitHeight
                        clip: true

                        ColumnLayout {
                            id: seqListCol
                            width: parent.width
                            spacing: 8
                            Repeater {
                                model: wizard.sequence.length
                                delegate: Rectangle {
                                    id: sqCard
                                    required property int index
                                    readonly property var item: wizard.sequence[index]
                                    readonly property var bendObj: wizard.bends[item.bendIdx] || ({ angle: 90, dir: "up", bendType: "air" })
                                    readonly property bool active: wizard.activeSeqStep === index
                                    readonly property bool col: wizard.stepHasCollision(index)
                                    Layout.fillWidth: true
                                    implicitHeight: sqInnerCol.implicitHeight + 16
                                    radius: 7
                                    color: col ? "#FFF5F5" : (active ? "#F0F9FF" : "#FFFFFF")
                                    border.color: col ? "#EF4444" : (active ? "#2D83B2" : "#CBD5E1")
                                    border.width: active || col ? 2 : 1
                                    clip: true

                                    // Clean card shell (no left vertical accent line)
                                    MouseArea {
                                        anchors.fill: parent
                                        onClicked: wizard.activeSeqStep = sqCard.index
                                    }

                                    ColumnLayout {
                                        id: sqInnerCol
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.top: parent.top
                                        anchors.margins: 8
                                        spacing: 7

                                        // Row 1: Step Badge + Bend ID + Angle + Dir/Type + Touch Reorder
                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 6

                                            Rectangle {
                                                Layout.preferredWidth: 22
                                                Layout.preferredHeight: 22
                                                radius: 11
                                                color: sqCard.col ? "#DC2626" : (sqCard.active ? "#2D83B2" : "#1E232A")
                                                Text {
                                                    anchors.centerIn: parent
                                                    renderType: Text.NativeRendering
                                                    text: String(sqCard.index + 1)
                                                    color: "#FFFFFF"
                                                    font.bold: true
                                                    font.pixelSize: 11
                                                }
                                            }

                                            Text {
                                                renderType: Text.NativeRendering
                                                text: "B" + (sqCard.item.bendIdx + 1) + " \u00B7 " + Number(sqCard.bendObj.angle).toFixed(1) + "\u00B0"
                                                color: "#0F172A"
                                                font.family: "Consolas"
                                                font.bold: true
                                                font.pixelSize: 12
                                            }

                                            Rectangle {
                                                Layout.preferredHeight: 20
                                                implicitWidth: dirChipTxt.implicitWidth + 10
                                                radius: 4
                                                color: "#F1F5F9"
                                                border.color: "#CBD5E1"
                                                border.width: 1
                                                Text {
                                                    id: dirChipTxt
                                                    anchors.centerIn: parent
                                                    renderType: Text.NativeRendering
                                                    text: sqCard.bendObj.bendType === "hem"
                                                        ? "HEM"
                                                        : (sqCard.bendObj.bendType === "bump"
                                                            ? "BUMP"
                                                            : (sqCard.bendObj.dir === "up" ? "\u2191 UP" : "\u2193 DOWN"))
                                                    color: "#475569"
                                                    font.family: "Segoe UI"
                                                    font.bold: true
                                                    font.pixelSize: 9
                                                }
                                            }

                                            Item { Layout.fillWidth: true }

                                            // Side-by-side touch reorder buttons
                                            Rectangle {
                                                Layout.preferredWidth: 26; Layout.preferredHeight: 26; radius: 5
                                                color: sqCard.index > 0 ? "#F1F5F9" : "#F8FAFC"
                                                border.color: "#CBD5E1"; border.width: 1
                                                opacity: sqCard.index > 0 ? 1.0 : 0.4
                                                Text { anchors.centerIn: parent; renderType: Text.NativeRendering; text: "\u25B2"; color: "#334155"; font.pixelSize: 9 }
                                                MouseArea { anchors.fill: parent; enabled: sqCard.index > 0; onClicked: wizard.moveSeqStep(sqCard.index, -1) }
                                            }
                                            Rectangle {
                                                Layout.preferredWidth: 26; Layout.preferredHeight: 26; radius: 5
                                                color: sqCard.index < wizard.sequence.length - 1 ? "#F1F5F9" : "#F8FAFC"
                                                border.color: "#CBD5E1"; border.width: 1
                                                opacity: sqCard.index < wizard.sequence.length - 1 ? 1.0 : 0.4
                                                Text { anchors.centerIn: parent; renderType: Text.NativeRendering; text: "\u25BC"; color: "#334155"; font.pixelSize: 9 }
                                                MouseArea { anchors.fill: parent; enabled: sqCard.index < wizard.sequence.length - 1; onClicked: wizard.moveSeqStep(sqCard.index, 1) }
                                            }
                                        }

                                        // Row 2: 3 Equal-Width Full-Span Interactive Telemetry Cells (Zero Dead Space!)
                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 5

                                            // Cell 1: Backgauge X (tap for manual keypad)
                                            Rectangle {
                                                Layout.fillWidth: true
                                                Layout.preferredHeight: 30
                                                radius: 5
                                                color: wizard.stepHasManualX(sqCard.index) ? "#FEF3C7" : "#F8FAFC"
                                                border.color: wizard.stepHasManualX(sqCard.index) ? "#F59E0B" : "#CBD5E1"
                                                border.width: 1
                                                RowLayout {
                                                    anchors.centerIn: parent
                                                    spacing: 4
                                                    Text { renderType: Text.NativeRendering; text: "X"; color: "#64748B"; font.family: "Consolas"; font.bold: true; font.pixelSize: 10 }
                                                    Text {
                                                        renderType: Text.NativeRendering
                                                        text: wizard.backgaugeXForStep(sqCard.index).toFixed(2) + "\"" + (wizard.stepHasManualX(sqCard.index) ? "*" : "")
                                                        color: wizard.stepHasManualX(sqCard.index) ? "#92400E" : "#0F172A"
                                                        font.family: "Consolas"
                                                        font.bold: true
                                                        font.pixelSize: 11
                                                    }
                                                }
                                                MouseArea {
                                                    anchors.fill: parent
                                                    onClicked: wizard.openStepKeypad("stepX", sqCard.index)
                                                }
                                            }

                                            // Cell 2: Backgauge R (tap for manual keypad)
                                            Rectangle {
                                                Layout.fillWidth: true
                                                Layout.preferredHeight: 30
                                                radius: 5
                                                color: wizard.stepHasManualR(sqCard.index) ? "#FEF3C7" : "#F8FAFC"
                                                border.color: wizard.stepHasManualR(sqCard.index) ? "#F59E0B" : "#CBD5E1"
                                                border.width: 1
                                                RowLayout {
                                                    anchors.centerIn: parent
                                                    spacing: 4
                                                    Text { renderType: Text.NativeRendering; text: "R"; color: "#64748B"; font.family: "Consolas"; font.bold: true; font.pixelSize: 10 }
                                                    Text {
                                                        renderType: Text.NativeRendering
                                                        text: wizard.backgaugeRForStep(sqCard.index).toFixed(2) + "\"" + (wizard.stepHasManualR(sqCard.index) ? "*" : "")
                                                        color: wizard.stepHasManualR(sqCard.index) ? "#92400E" : "#0F172A"
                                                        font.family: "Consolas"
                                                        font.bold: true
                                                        font.pixelSize: 11
                                                    }
                                                }
                                                MouseArea {
                                                    anchors.fill: parent
                                                    onClicked: wizard.openStepKeypad("stepR", sqCard.index)
                                                }
                                            }

                                            // Cell 3: Punch Orientation / FLIP toggle
                                            Rectangle {
                                                Layout.fillWidth: true
                                                Layout.preferredHeight: 30
                                                radius: 5
                                                color: sqCard.item.flipped ? "#FEF3C7" : "#F1F5F9"
                                                border.color: sqCard.item.flipped ? "#F59E0B" : "#CBD5E1"
                                                border.width: 1
                                                Text {
                                                    anchors.centerIn: parent
                                                    renderType: Text.NativeRendering
                                                    text: sqCard.item.flipped ? "\u21C4 FLIP 180\u00B0" : "\u21C4 FLIP"
                                                    color: sqCard.item.flipped ? "#92400E" : "#334155"
                                                    font.family: "Segoe UI"
                                                    font.bold: true
                                                    font.pixelSize: 10
                                                }
                                                MouseArea { anchors.fill: parent; onClicked: wizard.toggleSeqFlip(sqCard.index) }
                                            }
                                        }

                                        // Row 3: Full-width Unclipped Collision Warning Banner (when active)
                                        Rectangle {
                                            visible: sqCard.col
                                            Layout.fillWidth: true
                                            implicitHeight: warnCardTxt.implicitHeight + 10
                                            radius: 4
                                            color: "#FEE2E2"
                                            border.color: "#FCA5A5"
                                            border.width: 1
                                            Text {
                                                id: warnCardTxt
                                                anchors.left: parent.left
                                                anchors.right: parent.right
                                                anchors.verticalCenter: parent.verticalCenter
                                                anchors.leftMargin: 8
                                                anchors.rightMargin: 8
                                                wrapMode: Text.WordWrap
                                                renderType: Text.NativeRendering
                                                text: "\u26A0 " + wizard.stepCollisionReason(sqCard.index)
                                                color: "#991B1B"
                                                font.family: "Segoe UI"
                                                font.bold: true
                                                font.pixelSize: 10
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // =====================================================================
        // STEP 3: REVIEW & GENERATE CNC PROGRAM TABLE
        // =====================================================================
        Rectangle {
            visible: wizard.currentStep === 3
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.margins: 12
            radius: 8
            color: "#FFFFFF"
            border.color: "#CBD5E1"
            border.width: 1

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 18
                spacing: 12

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12
                    ColumnLayout {
                        spacing: 2
                        Text {
                            renderType: Text.NativeRendering
                            text: qsTr("GENERATED CNC BEND PROGRAM PREVIEW")
                            color: "#0F172A"
                            font.family: "Segoe UI"
                            font.bold: true
                            font.pixelSize: 16
                        }
                        Text {
                            renderType: Text.NativeRendering
                            text: wizard.materials[wizard.materialIndex].name
                                + " (" + wizard.thickness.toFixed(4) + "\")  \u00B7  "
                                + wizard.punches[wizard.punchIndex].name + " / " + wizard.dies[wizard.dieIndex].name
                                + "  \u00B7  IR " + wizard.insideRadius.toFixed(3) + "\" / OR " + wizard.outsideRadius.toFixed(3) + "\""
                            color: "#475569"
                            font.family: "Segoe UI"
                            font.pixelSize: 12
                        }
                    }
                    Item { Layout.fillWidth: true }
                    // Editable Program Name (direct keyboard + touchscreen OnScreenKeyboard)
                    RowLayout {
                        spacing: 6
                        Text {
                            renderType: Text.NativeRendering
                            text: qsTr("PROGRAM NAME")
                            color: "#475569"
                            font.family: "Segoe UI"
                            font.bold: true
                            font.pixelSize: 10
                            font.letterSpacing: 0.5
                        }
                        Rectangle {
                            Layout.preferredWidth: 240
                            Layout.preferredHeight: 34
                            radius: 6
                            color: "#F8FAFC"
                            border.color: partNameInput.activeFocus ? "#2D83B2" : "#CBD5E1"
                            border.width: partNameInput.activeFocus ? 2 : 1
                            TextInput {
                                id: partNameInput
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                verticalAlignment: TextInput.AlignVCenter
                                text: wizard.partName
                                color: "#0F172A"
                                font.family: "Consolas"
                                font.bold: true
                                font.pixelSize: 12
                                clip: true
                                selectByMouse: true
                                maximumLength: 48
                                onTextEdited: {
                                    var trimmed = text.trim()
                                    wizard.partName = trimmed.length > 0 ? text : ""
                                }
                                onEditingFinished: {
                                    var trimmed = text.trim()
                                    if (trimmed.length === 0) {
                                        wizard.partName = "Custom-Profile-12in"
                                        text = wizard.partName
                                    } else {
                                        wizard.partName = trimmed
                                    }
                                }
                            }
                        }
                        Rectangle {
                            Layout.preferredHeight: 34
                            implicitWidth: editNameLbl.implicitWidth + 18
                            radius: 6
                            color: editNameMouse.pressed ? "#BAE6FD" : "#E0F2FE"
                            border.color: "#2D83B2"
                            border.width: 1
                            Text {
                                id: editNameLbl
                                anchors.centerIn: parent
                                renderType: Text.NativeRendering
                                text: qsTr("\u270E EDIT")
                                color: "#0369A1"
                                font.family: "Segoe UI"
                                font.bold: true
                                font.pixelSize: 11
                            }
                            MouseArea {
                                id: editNameMouse
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    var st = wizard.appState
                                    if (st && typeof st.openOnScreenKeyboard === "function") {
                                        partNameInput.text = wizard.partName
                                        st.openOnScreenKeyboard(partNameInput, false, qsTr("PROGRAM NAME"), function(val) {
                                            var cleaned = String(val || "").trim()
                                            if (cleaned.length > 0)
                                                wizard.partName = cleaned
                                        })
                                    } else {
                                        wizard.textKeyboardText = wizard.partName
                                        wizard.textKeyboardShift = false
                                        wizard.textKeyboardOpen = true
                                    }
                                }
                            }
                        }
                    }
                    Rectangle {
                        Layout.preferredHeight: 34
                        implicitWidth: okBadgeTxt.implicitWidth + 20
                        radius: 6
                        color: wizard.anyCollision ? "#FEF2F2" : "#F0FDF4"
                        border.color: wizard.anyCollision ? "#FECACA" : "#BBF7D0"
                        border.width: 1
                        Text {
                            id: okBadgeTxt
                            anchors.centerIn: parent
                            renderType: Text.NativeRendering
                            text: wizard.anyCollision ? qsTr("\u26A0 COLLISION WARNING") : qsTr("\u2713 READY FOR RUN")
                            color: wizard.anyCollision ? "#B91C1C" : "#15803D"
                            font.family: "Segoe UI"
                            font.bold: true
                            font.pixelSize: 11
                        }
                    }
                }

                // Table Header
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 32
                    radius: 5
                    color: "#1E232A"
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        Text { Layout.preferredWidth: 70; renderType: Text.NativeRendering; text: "STEP"; color: "#94A3B8"; font.bold: true; font.pixelSize: 10 }
                        Text { Layout.preferredWidth: 90; renderType: Text.NativeRendering; text: "ANGLE"; color: "#94A3B8"; font.bold: true; font.pixelSize: 10 }
                        Text { Layout.preferredWidth: 130; renderType: Text.NativeRendering; text: "BACKGAUGE X"; color: "#94A3B8"; font.bold: true; font.pixelSize: 10 }
                        Text { Layout.preferredWidth: 110; renderType: Text.NativeRendering; text: "BACKGAUGE R"; color: "#94A3B8"; font.bold: true; font.pixelSize: 10 }
                        Text { Layout.preferredWidth: 110; renderType: Text.NativeRendering; text: "TONNAGE"; color: "#94A3B8"; font.bold: true; font.pixelSize: 10 }
                        Text { Layout.fillWidth: true; renderType: Text.NativeRendering; text: "OPERATOR HANDLING NOTE"; color: "#94A3B8"; font.bold: true; font.pixelSize: 10 }
                    }
                }

                // Table Rows (scrollable for multi-bend parts)
                Flickable {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    contentWidth: width
                    contentHeight: genTableCol.implicitHeight
                    clip: true

                    ColumnLayout {
                        id: genTableCol
                        width: parent.width
                        spacing: 6
                        Repeater {
                            model: wizard.sequence.length
                            delegate: Rectangle {
                                id: genRow
                                required property int index
                                readonly property var st: wizard.sequence[index]
                                Layout.fillWidth: true
                                Layout.preferredHeight: 42
                                radius: 5
                                color: index % 2 === 0 ? "#F8FAFC" : "#FFFFFF"
                                border.color: "#E2E8F0"
                                border.width: 1

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 12
                                    anchors.rightMargin: 12
                                    Text { Layout.preferredWidth: 70; renderType: Text.NativeRendering; text: "B" + (genRow.index + 1); color: "#2D83B2"; font.family: "Consolas"; font.bold: true; font.pixelSize: 13 }
                                    Text { Layout.preferredWidth: 90; renderType: Text.NativeRendering; text: Number(wizard.bends[genRow.st.bendIdx].angle).toFixed(1) + "\u00B0"; color: "#0F172A"; font.family: "Consolas"; font.bold: true; font.pixelSize: 13 }
                                    Text { Layout.preferredWidth: 130; renderType: Text.NativeRendering; text: wizard.backgaugeXForStep(genRow.index).toFixed(4) + " in"; color: "#0F172A"; font.family: "Consolas"; font.bold: true; font.pixelSize: 12 }
                                    Text { Layout.preferredWidth: 110; renderType: Text.NativeRendering; text: wizard.backgaugeRForStep(genRow.index).toFixed(4) + " in"; color: "#475569"; font.family: "Consolas"; font.pixelSize: 12 }
                                    Text { Layout.preferredWidth: 110; renderType: Text.NativeRendering; text: wizard.estTonnage.toFixed(1) + " T"; color: wizard.estTonnage > 12.5 ? "#B91C1C" : "#15803D"; font.family: "Consolas"; font.bold: true; font.pixelSize: 12 }
                                    Text {
                                        Layout.fillWidth: true
                                        renderType: Text.NativeRendering
                                        text: genRow.st.flipped
                                            ? qsTr("Punch rotated 180\u00B0 \u00B7 Main body on operator side (Profile bend #%1)").arg(genRow.st.bendIdx + 1)
                                            : qsTr("Standard punch \u00B7 Main body on operator side (Profile bend #%1)").arg(genRow.st.bendIdx + 1)
                                        color: "#334155"
                                        font.family: "Segoe UI"
                                        font.pixelSize: 12
                                    }
                                }
                            }
                        }
                    }
                }

                // Generated confirmation banner
                Rectangle {
                    visible: wizard.generatedBanner.length > 0
                    Layout.fillWidth: true
                    Layout.preferredHeight: 40
                    radius: 6
                    color: "#ECFDF5"
                    border.color: "#86EFAC"
                    border.width: 1
                    Text {
                        anchors.centerIn: parent
                        renderType: Text.NativeRendering
                        text: "\u2713  " + wizard.generatedBanner
                        color: "#166534"
                        font.family: "Segoe UI"
                        font.bold: true
                        font.pixelSize: 13
                    }
                }

                Item { Layout.fillHeight: true }
            }
        }
    }

    // =========================================================================
    // TOUCH MATERIAL PICKER OVERLAY (Real Selectable Dropdown Modal)
    // =========================================================================
    Rectangle {
        visible: wizard.materialPickerOpen
        anchors.fill: parent
        z: 100
        color: "#990F172A"

        MouseArea {
            anchors.fill: parent
            onClicked: wizard.materialPickerOpen = false
        }

        Rectangle {
            anchors.centerIn: parent
            width: 440
            height: Math.min(480, 120 + wizard.materials.length * 52)
            radius: 10
            color: "#FFFFFF"
            border.color: "#334155"
            border.width: 2

            MouseArea { anchors.fill: parent }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 16
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        Layout.fillWidth: true
                        renderType: Text.NativeRendering
                        text: qsTr("SELECT MATERIAL")
                        color: "#0F172A"
                        font.family: "Segoe UI"
                        font.bold: true
                        font.pixelSize: 14
                    }
                    Text {
                        renderType: Text.NativeRendering
                        text: qsTr("%1 materials").arg(wizard.materials.length)
                        color: "#64748B"
                        font.family: "Consolas"
                        font.pixelSize: 11
                    }
                }

                Flickable {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    contentWidth: width
                    contentHeight: matListCol.implicitHeight
                    clip: true

                    ColumnLayout {
                        id: matListCol
                        width: parent.width
                        spacing: 6

                        Repeater {
                            model: wizard.materials
                            delegate: Rectangle {
                                id: matOpt
                                required property var modelData
                                required property int index
                                readonly property bool sel: wizard.materialIndex === index
                                Layout.fillWidth: true
                                Layout.preferredHeight: 46
                                radius: 6
                                color: sel ? "#F0F9FF" : (matOptMouse.pressed ? "#F1F5F9" : "#F8FAFC")
                                border.color: sel ? "#2D83B2" : "#CBD5E1"
                                border.width: sel ? 2 : 1

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 12
                                    anchors.rightMargin: 12
                                    spacing: 8
                                    Text {
                                        Layout.fillWidth: true
                                        elide: Text.ElideRight
                                        renderType: Text.NativeRendering
                                        text: matOpt.modelData.name
                                        color: "#0F172A"
                                        font.family: "Segoe UI"
                                        font.bold: true
                                        font.pixelSize: 12
                                    }
                                    Text {
                                        renderType: Text.NativeRendering
                                        text: Number(matOpt.modelData.tensile || 60).toFixed(0) + "k PSI \u00B7 K " + Number(matOpt.modelData.kFactor || 0.38).toFixed(2)
                                        color: "#475569"
                                        font.family: "Consolas"
                                        font.bold: true
                                        font.pixelSize: 10
                                    }
                                }

                                MouseArea {
                                    id: matOptMouse
                                    anchors.fill: parent
                                    onClicked: {
                                        wizard.materialIndex = matOpt.index
                                        wizard.materialPickerOpen = false
                                    }
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 42
                    radius: 6
                    color: "#E2E8F0"
                    Text { anchors.centerIn: parent; renderType: Text.NativeRendering; text: "CANCEL"; color: "#1E293B"; font.bold: true; font.pixelSize: 12 }
                    MouseArea { anchors.fill: parent; onClicked: wizard.materialPickerOpen = false }
                }
            }
        }
    }

    // =========================================================================
    // TOUCH NUMERIC KEYPAD OVERLAY (Press Brake Touchscreen Input)
    // =========================================================================
    Rectangle {
        visible: wizard.keypadOpen
        anchors.fill: parent
        z: 100
        color: "#990F172A"

        MouseArea {
            anchors.fill: parent
            onClicked: wizard.keypadOpen = false
        }

        Rectangle {
            anchors.centerIn: parent
            width: 440
            height: 490
            radius: 10
            color: "#FFFFFF"
            border.color: "#334155"
            border.width: 2

            MouseArea { anchors.fill: parent }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 16
                spacing: 10

                // Header
                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        Layout.fillWidth: true
                        renderType: Text.NativeRendering
                        text: wizard.keypadTitle
                        color: "#0F172A"
                        font.family: "Segoe UI"
                        font.bold: true
                        font.pixelSize: 14
                    }
                    Text {
                        renderType: Text.NativeRendering
                        text: wizard.keypadMin + " .. " + wizard.keypadMax + " " + wizard.keypadUnit
                        color: "#64748B"
                        font.family: "Consolas"
                        font.pixelSize: 11
                    }
                }

                // Display Field
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 54
                    radius: 8
                    color: "#0F172A"
                    border.color: "#2D83B2"
                    border.width: 2
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 16
                        anchors.rightMargin: 16
                        Text {
                            Layout.fillWidth: true
                            renderType: Text.NativeRendering
                            text: wizard.keypadText.length > 0 ? wizard.keypadText : "0"
                            color: "#FFFFFF"
                            font.family: "Consolas"
                            font.bold: true
                            font.pixelSize: 26
                            horizontalAlignment: Text.AlignRight
                        }
                        Text {
                            renderType: Text.NativeRendering
                            text: wizard.keypadUnit
                            color: "#38BDF8"
                            font.family: "Consolas"
                            font.bold: true
                            font.pixelSize: 18
                        }
                    }
                }

                // Quick Preset Chips (1-tap press presets)
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 5
                    Repeater {
                        model: wizard.keypadPresets
                        delegate: Rectangle {
                            id: preChip
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.preferredHeight: 34
                            radius: 5
                            color: preMouse.pressed ? "#2D83B2" : "#F1F5F9"
                            border.color: "#CBD5E1"
                            border.width: 1
                            Text {
                                anchors.centerIn: parent
                                renderType: Text.NativeRendering
                                text: preChip.modelData.lbl
                                color: preMouse.pressed ? "#FFFFFF" : "#0F172A"
                                font.family: "Consolas"
                                font.bold: true
                                font.pixelSize: 10
                            }
                            MouseArea {
                                id: preMouse
                                anchors.fill: parent
                                onClicked: wizard.applyKeypadValue(preChip.modelData.val)
                            }
                        }
                    }
                }

                // 3x4 Large Touch Numeric Grid
                GridLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    columns: 3
                    rowSpacing: 8
                    columnSpacing: 8

                    Repeater {
                        model: ["7", "8", "9", "4", "5", "6", "1", "2", "3", ".", "0", "\u232B"]
                        delegate: Rectangle {
                            id: kpBtn
                            required property string modelData
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 8
                            color: kpMouse.pressed ? "#CBD5E1" : (modelData === "\u232B" ? "#FEF2F2" : "#F8FAFC")
                            border.color: modelData === "\u232B" ? "#FECACA" : "#CBD5E1"
                            border.width: 1
                            Text {
                                anchors.centerIn: parent
                                renderType: Text.NativeRendering
                                text: kpBtn.modelData
                                color: kpBtn.modelData === "\u232B" ? "#B91C1C" : "#0F172A"
                                font.family: "Consolas"
                                font.bold: true
                                font.pixelSize: 22
                            }
                            MouseArea {
                                id: kpMouse
                                anchors.fill: parent
                                onClicked: {
                                    if (kpBtn.modelData === "\u232B") {
                                        wizard.keypadText = wizard.keypadText.slice(0, -1)
                                    } else if (kpBtn.modelData === ".") {
                                        if (wizard.keypadText.indexOf(".") < 0)
                                            wizard.keypadText = (wizard.keypadText.length === 0 ? "0." : wizard.keypadText + ".")
                                    } else {
                                        if (wizard.keypadText === "0")
                                            wizard.keypadText = kpBtn.modelData
                                        else if (wizard.keypadText.length < 8)
                                            wizard.keypadText += kpBtn.modelData
                                    }
                                }
                            }
                        }
                    }
                }

                // Footer Actions (+/- · CLEAR · CANCEL · APPLY)
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    Rectangle {
                        visible: wizard.keypadMin < 0
                        Layout.preferredWidth: 52
                        Layout.preferredHeight: 46
                        radius: 6
                        color: "#F1F5F9"
                        border.color: "#CBD5E1"
                        border.width: 1
                        Text { anchors.centerIn: parent; renderType: Text.NativeRendering; text: "\u00B1"; color: "#0F172A"; font.bold: true; font.pixelSize: 18 }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                if (wizard.keypadText.indexOf("-") === 0)
                                    wizard.keypadText = wizard.keypadText.substring(1)
                                else if (wizard.keypadText.length > 0)
                                    wizard.keypadText = "-" + wizard.keypadText
                                else
                                    wizard.keypadText = "-"
                            }
                        }
                    }
                    Rectangle {
                        Layout.preferredWidth: 76
                        Layout.preferredHeight: 46
                        radius: 6
                        color: "#F1F5F9"
                        border.color: "#CBD5E1"
                        border.width: 1
                        Text { anchors.centerIn: parent; renderType: Text.NativeRendering; text: "CLEAR"; color: "#475569"; font.bold: true; font.pixelSize: 12 }
                        MouseArea { anchors.fill: parent; onClicked: wizard.keypadText = "" }
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 46
                        radius: 6
                        color: "#E2E8F0"
                        Text { anchors.centerIn: parent; renderType: Text.NativeRendering; text: "CANCEL"; color: "#1E293B"; font.bold: true; font.pixelSize: 13 }
                        MouseArea { anchors.fill: parent; onClicked: wizard.keypadOpen = false }
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 46
                        radius: 6
                        color: "#2D83B2"
                        Text { anchors.centerIn: parent; renderType: Text.NativeRendering; text: "APPLY"; color: "#FFFFFF"; font.bold: true; font.pixelSize: 13 }
                        MouseArea { anchors.fill: parent; onClicked: wizard.applyKeypadValue(parseFloat(wizard.keypadText)) }
                    }
                }
            }
        }
    }

    // Touch Text Keyboard Overlay (large press-brake QWERTY matching OnScreenKeyboard scale + dynamic auto-fit display)
    Rectangle {
        visible: wizard.textKeyboardOpen
        anchors.fill: parent
        z: 51
        color: "#A60F172A"
        MouseArea {
            anchors.fill: parent
            onClicked: wizard.textKeyboardOpen = false
        }

        Rectangle {
            anchors.centerIn: parent
            width: Math.min(parent.width - 40, 1020)
            height: Math.min(parent.height - 24, 590)
            radius: 10
            color: "#FFFFFF"
            border.color: "#CBD5E1"
            border.width: 1
            MouseArea { anchors.fill: parent }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 16
                spacing: 8

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        renderType: Text.NativeRendering
                        text: qsTr("PROGRAM NAME")
                        color: "#0F172A"
                        font.family: "Segoe UI"
                        font.bold: true
                        font.pixelSize: 15
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        renderType: Text.NativeRendering
                        text: wizard.textKeyboardText.length + " / 48"
                        color: "#64748B"
                        font.family: "Consolas"
                        font.bold: true
                        font.pixelSize: 13
                    }
                }

                // Dynamic Auto-Fit Live Text Display (shrinks font smoothly so full text stays visible without losing context)
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 74
                        radius: 8
                        color: "#0F172A"
                        border.color: "#2D83B2"
                        border.width: 2
                        Text {
                            anchors.fill: parent
                            anchors.leftMargin: 16
                            anchors.rightMargin: 16
                            renderType: Text.NativeRendering
                            text: (wizard.textKeyboardText.length > 0 ? wizard.textKeyboardText : "") + "|"
                            color: "#F8FAFC"
                            font.family: "Consolas"
                            font.bold: true
                            font.pixelSize: 32
                            minimumPixelSize: 15
                            fontSizeMode: Text.Fit
                            wrapMode: Text.WrapAnywhere
                            maximumLineCount: 2
                            verticalAlignment: Text.AlignVCenter
                        }
                    }
                    Rectangle {
                        Layout.preferredWidth: 104
                        Layout.preferredHeight: 74
                        radius: 8
                        color: clrMouse.pressed ? "#CBD5E1" : "#F1F5F9"
                        border.color: "#CBD5E1"
                        border.width: 1
                        Text {
                            anchors.centerIn: parent
                            renderType: Text.NativeRendering
                            text: "CLEAR"
                            color: "#475569"
                            font.family: "Segoe UI"
                            font.bold: true
                            font.pixelSize: 15
                        }
                        MouseArea { id: clrMouse; anchors.fill: parent; onClicked: wizard.textKeyboardText = "" }
                    }
                }

                // Row 1: Numbers + hyphen/underscore
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 7
                    Repeater {
                        model: ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "-", "_"]
                        delegate: Rectangle {
                            id: numKey
                            required property string modelData
                            Layout.fillWidth: true
                            Layout.preferredHeight: 72
                            radius: 7
                            color: nkMouse.pressed ? "#CBD5E1" : "#F1F5F9"
                            border.color: "#CBD5E1"
                            border.width: 1
                            Text {
                                anchors.centerIn: parent
                                renderType: Text.NativeRendering
                                text: numKey.modelData
                                color: "#0F172A"
                                font.family: "Consolas"
                                font.bold: true
                                font.pixelSize: 22
                            }
                            MouseArea {
                                id: nkMouse
                                anchors.fill: parent
                                onClicked: {
                                    if (wizard.textKeyboardText.length < 48)
                                        wizard.textKeyboardText += numKey.modelData
                                }
                            }
                        }
                    }
                }

                // Row 2: QWERTYUIOP
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 7
                    Repeater {
                        model: ["q", "w", "e", "r", "t", "y", "u", "i", "o", "p"]
                        delegate: Rectangle {
                            id: r2Key
                            required property string modelData
                            readonly property string ch: wizard.textKeyboardShift ? modelData.toUpperCase() : modelData
                            Layout.fillWidth: true
                            Layout.preferredHeight: 72
                            radius: 7
                            color: r2Mouse.pressed ? "#CBD5E1" : "#F8FAFC"
                            border.color: "#CBD5E1"
                            border.width: 1
                            Text {
                                anchors.centerIn: parent
                                renderType: Text.NativeRendering
                                text: r2Key.ch
                                color: "#0F172A"
                                font.family: "Consolas"
                                font.bold: true
                                font.pixelSize: 22
                            }
                            MouseArea {
                                id: r2Mouse
                                anchors.fill: parent
                                onClicked: {
                                    if (wizard.textKeyboardText.length < 48)
                                        wizard.textKeyboardText += r2Key.ch
                                }
                            }
                        }
                    }
                }

                // Row 3: ASDFGHJKL + BACKSPACE
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 7
                    Repeater {
                        model: ["a", "s", "d", "f", "g", "h", "j", "k", "l"]
                        delegate: Rectangle {
                            id: r3Key
                            required property string modelData
                            readonly property string ch: wizard.textKeyboardShift ? modelData.toUpperCase() : modelData
                            Layout.fillWidth: true
                            Layout.preferredHeight: 72
                            radius: 7
                            color: r3Mouse.pressed ? "#CBD5E1" : "#F8FAFC"
                            border.color: "#CBD5E1"
                            border.width: 1
                            Text {
                                anchors.centerIn: parent
                                renderType: Text.NativeRendering
                                text: r3Key.ch
                                color: "#0F172A"
                                font.family: "Consolas"
                                font.bold: true
                                font.pixelSize: 22
                            }
                            MouseArea {
                                id: r3Mouse
                                anchors.fill: parent
                                onClicked: {
                                    if (wizard.textKeyboardText.length < 48)
                                        wizard.textKeyboardText += r3Key.ch
                                }
                            }
                        }
                    }
                    Rectangle {
                        Layout.preferredWidth: 112
                        Layout.preferredHeight: 72
                        radius: 7
                        color: bsMouse.pressed ? "#FECACA" : "#FEF2F2"
                        border.color: "#FECACA"
                        border.width: 1
                        Text {
                            anchors.centerIn: parent
                            renderType: Text.NativeRendering
                            text: "\u232B DEL"
                            color: "#B91C1C"
                            font.family: "Segoe UI"
                            font.bold: true
                            font.pixelSize: 16
                        }
                        MouseArea {
                            id: bsMouse
                            anchors.fill: parent
                            onClicked: {
                                if (wizard.textKeyboardText.length > 0)
                                    wizard.textKeyboardText = wizard.textKeyboardText.slice(0, -1)
                            }
                        }
                    }
                }

                // Row 4: SHIFT + ZXCVBNM + . /
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 7
                    Rectangle {
                        Layout.preferredWidth: 112
                        Layout.preferredHeight: 72
                        radius: 7
                        color: wizard.textKeyboardShift ? "#2D83B2" : "#E2E8F0"
                        border.color: wizard.textKeyboardShift ? "#1E6B96" : "#CBD5E1"
                        border.width: 1
                        Text {
                            anchors.centerIn: parent
                            renderType: Text.NativeRendering
                            text: "\u21E7 CAPS"
                            color: wizard.textKeyboardShift ? "#FFFFFF" : "#1E293B"
                            font.family: "Segoe UI"
                            font.bold: true
                            font.pixelSize: 15
                        }
                        MouseArea { anchors.fill: parent; onClicked: wizard.textKeyboardShift = !wizard.textKeyboardShift }
                    }
                    Repeater {
                        model: ["z", "x", "c", "v", "b", "n", "m", ".", "/"]
                        delegate: Rectangle {
                            id: r4Key
                            required property string modelData
                            readonly property string ch: wizard.textKeyboardShift ? modelData.toUpperCase() : modelData
                            Layout.fillWidth: true
                            Layout.preferredHeight: 72
                            radius: 7
                            color: r4Mouse.pressed ? "#CBD5E1" : "#F8FAFC"
                            border.color: "#CBD5E1"
                            border.width: 1
                            Text {
                                anchors.centerIn: parent
                                renderType: Text.NativeRendering
                                text: r4Key.ch
                                color: "#0F172A"
                                font.family: "Consolas"
                                font.bold: true
                                font.pixelSize: 22
                            }
                            MouseArea {
                                id: r4Mouse
                                anchors.fill: parent
                                onClicked: {
                                    if (wizard.textKeyboardText.length < 48)
                                        wizard.textKeyboardText += r4Key.ch
                                }
                            }
                        }
                    }
                }

                // Bottom Action Row: SPACE · CANCEL · APPLY
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 72
                        radius: 7
                        color: spMouse.pressed ? "#CBD5E1" : "#F8FAFC"
                        border.color: "#CBD5E1"
                        border.width: 1
                        Text { anchors.centerIn: parent; renderType: Text.NativeRendering; text: "SPACE"; color: "#475569"; font.bold: true; font.pixelSize: 16 }
                        MouseArea {
                            id: spMouse
                            anchors.fill: parent
                            onClicked: {
                                if (wizard.textKeyboardText.length < 48)
                                    wizard.textKeyboardText += " "
                            }
                        }
                    }
                    Rectangle {
                        Layout.preferredWidth: 180
                        Layout.preferredHeight: 72
                        radius: 7
                        color: "#E2E8F0"
                        Text { anchors.centerIn: parent; renderType: Text.NativeRendering; text: "CANCEL"; color: "#1E293B"; font.bold: true; font.pixelSize: 16 }
                        MouseArea { anchors.fill: parent; onClicked: wizard.textKeyboardOpen = false }
                    }
                    Rectangle {
                        Layout.preferredWidth: 220
                        Layout.preferredHeight: 72
                        radius: 7
                        color: "#2D83B2"
                        Text { anchors.centerIn: parent; renderType: Text.NativeRendering; text: "APPLY"; color: "#FFFFFF"; font.bold: true; font.pixelSize: 18 }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                var cleaned = wizard.textKeyboardText.trim()
                                if (cleaned.length > 0)
                                    wizard.partName = cleaned
                                wizard.textKeyboardOpen = false
                            }
                        }
                    }
                }
            }
        }
    }

    component SmallStepBtn: Rectangle {
        id: sb
        property string label: ""
        signal clicked()
        Layout.preferredWidth: 44
        Layout.preferredHeight: 42
        radius: 6
        color: sbMouse.pressed ? "#CBD5E1" : "#F1F5F9"
        border.color: "#CBD5E1"
        border.width: 1
        Text {
            anchors.centerIn: parent
            renderType: Text.NativeRendering
            text: sb.label
            color: "#1E293B"
            font.family: "Consolas"
            font.bold: true
            font.pixelSize: 11
        }
        MouseArea { id: sbMouse; anchors.fill: parent; onClicked: sb.clicked() }
    }
}

