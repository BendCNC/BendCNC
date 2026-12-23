.pragma library

// Selective import of a Java BendControl backup (B<yyMMddHHmm><name>.zip).
// Pure logic: parse the JSON files, classify every record against the current
// BendCNC library and build the merged collections. No IO here.

var TOOL_KINDS = ["punches", "dies", "materials"];
var REF_KEYS = { punches: "punchId", dies: "dieId", materials: "materialId" };
var KINDS = ["programs", "punches", "dies", "materials", "bends"];

function _text(v) { return v === undefined || v === null ? "" : String(v); }
function _nameKey(v) { return _text(v).trim().toLowerCase(); }

function _index(list, keyOf) {
    var map = Object.create(null);
    for (var i = 0; i < list.length; i++) {
        var key = keyOf(list[i]);
        if (key.length > 0 && map[key] === undefined)
            map[key] = list[i];
    }
    return map;
}
function _byId(list) { return _index(list, function (x) { return _text(x.id); }); }
function _byName(list) { return _index(list, function (x) { return _nameKey(x.name); }); }

// Java's Gson writes NaN/Infinity literally; strict JSON rejects them.
function _parseList(text) {
    var clean = String(text).replace(/^\uFEFF/, "").replace(/:\s*-?(NaN|Infinity)/g, ": null");
    var list = JSON.parse(clean);
    if (!Array.isArray(list))
        throw new Error("not a list");
    return list.filter(function (x) { return x !== null && typeof x === "object"; });
}

// files: { "programs.json": text, ... } -> { ok, error, programs, bends, punches, dies, materials }
function parse(files) {
    var data = { ok: true, error: "" };
    var found = 0;
    for (var i = 0; i < KINDS.length; i++) {
        var fileName = KINDS[i] + ".json";
        data[KINDS[i]] = [];
        if (!files || _text(files[fileName]).length === 0)
            continue;
        try {
            data[KINDS[i]] = _parseList(files[fileName]);
            found++;
        } catch (e) {
            return { ok: false, error: fileName + " is damaged and cannot be read." };
        }
    }
    if (found === 0)
        return { ok: false, error: "This file is not a Java BendControl backup." };
    return data;
}

// Java keeps bends in bends.json and only their ids in the program.
function programBends(program, bendById) {
    if (program.bends && program.bends.length)
        return { bends: program.bends, missing: 0 };
    var out = [], missing = 0, ids = program.bendIds || [];
    for (var i = 0; i < ids.length; i++) {
        var bend = bendById[_text(ids[i])];
        if (bend) out.push(bend); else missing++;
    }
    return { bends: out, missing: missing };
}

// Fields where the backup holds a real value that differs. Names are ignored
// (BendCNC renamed the stock tools) and so are empty Java fields.
function toolDifferences(javaTool, currentTool) {
    var out = [];
    for (var key in javaTool) {
        if (key === "id" || key === "name" || key === "stock")
            continue;
        var a = javaTool[key], b = currentTool[key];
        if (a === null || a === undefined || a === "")
            continue;
        if (typeof a === "number" && typeof b === "number" ? Math.abs(a - b) > 1e-9
                                                            : JSON.stringify(a) !== JSON.stringify(b))
            out.push({ key: key, from: b, to: a });
    }
    return out;
}

function _unresolvedTools(bends, data, current) {
    var missing = [];
    for (var k = 0; k < TOOL_KINDS.length; k++) {
        var kind = TOOL_KINDS[k], have = _byId(current[kind]), incoming = _byId(data[kind]);
        for (var i = 0; i < bends.length; i++) {
            var id = _text(bends[i][REF_KEYS[kind]]);
            var label = kind === "punches" ? "punch" : kind === "dies" ? "die" : "material";
            if (!have[id] && !incoming[id] && missing.indexOf(label) < 0)
                missing.push(label);
        }
    }
    return missing;
}

function _manualFinals(bends) {
    return bends.filter(function (b) { return b.overrideFinalBendPositionEnabled === true; }).length;
}

function looseBends(data) {
    var used = Object.create(null);
    data.programs.forEach(function (p) {
        (p.bendIds || []).forEach(function (id) { used[_text(id)] = true; });
    });
    return data.bends.filter(function (b) { return !used[_text(b.id)]; });
}

// -> [{ key, kind, name, status, selectable, selected, bendCount, missingTools, manualFinals, differences }]
// status: new | name-exists | imported | incomplete | same | different
function analyze(data, current) {
    var rows = [];
    var bendById = _byId(data.bends);
    var ids = _byId(current.programs), names = _byName(current.programs);
    data.programs.forEach(function (p, i) {
        var resolved = programBends(p, bendById);
        // Without its tools a bend would get a fallback depth, so it is refused.
        var missingTools = _unresolvedTools(resolved.bends, data, current);
        var status = resolved.missing > 0 || resolved.bends.length === 0 || missingTools.length > 0 ? "incomplete"
            : ids[_text(p.id)] ? "imported" : names[_nameKey(p.name)] ? "name-exists" : "new";
        rows.push({ key: "programs:" + i, kind: "programs", name: _text(p.name) || "Untitled Program",
            status: status, selectable: status !== "incomplete",
            selected: status === "new" || status === "name-exists",
            bendCount: resolved.bends.length, missingTools: missingTools,
            manualFinals: _manualFinals(resolved.bends), differences: [] });
    });
    TOOL_KINDS.forEach(function (kind) {
        var have = _byId(current[kind]);
        data[kind].forEach(function (tool, i) {
            var existing = have[_text(tool.id)];
            var diff = existing ? toolDifferences(tool, existing) : [];
            var status = !existing ? "new" : diff.length > 0 ? "different" : "same";
            rows.push({ key: kind + ":" + i, kind: kind,
                name: _text(existing ? existing.name : tool.name) || "Unnamed",
                status: status, selectable: status !== "same", selected: status === "new",
                bendCount: 0, missingTools: [], manualFinals: 0, differences: diff });
        });
    });
    var bendIds = _byId(current.bends), bendNames = _byName(current.bends);
    looseBends(data).forEach(function (b, i) {
        var missingTools = _unresolvedTools([b], data, current);
        var status = missingTools.length > 0 ? "incomplete" : bendIds[_text(b.id)] ? "imported" : bendNames[_nameKey(b.name)] ? "name-exists" : "new";
        rows.push({ key: "bends:" + i, kind: "bends", name: _text(b.name) || "Unnamed bend",
            status: status, selectable: status !== "imported" && status !== "incomplete", selected: status === "new",
            bendCount: 0, missingTools: missingTools,
            manualFinals: _manualFinals([b]), differences: [] });
    });
    return rows;
}

// checked: { rowKey: true }. Returns what to add/update; tools needed by the
// chosen programs or bends are included even when they were not ticked.
function plan(data, checked, current) {
    var result = { programs: [], bends: [], punches: { add: [], update: [] }, dies: { add: [], update: [] },
        materials: { add: [], update: [] }, autoTools: [], manualFinals: 0, total: 0 };
    var bendById = _byId(data.bends);
    var needed = [];
    data.programs.forEach(function (p, i) {
        if (!checked["programs:" + i])
            return;
        var resolved = programBends(p, bendById);
        if (resolved.missing > 0 || resolved.bends.length === 0
                || _unresolvedTools(resolved.bends, data, current).length > 0)
            return;
        result.programs.push({ program: p, bends: resolved.bends });
        needed = needed.concat(resolved.bends);
    });
    looseBends(data).forEach(function (b, i) {
        if (checked["bends:" + i] && _unresolvedTools([b], data, current).length === 0) {
            result.bends.push(b);
            needed.push(b);
        }
    });
    TOOL_KINDS.forEach(function (kind) {
        var have = _byId(current[kind]);
        data[kind].forEach(function (tool, i) {
            var id = _text(tool.id), existing = have[id];
            var ticked = checked[kind + ":" + i] === true;
            if (existing) {
                if (ticked && toolDifferences(tool, existing).length > 0)
                    result[kind].update.push(tool);
                return;
            }
            var required = id.length > 0
                && needed.some(function (b) { return _text(b[REF_KEYS[kind]]) === id; });
            if (!ticked && !required)
                return;
            result[kind].add.push(tool);
            if (!ticked)
                result.autoTools.push(_text(tool.name));
        });
        result.total += result[kind].add.length + result[kind].update.length;
    });
    result.manualFinals = _manualFinals(needed);
    result.total += result.programs.length + result.bends.length;
    return result;
}

// Current tools with the planned updates and additions applied. An update keeps
// the BendCNC name and BendCNC-only fields. uniqueName(name, list) -> string.
function mergeTools(currentList, change, uniqueName) {
    var updates = _byId(change.update);
    var next = currentList.map(function (tool) {
        var incoming = updates[_text(tool.id)];
        if (!incoming)
            return tool;
        var merged = Object.assign({}, tool);
        toolDifferences(incoming, tool).forEach(function (d) { merged[d.key] = d.to; });
        return merged;
    });
    change.add.forEach(function (tool) {
        next.push(Object.assign({}, tool, { name: uniqueName(tool.name, next) }));
    });
    return next;
}
