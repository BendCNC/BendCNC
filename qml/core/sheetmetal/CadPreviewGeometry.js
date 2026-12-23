.pragma library

// Display geometry for the CAD import screens: flat pattern, folded part and
// installed tool segments. Inches in, inches out; no drawing and no state.

function pointsOf(loop) {
    var raw = Array.isArray(loop) ? loop : (loop && (loop.points || loop.loop)) || []
    var out = []
    for (var i = 0; i < raw.length; ++i) {
        var x = Number(raw[i].x_in), y = Number(raw[i].y_in)
        if (isFinite(x) && isFinite(y))
            out.push({ x: x, y: y })
    }
    return out
}

function pointOf(p) {
    return { x: Number(p && p.x_in) || 0, y: Number(p && p.y_in) || 0 }
}

function bareId(id) {
    return String(id === undefined || id === null ? "" : id).replace(/^B/i, "")
}

// CAD row a stroke belongs to: pre-bend strokes reference their parent bend.
function rowBendId(row) {
    if (!row)
        return ""
    return String(row.partialOf || row.id)
}

function edgeMatches(edge, id) {
    var wanted = bareId(id)
    if (wanted.length === 0)
        return false
    return bareId(edge.sourceBendId) === wanted || bareId(edge.bendId) === wanted
}

function edgeSegments(edge) {
    var segments = edge.hingeSegments && edge.hingeSegments.length
        ? edge.hingeSegments : [[edge.hingeStart, edge.hingeEnd]]
    var out = []
    for (var i = 0; i < segments.length; ++i) {
        var a = segments[i][0], b = segments[i][segments[i].length - 1]
        if (a && b)
            out.push([pointOf(a), pointOf(b)])
    }
    return out
}

function edgeIsDown(edge) {
    return String(edge.direction || edge.flatPatternDirection || "UP").toUpperCase() === "DOWN"
}

function flatPattern(json) {
    var preview = json && json.flatPattern && json.flatPattern.preview2d
    if (!preview || !preview.loops)
        return null
    var loops = [], outer = 0, bestArea = -1
    var minX = Infinity, maxX = -Infinity, minY = Infinity, maxY = -Infinity
    for (var i = 0; i < preview.loops.length; ++i) {
        var pts = pointsOf(preview.loops[i])
        if (pts.length < 3)
            continue
        var area = 0
        for (var j = 0; j < pts.length; ++j) {
            var p = pts[j], n = pts[(j + 1) % pts.length]
            area += p.x * n.y - n.x * p.y
            minX = Math.min(minX, p.x); maxX = Math.max(maxX, p.x)
            minY = Math.min(minY, p.y); maxY = Math.max(maxY, p.y)
        }
        if (Math.abs(area) > bestArea) {
            bestArea = Math.abs(area)
            outer = loops.length
        }
        loops.push(pts)
    }
    if (loops.length === 0)
        return null
    var edges = json.sheetMetalGraph && json.sheetMetalGraph.bendEdges || []
    var lines = []
    for (var e = 0; e < edges.length; ++e)
        lines.push({
            edge: edges[e],
            id: String(edges[e].sourceBendId || edges[e].bendId || e + 1),
            down: edgeIsDown(edges[e]),
            segments: edgeSegments(edges[e])
        })
    return { loops: loops, outer: outer, cutouts: loops.length - 1, bendLines: lines,
             minX: minX, maxX: maxX, minY: minY, maxY: maxY,
             width: maxX - minX, length: maxY - minY }
}

function multiply(a, b) {
    var out = []
    for (var i = 0; i < 3; ++i) {
        out.push([])
        for (var j = 0; j < 4; ++j) {
            var v = j === 3 ? a[i][3] : 0
            for (var k = 0; k < 3; ++k)
                v += a[i][k] * b[k][j]
            out[i].push(v)
        }
    }
    return out
}

function transform(m, p) {
    return [m[0][0] * p.x + m[0][1] * p.y + m[0][3],
            m[1][0] * p.x + m[1][1] * p.y + m[1][3],
            m[2][0] * p.x + m[2][1] * p.y + m[2][3]]
}

function hingeRotation(p0, tx, ty, angle) {
    var c = Math.cos(angle), s = Math.sin(angle), k = 1 - c
    var r = [[c + tx * tx * k, tx * ty * k, ty * s],
             [tx * ty * k, c + ty * ty * k, -tx * s],
             [-ty * s, tx * s, c]]
    var origin = [p0.x, p0.y, 0]
    for (var i = 0; i < 3; ++i)
        r[i].push(origin[i] - r[i][0] * p0.x - r[i][1] * p0.y)
    return r
}

function centroid(pts) {
    var x = 0, y = 0
    for (var i = 0; i < pts.length; ++i) {
        x += pts[i].x
        y += pts[i].y
    }
    return { x: x / pts.length, y: y / pts.length }
}

// Fold angle of an edge after strokes 0..step. A pre-bend stroke leaves the
// edge at its partial angle until the finishing stroke runs.
function edgeFoldAfter(edge, fullDeg, rows, step) {
    var fold = 0
    for (var i = 0; i <= step && i < rows.length; ++i) {
        if (!edgeMatches(edge, rowBendId(rows[i])))
            continue
        fold = rows[i].partialOf !== undefined && isFinite(Number(rows[i].partialFoldDeg))
            ? Number(rows[i].partialFoldDeg) : fullDeg
    }
    return fold
}

// step < 0 folds the finished part.
function foldedModel(json, rows, step, activeId) {
    var graph = json && json.sheetMetalGraph
    if (!graph || !graph.panels || graph.panels.length === 0)
        return null
    var panels = ({}), order = []
    for (var i = 0; i < graph.panels.length; ++i) {
        var source = graph.panels[i]
        var outer = pointsOf(source.outerLoop)
        if (outer.length < 3)
            continue
        var rings = [outer]
        var holes = source.holeLoops || []
        for (var h = 0; h < holes.length; ++h) {
            var hole = pointsOf(holes[h])
            if (hole.length >= 3)
                rings.push(hole)
        }
        panels[source.panelId] = rings
        order.push(source.panelId)
    }
    if (order.length === 0)
        return null
    var children = ({}), edges = graph.bendEdges || []
    for (var e = 0; e < edges.length; ++e) {
        var parent = edges[e].parentPanelId
        if (!children[parent])
            children[parent] = []
        children[parent].push(edges[e])
    }
    var rootId = panels[graph.rootPanelId] ? graph.rootPanelId : order[0]
    var poses = ({}), queue = [rootId], hinges = [], activePanels = ({})
    poses[rootId] = [[1, 0, 0, 0], [0, 1, 0, 0], [0, 0, 1, 0]]
    while (queue.length) {
        var parentId = queue.shift()
        var list = children[parentId] || []
        for (var c = 0; c < list.length; ++c) {
            var edge = list[c], childId = edge.childPanelId
            if (!panels[childId] || poses[childId])
                continue
            var a = pointOf(edge.hingeStart), b = pointOf(edge.hingeEnd)
            var len = Math.hypot(b.x - a.x, b.y - a.y) || 1
            var tx = (b.x - a.x) / len, ty = (b.y - a.y) / len
            var mid = centroid(panels[childId][0])
            var side = tx * (mid.y - a.y) - ty * (mid.x - a.x) >= 0 ? 1 : -1
            var full = Number(edge.foldAngleDegrees) > 0
                ? Number(edge.foldAngleDegrees)
                : Math.max(0, 180 - Number(edge.bendAngleDegrees || 90))
            var deg = step < 0 ? full : edgeFoldAfter(edge, full, rows, step)
            poses[childId] = multiply(poses[parentId],
                hingeRotation(a, tx, ty, (edgeIsDown(edge) ? -1 : 1) * side * deg * Math.PI / 180))
            queue.push(childId)
            if (edgeMatches(edge, activeId)) {
                activePanels[childId] = true
                var segments = edgeSegments(edge)
                for (var s = 0; s < segments.length; ++s)
                    hinges.push([transform(poses[parentId], segments[s][0]),
                                 transform(poses[parentId], segments[s][1])])
            }
        }
    }
    var lo = [Infinity, Infinity, Infinity], hi = [-Infinity, -Infinity, -Infinity], faces = []
    for (var o = 0; o < order.length; ++o) {
        var pose = poses[order[o]]
        if (!pose)
            continue
        var world = panels[order[o]].map(function(ring) {
            return ring.map(function(p) {
                var v = transform(pose, p)
                for (var d = 0; d < 3; ++d) {
                    lo[d] = Math.min(lo[d], v[d])
                    hi[d] = Math.max(hi[d], v[d])
                }
                return v
            })
        })
        faces.push({ rings: world, root: order[o] === rootId, active: activePanels[order[o]] === true })
    }
    return { faces: faces, hinges: hinges, bendCount: edges.length,
             center: [(lo[0] + hi[0]) / 2, (lo[1] + hi[1]) / 2, (lo[2] + hi[2]) / 2],
             size: [hi[0] - lo[0], hi[1] - lo[1], hi[2] - lo[2]] }
}

// Every installed segment (active stack + side-by-side stations), table
// absolute and mirrored to the operator view like the RUN stack strip.
function toolStack(bend, kind) {
    var die = kind === "die"
    var result = { pieces: [], gaps: [], total: 0, required: 0, center: 0, lo: 0, hi: 0 }
    if (!bend)
        return result
    var widths = (die ? bend.dieSegmentWidths : bend.punchSegmentWidths) || []
    var offset = Number(bend.toolingStationOffsetIn) || 0
    var planned = bend.toolingBendCenterIn
    result.required = Number(bend.widthValue !== undefined ? bend.widthValue : bend.width) || 0
    result.center = planned !== null && planned !== undefined && isFinite(Number(planned))
        ? Number(planned) : -offset
    for (var i = 0; i < widths.length; ++i)
        result.total += Number(widths[i]) || 0
    function add(list, start, active) {
        var x = start + offset
        for (var k = 0; isFinite(x) && k < list.length; ++k) {
            var w = Number(list[k]) || 0
            result.pieces.push({ x: -(x + w), w: w, active: active })
            x += w
        }
    }
    var start = Number(die ? bend.dieSegmentStartIn : bend.punchSegmentStartIn)
    add(widths, isFinite(start) ? start : -result.total / 2, true)
    var stations = bend.toolingCoStations || []
    for (var c = 0; c < stations.length; ++c)
        add((die ? stations[c].dieWidths : stations[c].punchWidths) || [],
            Number(die ? stations[c].dieStartIn : stations[c].punchStartIn), false)
    result.pieces.sort(function(a, b) { return a.x - b.x })
    result.lo = result.center - result.required / 2
    result.hi = result.center + result.required / 2
    for (var p = 0; p < result.pieces.length; ++p) {
        var piece = result.pieces[p]
        result.lo = Math.min(result.lo, piece.x)
        result.hi = Math.max(result.hi, piece.x + piece.w)
        if (p > 0) {
            var end = result.pieces[p - 1].x + result.pieces[p - 1].w
            if (piece.x - end > 0.01)
                result.gaps.push({ x: end, w: piece.x - end })
        }
    }
    return result
}

function keepItems(widths) {
    return widths.map(function(w) { return { w: w, op: "keep" } })
}

// Pieces of `from` that have no equal piece in `to`; the order is ignored.
function missingPieces(from, to) {
    var left = to.slice()
    return from.filter(function(w) {
        for (var i = 0; i < left.length; ++i) {
            if (Math.abs(left[i] - w) < 0.001) {
                left.splice(i, 1)
                return false
            }
        }
        return true
    })
}

// Kept, removed and added pieces in table order (longest common subsequence).
// Empty when no piece stays in place.
function segmentDiff(from, to) {
    var best = []
    function same(i, j) { return Math.abs(from[i] - to[j]) < 0.001 }
    for (var r = 0; r <= from.length; ++r)
        best.push(to.map(function() { return 0 }).concat([0]))
    for (var a = from.length - 1; a >= 0; --a)
        for (var b = to.length - 1; b >= 0; --b)
            best[a][b] = same(a, b) ? best[a + 1][b + 1] + 1 : Math.max(best[a + 1][b], best[a][b + 1])
    if (best[0][0] === 0)
        return []
    var items = [], i = 0, j = 0
    while (i < from.length || j < to.length) {
        if (i < from.length && j < to.length && same(i, j)) {
            items.push({ w: from[i], op: "keep" })
            ++i
            ++j
        } else if (i < from.length && (j === to.length || best[i + 1][j] >= best[i][j + 1])) {
            items.push({ w: from[i++], op: "rem" })
        } else {
            items.push({ w: to[j++], op: "add" })
        }
    }
    return items
}

// Tooling row of the bend sequence. change = null: initial setup of `next`.
// Otherwise the result of AppState.toolChangeBeforeBend(), which decides if
// there is a change; the pieces are all those installed, stations included.
function toolingRow(prev, next, change) {
    if (!next)
        return null
    function station(row) { return Math.max(0, Math.round(Number(row.toolingPhaseIndex) || 0)) + 1 }
    function tool(kind) {
        var die = kind === "die"
        function widths(row) { return toolStack(row, kind).pieces.map(function(piece) { return piece.w }) }
        function label(row) { return String((die ? row.vdie : row.punch) || "-") }
        function fullName(row) { return String((die ? row.dieName : row.punchName) || label(row)) }
        var to = widths(next)
        var result = { kind: "none", mode: change ? "unchanged" : "initial", from: "", to: label(next),
                       items: keepItems(to), oldItems: [], newItems: [], removed: [], added: [],
                       total: to.reduce(function(sum, w) { return sum + w }, 0), count: to.length }
        if (!change)
            return result
        var from = widths(prev)
        result.from = label(prev)
        result.removed = missingPieces(from, to)
        result.added = missingPieces(to, from)
        result.kind = die ? change.dieKind : change.punchKind
        if (result.kind === "none" && result.removed.length + result.added.length > 0)
            result.kind = "segments"
        if (result.kind === "none")
            return result
        // Two tools can share the short label (same V opening).
        if (result.kind === "profile" && result.from === result.to) {
            result.from = fullName(prev)
            result.to = fullName(next)
        }
        var items = result.kind === "profile" ? [] : segmentDiff(from, to)
        result.mode = items.length > 0 ? "inline" : "replace"
        result.items = items
        if (items.length === 0) {
            result.oldItems = from.map(function(w) { return { w: w, op: "rem" } })
            result.newItems = to.map(function(w) { return { w: w, op: "add" } })
        }
        return result
    }
    var punch = tool("punch"), dieTool = tool("die")
    return { initial: !change, title: change ? change.title : "", station: station(next),
             fromStation: change ? station(prev) : 0, punch: punch, die: dieTool,
             profileChange: punch.kind === "profile" || dieTool.kind === "profile" }
}
