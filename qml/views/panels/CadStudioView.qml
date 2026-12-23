import QtQuick
import QtQuick.Layouts
import "../.." as Production
import "../../core/Units.js" as Units
import "../../core/sheetmetal/CadPreviewGeometry.js" as Geometry

// CAD import screen from the modal designer (V11 CAD Import Studio), on the real
// CAD rows. expanded=false is the compact page beside the RUN controls and
// expanded=true the full studio. It only plays simulations: nothing here sends
// a command to the press.
Rectangle {
    id: studio
    objectName: "cad-studio"

    property var appState: null
    property bool expanded: true
    property int viewMode: 0          // 0 simulation, 1 flat pattern, 2 folded part
    property bool playing: false
    property bool atDepth: false
    property bool stackOpen: false
    property int dragFrom: -1
    property int dragTo: -1

    signal closeRequested()
    signal expandRequested()
    signal importRequested()
    signal toolingDetailsRequested()
    signal geometryRequested()

    readonly property bool metric: appState ? appState.metricUnits === true : false
    readonly property var rows: appState && appState.cadBends ? appState.cadBends : []
    readonly property bool hasFile: !!appState && appState.cadImported === true
    readonly property bool hasBends: hasFile && rows.length > 0
    readonly property int step: appState ? Math.min(appState.cadSelectedBendIndex, rows.length - 1) : -1
    readonly property int selectedStepIndex: Math.max(0, step)
    readonly property var bend: step >= 0 ? rows[step] : null
    readonly property bool planning: !!appState && appState.cadUnfoldState === "planning"
    readonly property bool canGenerate: hasBends && !appState.cadHasErrors && !planning
    readonly property bool canRerun: !!appState && appState.cadUnfoldPlannerAvailable
                                     && appState.cadUnfoldFileUrl.length > 0 && !planning
    readonly property bool canRestore: !!appState && appState.cadManualSequenceOverride === true

    // Part data
    readonly property string fileName: appState ? String(appState.cadFileName || "") : ""
    readonly property string partName: appState ? String(appState.cadProgramName || "") : ""
    readonly property string materialName: appState ? String(appState.cadMaterial || "") : ""
    readonly property real materialTensileKsi: appState ? Number(appState.cadTensileStrength) / 1000 || 0 : 0
    readonly property real kFactor: appState ? Number(appState.cadKFactor) || 0 : 0
    readonly property real thickness: appState ? Number(appState.cadThicknessValue) || 0 : 0
    readonly property real partWidth: appState ? Number(appState.cadFlatWidth) || 0 : 0
    readonly property real flatBlankLength: appState ? Number(appState.cadFlatLength) || 0 : 0
    readonly property int cutoutCount: realFlatData ? realFlatData.holes : 0
    readonly property real estTonnage: rows.reduce(function(top, row) {
        return Math.max(top, Number(row.tonnageValue !== undefined ? row.tonnageValue : row.tonnage) || 0)
    }, 0)

    // Tooling of the plan and of the selected step
    readonly property var toolingOptions: appState && appState.cadToolingOptions ? appState.cadToolingOptions : []
    readonly property real insideRadius: {
        for (var i = 0; i < toolingOptions.length; ++i) {
            var mm = Number(toolingOptions[i].meta && toolingOptions[i].meta.predictedInsideRadiusMm)
            if (toolingOptions[i].active && mm > 0)
                return mm / 25.4
        }
        return bend && Number(bend.radius) > 0 ? Number(bend.radius) : NaN
    }
    readonly property real outsideRadius: insideRadius + thickness
    readonly property string punchName: bend ? String(bend.punchName || bend.punch || "-") : "-"
    readonly property string dieName: bend ? String(bend.dieName || bend.vdie || "-") : "-"
    readonly property int station: bend ? Math.max(0, Math.round(Number(bend.toolingPhaseIndex) || 0)) + 1 : 1
    readonly property var punchStack: Geometry.toolStack(bend, "punch")
    readonly property var dieStack: Geometry.toolStack(bend, "die")
    readonly property var currentPunchStack: activeWidths(punchStack)
    readonly property var currentDieStack: activeWidths(dieStack)
    readonly property real punchStackTotalIn: punchStack.total
    readonly property real dieStackTotalIn: dieStack.total
    readonly property bool punchShort: !!bend && bend.punchInventoryShortage === true
    readonly property bool dieShort: !!bend && bend.dieInventoryShortage === true
    readonly property bool punchStackCoversSelected: !punchShort && punchStackTotalIn + 0.01 >= punchStack.required
    readonly property string stackVerdict: currentPunchStack.length === 0 ? qsTr("NO STACK ASSIGNED")
        : (punchShort ? "\u26A0 " + qsTr("INVENTORY SHORT") : punchStackCoversSelected ? "\u2713 " + qsTr("COVERED") : "\u26A0 " + qsTr("NOT COVERED"))
          + " \u00B7 " + len(punchStackTotalIn, 1) + " vs " + len(punchStack.required, 2) + " " + qsTr("bend")
    readonly property int sharedBends: {
        var key = stackKey(bend)
        return rows.filter(function(row) { return stackKey(row) === key }).length
    }

    // Plan status
    readonly property int alertCount: rows.filter(function(row) { return row.status !== undefined && row.status !== "OK" }).length
    readonly property bool hasErrors: !!appState && appState.cadHasErrors === true
                                      || rows.some(function(row) { return row.status === "ERROR" })
    readonly property bool planApplied: !!appState && appState.cadUnfoldState === "applied"
    readonly property bool planOk: hasBends && planApplied && alertCount === 0 && !hasErrors
    readonly property int swaps: {
        var total = 0
        for (var i = 1; i < rows.length; ++i)
            total += changeBefore(i) ? 1 : 0
        return total
    }
    readonly property string statusMessage: appState ? String(appState.cadStatusMessage || "") : ""
    readonly property string planText: planning ? (statusMessage || qsTr("PLANNING..."))
        : hasErrors && alertCount === 0 ? (statusMessage || qsTr("ERROR"))
        : alertCount > 0 ? qsTr("%1 BEND(S) NEED REVIEW").arg(alertCount)
        : !planApplied ? (statusMessage || qsTr("NOT CHECKED BY THE 3D PLANNER"))
        : swaps > 0 ? qsTr("CLEAR \u00B7 %1 TOOL SWAP(S)").arg(swaps) : qsTr("PLANNER CLEAR \u00B7 0 SWAPS")
    readonly property string planDetail: {
        var own = messages(bend)
        if (own.length > 0)
            return own.join(" \u00B7 ")
        for (var i = 0; i < rows.length; ++i)
            if (messages(rows[i]).length > 0)
                return qsTr("Step %1: ").arg(i + 1) + messages(rows[i]).join(" \u00B7 ")
        return statusMessage
    }
    readonly property color planColor: planOk ? "#15803D" : hasErrors ? "#B91C1C" : "#B45309"

    // Same records as GENERATE; only the simulation needs them.
    readonly property var records: expanded && appState && rows.length > 0
        ? appState.cadProgramBendRecords([]) : ({ bends: [], failedBend: 0 })
    readonly property var record: step >= 0 && step < records.bends.length ? records.bends[step] : ({})
    readonly property string previewJson: expanded && appState && appState.cadLoadedJson
        ? JSON.stringify(appState.cadLoadedJson) : ""

    readonly property var emptyBend: ({ id: "-", angle: 0, dir: "up", mode: "AIR", ref: "EDGE", setup: "STD",
                                        station: 1, locked: false, swap: false, warn: "" })
    readonly property var bends: rows.map(function(row, i) {
        return {
            id: String(row.id),
            angle: Number(row.angleValue !== undefined ? row.angleValue : row.angle) || 0,
            dir: String(row.dir || "UP").toLowerCase(),
            mode: row.partialOf ? "PRE" : "AIR",
            ref: row.ref || "EDGE",
            setup: row.setupLabel || "STD",
            station: Math.max(0, Math.round(Number(row.toolingPhaseIndex) || 0)) + 1,
            locked: row.locked === true,
            swap: studio.changeBefore(i) !== null,
            warn: studio.messages(row).join(" \u00B7 ")
        }
    })

    // Flat pattern in screen direction (CAD Y points up, screen Y down).
    readonly property var realFlatData: {
        var flat = Geometry.flatPattern(appState ? appState.cadLoadedJson : null)
        if (!flat)
            return null
        function flip(p) { return { x: p.x, y: -p.y } }
        return {
            loops: flat.loops.map(function(loop) { return loop.map(flip) }),
            outer: flat.outer, holes: flat.cutouts,
            minX: flat.minX, minY: -flat.maxY, width: flat.width, length: flat.length,
            bendLines: flat.bendLines.map(function(line) {
                var row = null
                for (var i = 0; i < studio.rows.length && !row; ++i)
                    if (!studio.rows[i].partialOf && Geometry.edgeMatches(line.edge, studio.rows[i].id))
                        row = studio.rows[i]
                return {
                    edge: line.edge,
                    id: row ? String(row.id) : line.id,
                    angle: Number(row ? (row.angleValue !== undefined ? row.angleValue : row.angle) : line.edge.bendAngleDegrees),
                    dir: line.down ? "down" : "up",
                    lines: line.segments.map(function(segment) { return segment.map(flip) })
                }
            })
        }
    }

    color: "#E5E7EB"

    onViewModeChanged: if (viewMode !== 0) playing = false
    onPlanningChanged: if (planning) playing = false

    // Inches as 0.000" or millimetres/centimetres. unit=false drops only the inch mark.
    function len(value, decimals, unit) {
        var v = Number(value)
        if (value === undefined || value === null || value === "" || !isFinite(v))
            return "-"
        return metric ? Units.len(v, true) : v.toFixed(decimals) + (unit === false ? "" : "\"")
    }

    function pieceLen(value) {
        return metric ? Units.len(Number(value), true) : String(Math.round(Number(value) * 1000) / 1000) + "\""
    }

    function messages(row) {
        return row ? (row.errors || []).concat(row.warnings || []) : []
    }

    function activeWidths(stack) {
        return stack.pieces.filter(function(piece) { return piece.active }).map(function(piece) { return piece.w })
    }

    function stackKey(row) {
        return row ? [row.punchId || row.punch, row.toolingPhaseIndex || 0, (row.punchSegmentWidths || []).join("-")].join("|") : ""
    }

    function stackSummaryBom(widths) {
        var order = [], total = ({})
        for (var i = 0; i < widths.length; ++i) {
            var key = pieceLen(widths[i])
            if (!total[key])
                order.push(key)
            total[key] = (total[key] || 0) + 1
        }
        return order.length === 0 ? "-" : order.map(function(key) { return total[key] + "\u00D7" + key }).join(" + ")
    }

    function rowPunch(row) { return row ? String(row.punch || "-") : "-" }
    function rowDie(row) { return row ? String(row.vdie || "-") : "-" }
    function rowNumber(index, value, text) {
        var row = rows[index]
        return row ? Number(row[value] !== undefined ? row[value] : row[text]) || 0 : 0
    }
    function stepWidth(index) { return rowNumber(index, "widthValue", "width") }
    function stepTonnage(index) { return rowNumber(index, "tonnageValue", "tonnage") }
    function stepBackgaugeX(index) { return rowNumber(index, "processBgPosition", "bg") }
    function stepBackgaugeR(index) { return rowNumber(index, "bgrValue", "bgr") }
    function stepChangeLabel(index) { return rows[index] ? String(rows[index].chg || "-") : "-" }
    function stepStatus(index) {
        var status = rows[index] ? rows[index].status : "OK"
        return { kind: status === "ERROR" ? "error" : status === undefined || status === "OK" ? "ok" : "warn" }
    }
    function changeBefore(index) {
        return appState ? appState.toolChangeBeforeBend(rows, index) : null
    }
    // Initial tooling for index 0, otherwise what changes before that bend.
    function toolingBefore(index) {
        return Geometry.toolingRow(rows[index - 1], rows[index], changeBefore(index))
    }
    function openStack(index) {
        selectStep(index)
        stackOpen = true
    }

    // Matched by id, never by position: the sequence can be reordered.
    function isActiveLine(line) { return Geometry.edgeMatches(line.edge, Geometry.rowBendId(bend)) }

    function buildFoldedModel(upToStep, index) {
        var model = Geometry.foldedModel(appState ? appState.cadLoadedJson : null, rows,
                                         upToStep ? index : -1, Geometry.rowBendId(bend))
        if (!model)
            return null
        model.activeHinges = model.hinges
        model.panelCount = model.faces.length
        model.activeBendId = bend ? String(bend.id) : ""
        return model
    }

    function selectStep(index) {
        if (appState && index >= 0 && index < rows.length)
            appState.cadSelectedBendIndex = index
    }

    function moveRow(from, to) {
        if (!appState || from < 0 || to < 0 || to >= rows.length || from === to)
            return
        if (appState.moveCadBend(from, to))
            appState.cadSelectedBendIndex = to
    }

    function moveStep(offset) { moveRow(step, step + offset) }

    function finishDrag() {
        var from = dragFrom, to = dragTo
        dragFrom = -1
        dragTo = -1
        moveRow(from, to)
    }

    // Card under y; tooling rows between the cards are not drop targets.
    function slotAt(column, y) {
        var slot = 0
        for (var i = 0; i < column.children.length; ++i) {
            var card = column.children[i]
            if (card.isDropTarget !== undefined && y >= card.y)
                slot = Math.max(slot, card.index)
        }
        return Math.min(slot, rows.length - 1)
    }

    function toggleLockSelected() { if (bend) appState.toggleCadBendLock(step) }
    function restoreSuggested() { if (appState.restoreCadSuggestedOrder()) selectStep(0) }
    function generate() {
        playing = false
        appState.cadAction("generate")
    }

    component LabelLayer: Item {
        id: layer
        property var labels: []
        anchors.fill: parent
        Repeater {
            model: layer.labels
            Text {
                required property var modelData
                x: Math.round(modelData.x - width / 2)
                y: Math.round(modelData.y - height / 2)
                renderType: Text.NativeRendering
                text: modelData.text
                color: modelData.color
                font.family: "Consolas"
                font.bold: true
                font.pixelSize: modelData.size
            }
        }
    }

    component BgrInput: TextInput {
        id: bgr
        property int rowIndex: -1
        readonly property string shown: studio.rows[rowIndex]
            ? Units.editLen(studio.rowNumber(rowIndex, "bgrValue", "bgr"), studio.metric, 4) : ""
        horizontalAlignment: TextInput.AlignHCenter
        verticalAlignment: TextInput.AlignVCenter
        renderType: TextInput.NativeRendering
        selectByMouse: true
        text: shown
        color: "#0369A1"
        font.family: "Consolas"
        font.bold: true
        font.pixelSize: 12
        validator: DoubleValidator { notation: DoubleValidator.StandardNotation }
        function commit(value) {
            var typed = String(value).trim()
            text = Qt.binding(function() { return bgr.shown })
            if (typed.length > 0 && isFinite(Number(typed)))
                studio.appState.updateCadBendR(rowIndex, Units.inchesFromInput(typed, studio.metric))
        }
        onEditingFinished: if (text !== shown) commit(text)
        TapHandler {
            onTapped: {
                studio.selectStep(bgr.rowIndex)
                studio.appState.openOnScreenKeyboard(bgr, true, qsTr("BACK GAUGE R") + (studio.metric ? " (mm)" : " (in)"), bgr.commit)
            }
        }
    }

    // =========================================================================
    // MAIN LAYOUT: Adapts seamlessly between Compact (864px) & Studio (1326px)
    // =========================================================================
    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        // ---------------------------------------------------------------------
        // TOP DARK PRECISION HEADER (52px)
        // ---------------------------------------------------------------------
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 52
            color: "#1E232A"

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                spacing: 8

                // Compact mode: IMPORT CAD | Expanded mode: <- COMPACT
                Rectangle {
                    objectName: studio.expanded ? "cad-studio-compact" : "cad-import-button"
                    Layout.preferredHeight: 34
                    implicitWidth: topLeftLbl.implicitWidth + 22
                    radius: 6
                    color: studio.expanded ? "#2A313C" : "#1B7A5A"
                    border.color: studio.expanded ? "#475569" : "#229770"
                    border.width: 1
                    Text {
                        id: topLeftLbl
                        anchors.centerIn: parent
                        renderType: Text.NativeRendering
                        text: studio.expanded ? qsTr("\u2190  COMPACT") : qsTr("\u2B07  IMPORT CAD")
                        color: "#FFFFFF"
                        font.family: "Segoe UI"
                        font.bold: true
                        font.pixelSize: 11
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (studio.expanded) studio.closeRequested()
                            else studio.importRequested()
                        }
                    }
                }

                // In expanded mode, keep quick IMPORT icon pill right next to COMPACT
                Rectangle {
                    visible: studio.expanded
                    Layout.preferredHeight: 34
                    implicitWidth: impSmLbl.implicitWidth + 18
                    radius: 6
                    color: "#1B7A5A"
                    Text {
                        id: impSmLbl
                        anchors.centerIn: parent
                        renderType: Text.NativeRendering
                        text: qsTr("\u2B07 IMPORT")
                        color: "#FFFFFF"
                        font.family: "Segoe UI"
                        font.bold: true
                        font.pixelSize: 11
                    }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: studio.importRequested() }
                }

                // Program Name Editable Chip
                Rectangle {
                    Layout.preferredHeight: 34
                    Layout.preferredWidth: studio.expanded ? 220 : 250
                    radius: 6
                    color: "#14181F"
                    border.color: "#334155"
                    border.width: 1
                    TextInput {
                        id: nameInput
                        objectName: studio.expanded ? "cad-studio-name-input" : "cad-program-name-input"
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 28
                        verticalAlignment: TextInput.AlignVCenter
                        renderType: TextInput.NativeRendering
                        clip: true
                        selectByMouse: true
                        visible: studio.hasFile
                        text: studio.partName
                        color: "#F8FAFC"
                        font.family: "Consolas"
                        font.bold: true
                        font.pixelSize: 12
                        function commit(value) {
                            studio.appState.cadProgramName = value
                            text = Qt.binding(function() { return studio.partName })
                        }
                        onEditingFinished: if (text !== studio.partName) commit(text)
                        TapHandler {
                            onTapped: studio.appState.openOnScreenKeyboard(nameInput, false, qsTr("PROGRAM NAME"), nameInput.commit)
                        }
                    }
                    Text {
                        visible: !studio.hasFile
                        anchors.left: parent.left
                        anchors.leftMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        renderType: Text.NativeRendering
                        text: qsTr("No CAD file loaded")
                        color: "#64748B"
                        font.family: "Consolas"
                        font.bold: true
                        font.pixelSize: 12
                    }
                    Text {
                        visible: studio.hasFile
                        anchors.right: parent.right
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        renderType: Text.NativeRendering
                        text: "\u270E"
                        color: "#38BDF8"
                        font.pixelSize: 13
                    }
                }

                // Studio Mode Switcher Pills (visible when EXPANDED 1326px)
                RowLayout {
                    visible: studio.expanded && studio.hasFile
                    spacing: 4
                    Repeater {
                        model: [
                            { idx: 0, lbl: qsTr("1. BEND SIM (2D/3D)") },
                            { idx: 1, lbl: qsTr("2. FLAT PATTERN") },
                            { idx: 2, lbl: qsTr("3. 3D FOLDED") }
                        ]
                        delegate: Rectangle {
                            id: mTab
                            required property var modelData
                            readonly property bool active: studio.viewMode === modelData.idx
                            Layout.preferredHeight: 32
                            implicitWidth: mTabLbl.implicitWidth + 20
                            radius: 6
                            color: active ? "#2D83B2" : "#2A313C"
                            border.color: active ? "#60A5FA" : "#3E4756"
                            border.width: 1
                            Text {
                                id: mTabLbl
                                anchors.centerIn: parent
                                renderType: Text.NativeRendering
                                text: mTab.modelData.lbl
                                color: mTab.active ? "#FFFFFF" : "#CBD5E1"
                                font.family: "Segoe UI"
                                font.bold: true
                                font.pixelSize: 11
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: studio.viewMode = mTab.modelData.idx
                            }
                        }
                    }
                }

                Item { Layout.fillWidth: true }

                // Flat Blank Pill (expanded)
                Rectangle {
                    visible: studio.expanded && studio.hasFile
                    Layout.preferredHeight: 30
                    implicitWidth: fbRow.implicitWidth + 16
                    radius: 5
                    color: "#14181F"
                    border.color: "#334155"
                    border.width: 1
                    RowLayout {
                        id: fbRow
                        anchors.centerIn: parent
                        spacing: 6
                        Text { renderType: Text.NativeRendering; text: "BLANK"; color: "#94A3B8"; font.bold: true; font.pixelSize: 9 }
                        Text { renderType: Text.NativeRendering; text: studio.len(studio.flatBlankLength, 2) + " \u00D7 " + studio.len(studio.partWidth, 1); color: "#38BDF8"; font.family: "Consolas"; font.bold: true; font.pixelSize: 11 }
                    }
                }

                // EXPAND STUDIO button (in Compact 864px) OR GENERATE PROGRAM (in Expanded 1326px)
                Rectangle {
                    objectName: "cad-expand-studio"
                    readonly property bool disabled: !studio.hasBends
                    visible: !studio.expanded
                    Layout.preferredHeight: 34
                    implicitWidth: expBtnLbl.implicitWidth + 24
                    radius: 6
                    color: studio.hasBends ? "#2D83B2" : "#334155"
                    border.color: studio.hasBends ? "#60A5FA" : "#475569"
                    border.width: 1
                    opacity: studio.hasBends ? 1.0 : 0.55
                    Text {
                        id: expBtnLbl
                        anchors.centerIn: parent
                        renderType: Text.NativeRendering
                        text: qsTr("\u25F0  EXPAND STUDIO (3D / SIM)")
                        color: "#FFFFFF"
                        font.family: "Segoe UI"
                        font.bold: true
                        font.pixelSize: 11
                    }
                    MouseArea {
                        anchors.fill: parent
                        enabled: studio.hasBends
                        cursorShape: Qt.PointingHandCursor
                        onClicked: studio.expandRequested()
                    }
                }

                Rectangle {
                    objectName: "cad-studio-generate"
                    readonly property bool active: studio.canGenerate
                    visible: studio.expanded
                    Layout.preferredHeight: 34
                    implicitWidth: genTopLbl.implicitWidth + 24
                    radius: 6
                    color: active ? "#15803D" : "#334155"
                    opacity: active ? 1.0 : 0.55
                    Text {
                        id: genTopLbl
                        anchors.centerIn: parent
                        renderType: Text.NativeRendering
                        text: studio.planning ? qsTr("PLANNING...") : qsTr("\u2713  GENERATE PROGRAM")
                        color: "#FFFFFF"
                        font.family: "Segoe UI"
                        font.bold: true
                        font.pixelSize: 11
                    }
                    MouseArea {
                        anchors.fill: parent
                        enabled: parent.active
                        cursorShape: Qt.PointingHandCursor
                        onClicked: studio.generate()
                    }
                }
            }
        }

        // Compact: summary, sequence and stack beside the RUN controls.
        Loader {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.margins: 10
            active: !studio.expanded
            visible: active
            sourceComponent: ColumnLayout {
                spacing: 8

                // Empty State (when no CAD file imported)
                Rectangle {
                    visible: !studio.hasFile
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: 8
                    color: "#FFFFFF"
                    border.color: "#CBD5E1"
                    border.width: 1

                    ColumnLayout {
                        anchors.centerIn: parent
                        spacing: 12
                        Rectangle {
                            Layout.alignment: Qt.AlignHCenter
                            width: 68; height: 68; radius: 34
                            color: "#F0F9FF"
                            border.color: "#BAE6FD"
                            border.width: 2
                            Text { anchors.centerIn: parent; renderType: Text.NativeRendering; text: "\u25F0"; color: "#2D83B2"; font.pixelSize: 28; font.bold: true }
                        }
                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            renderType: Text.NativeRendering
                            text: qsTr("IMPORT FUSION 360 / SHEET METAL CAD")
                            color: "#0F172A"
                            font.family: "Segoe UI"
                            font.bold: true
                            font.pixelSize: 16
                        }
                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            renderType: Text.NativeRendering
                            text: studio.hasErrors ? studio.statusMessage
                                : qsTr("Load a .bend or .bcbend file to auto-plan bend sequence, tooling, punch stack & 3D simulation.")
                            color: studio.hasErrors ? "#B91C1C" : "#64748B"
                            font.family: "Segoe UI"
                            font.pixelSize: 12
                        }
                        Rectangle {
                            objectName: "cad-import-browse"
                            Layout.alignment: Qt.AlignHCenter
                            Layout.topMargin: 6
                            width: 240; height: 44; radius: 7
                            color: "#1B7A5A"
                            Text { anchors.centerIn: parent; renderType: Text.NativeRendering; text: qsTr("\u2B07  BROWSE CAD FILES"); color: "#FFFFFF"; font.bold: true; font.pixelSize: 13 }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: studio.importRequested() }
                        }
                    }
                }

                // Loaded State: Top Summary + Live Mini Preview Strip
                RowLayout {
                    visible: studio.hasFile
                    Layout.fillWidth: true
                    Layout.preferredHeight: 126
                    Layout.minimumHeight: 126
                    Layout.maximumHeight: 126
                    spacing: 8

                    // Left: Clean Precision CNC Part Specification Card (Hairline 3-Column Spec Sheet — Zero Nested Clutter)
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: 8
                        color: "#FFFFFF"
                        border.color: "#CBD5E1"
                        border.width: 1
                        clip: true

                        ColumnLayout {
                            anchors.fill: parent
                            spacing: 0

                            // Minimalist Clean Header Row (File Name + Calm Status Indicator)
                            Item {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 36

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 14
                                    anchors.rightMargin: 14
                                    spacing: 8

                                    Text {
                                        Layout.fillWidth: true
                                        renderType: Text.NativeRendering
                                        text: studio.fileName
                                        color: "#0F172A"
                                        font.family: "Segoe UI"
                                        font.bold: true
                                        font.pixelSize: 13
                                        elide: Text.ElideMiddle
                                    }

                                    RowLayout {
                                        spacing: 6
                                        Rectangle {
                                            Layout.preferredWidth: 8; Layout.preferredHeight: 8; radius: 4
                                            color: studio.planColor
                                        }
                                        Text {
                                            renderType: Text.NativeRendering
                                            objectName: "cad-plan-status"
                                            Layout.maximumWidth: 330
                                            elide: Text.ElideRight
                                            text: studio.planText
                                            color: studio.planColor
                                            font.family: "Segoe UI"
                                            font.bold: true
                                            font.pixelSize: 11
                                        }
                                    }
                                }

                                Rectangle {
                                    anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                                    anchors.leftMargin: 14; anchors.rightMargin: 14
                                    height: 1; color: "#E2E8F0"
                                }
                            }

                            // 3-Column Precision Spec Strip (Exact Shared Horizontal Baselines + Hairline Dividers)
                            RowLayout {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                spacing: 0

                                // Column 1: Material & Gauge
                                Item {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    Layout.preferredWidth: 205

                                    ColumnLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 14; anchors.rightMargin: 10
                                        anchors.topMargin: 11; anchors.bottomMargin: 11
                                        spacing: 4

                                        Text {
                                            Layout.fillWidth: true; Layout.preferredHeight: 14
                                            verticalAlignment: Text.AlignVCenter
                                            renderType: Text.NativeRendering
                                            text: qsTr("MATERIAL")
                                            color: "#64748B"
                                            font.family: "Segoe UI"; font.bold: true; font.pixelSize: 10; font.letterSpacing: 0.5
                                        }
                                        Text {
                                            Layout.fillWidth: true; Layout.preferredHeight: 22
                                            verticalAlignment: Text.AlignVCenter
                                            renderType: Text.NativeRendering
                                            text: studio.materialName.replace(" (e.g. ", " (")
                                            color: "#0F172A"
                                            font.family: "Segoe UI"; font.bold: true; font.pixelSize: 13
                                            elide: Text.ElideRight
                                        }
                                        Text {
                                            Layout.fillWidth: true; Layout.preferredHeight: 18
                                            verticalAlignment: Text.AlignVCenter
                                            renderType: Text.NativeRendering
                                            text: studio.len(studio.thickness, 4) + " \u00B7 " + studio.materialTensileKsi.toFixed(0) + "k \u00B7 K" + studio.kFactor.toFixed(2)
                                            color: "#475569"
                                            font.family: "Consolas"; font.bold: true; font.pixelSize: 11
                                        }
                                    }
                                }

                                // Hairline Divider 1
                                Rectangle {
                                    Layout.preferredWidth: 1
                                    Layout.fillHeight: true
                                    Layout.topMargin: 14; Layout.bottomMargin: 14
                                    color: "#E2E8F0"
                                }

                                // Column 2: Flat Blank & Load
                                Item {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    Layout.preferredWidth: 186
                                    MouseArea {
                                        objectName: "cad-geometry-view-button"
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: studio.geometryRequested()
                                    }

                                    ColumnLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 14; anchors.rightMargin: 10
                                        anchors.topMargin: 11; anchors.bottomMargin: 11
                                        spacing: 4

                                        Text {
                                            Layout.fillWidth: true; Layout.preferredHeight: 14
                                            verticalAlignment: Text.AlignVCenter
                                            renderType: Text.NativeRendering
                                            text: qsTr("FLAT BLANK \u25B8")
                                            color: "#64748B"
                                            font.family: "Segoe UI"; font.bold: true; font.pixelSize: 10; font.letterSpacing: 0.5
                                        }
                                        Text {
                                            Layout.fillWidth: true; Layout.preferredHeight: 22
                                            verticalAlignment: Text.AlignVCenter
                                            renderType: Text.NativeRendering
                                            text: studio.len(studio.flatBlankLength, 3) + " \u00D7 " + studio.len(studio.partWidth, 2)
                                            color: "#0369A1"
                                            font.family: "Consolas"; font.bold: true; font.pixelSize: 13
                                        }
                                        Text {
                                            Layout.fillWidth: true; Layout.preferredHeight: 18
                                            verticalAlignment: Text.AlignVCenter
                                            renderType: Text.NativeRendering
                                            text: studio.bends.length + " bends \u00B7 " + studio.cutoutCount + " cuts \u00B7 " + studio.estTonnage.toFixed(1) + " T"
                                            color: "#475569"
                                            font.family: "Consolas"; font.bold: true; font.pixelSize: 11
                                        }
                                    }
                                }

                                // Hairline Divider 2
                                Rectangle {
                                    Layout.preferredWidth: 1
                                    Layout.fillHeight: true
                                    Layout.topMargin: 14; Layout.bottomMargin: 14
                                    color: "#E2E8F0"
                                }

                                // Column 3: Active Tooling & Bend Radius (interactive)
                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    Layout.preferredWidth: 194
                                    color: toolTileMa.containsMouse ? "#F8FAFC" : "transparent"

                                    ColumnLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 14; anchors.rightMargin: 12
                                        anchors.topMargin: 11; anchors.bottomMargin: 11
                                        spacing: 4

                                        Text {
                                            Layout.fillWidth: true; Layout.preferredHeight: 14
                                            verticalAlignment: Text.AlignVCenter
                                            renderType: Text.NativeRendering
                                            text: qsTr("TOOLING (%1 OPT \u25B8)").arg(studio.toolingOptions.length)
                                            color: "#0369A1"
                                            font.family: "Segoe UI"; font.bold: true; font.pixelSize: 10; font.letterSpacing: 0.5
                                        }
                                        Text {
                                            Layout.fillWidth: true; Layout.preferredHeight: 22
                                            verticalAlignment: Text.AlignVCenter
                                            renderType: Text.NativeRendering
                                            text: studio.rowPunch(studio.bend) + " / " + studio.rowDie(studio.bend) + " Die"
                                            color: "#0F172A"
                                            font.family: "Segoe UI"; font.bold: true; font.pixelSize: 13
                                            elide: Text.ElideRight
                                        }
                                        Text {
                                            Layout.fillWidth: true; Layout.preferredHeight: 18
                                            verticalAlignment: Text.AlignVCenter
                                            renderType: Text.NativeRendering
                                            text: "IR " + studio.len(studio.insideRadius, 3) + " \u00B7 OR " + studio.len(studio.outsideRadius, 3)
                                            color: "#475569"
                                            font.family: "Consolas"; font.bold: true; font.pixelSize: 11
                                        }
                                    }

                                    MouseArea {
                                        id: toolTileMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: { studio.viewMode = 0; studio.expandRequested() }
                                    }
                                }
                            }
                        }
                    }

                    // Right: Live Interactive Mini Blueprint Preview (click to EXPAND into full 1326px CAD Studio!)
                    Rectangle {
                        Layout.preferredWidth: 248
                        Layout.fillHeight: true
                        radius: 8
                        color: "#14181F"
                        border.color: miniPreviewMouse.containsMouse ? "#38BDF8" : "#334155"
                        border.width: 1
                        clip: true

                        Canvas {
                            id: miniFlatCanvas
                            anchors.fill: parent
                            property int selIdx: studio.selectedStepIndex
                            property var flatRef: studio.realFlatData
                            onSelIdxChanged: requestPaint()
                            onFlatRefChanged: requestPaint()
                            onWidthChanged: requestPaint()
                            onHeightChanged: requestPaint()
                            onPaint: {
                                var ctx = getContext("2d")
                                ctx.reset()
                                if (!studio.hasFile) return
                                // Subtle dark blueprint grid
                                ctx.strokeStyle = "rgba(148, 163, 184, 0.08)"
                                ctx.lineWidth = 1
                                for (var gx = 0; gx < width; gx += 18) { ctx.beginPath(); ctx.moveTo(gx, 0); ctx.lineTo(gx, height); ctx.stroke() }
                                for (var gy = 0; gy < height; gy += 18) { ctx.beginPath(); ctx.moveTo(0, gy); ctx.lineTo(width, gy); ctx.stroke() }
                                var padL = 22, padR = 22, padT = 26, padB = 26
                                var rw = width - padL - padR
                                var rh = height - padT - padB

                                if (studio.realFlatData && studio.realFlatData.loops && studio.realFlatData.loops.length > 0) {
                                    var rf = studio.realFlatData
                                    var sc = Math.min(rw / Math.max(0.5, rf.width), rh / Math.max(0.5, rf.length))
                                    var ox = (width - rf.width * sc) / 2 - rf.minX * sc
                                    var oy = (height - rf.length * sc) / 2 - rf.minY * sc
                                    for (var li = 0; li < rf.loops.length; ++li) {
                                        var lp = rf.loops[li]
                                        ctx.beginPath()
                                        for (var pi = 0; pi < lp.length; ++pi) {
                                            var sx = ox + lp[pi].x * sc, sy = oy + lp[pi].y * sc
                                            if (pi === 0) ctx.moveTo(sx, sy); else ctx.lineTo(sx, sy)
                                        }
                                        ctx.closePath()
                                        ctx.fillStyle = (li === rf.outer) ? "rgba(148, 163, 184, 0.24)" : "#14181F"
                                        ctx.strokeStyle = (li === rf.outer) ? "#94A3B8" : "#64748B"
                                        ctx.lineWidth = (li === rf.outer) ? 1.5 : 1.0
                                        ctx.fill(); ctx.stroke()
                                    }
                                    for (var bi = 0; bi < rf.bendLines.length; ++bi) {
                                        var bl = rf.bendLines[bi]
                                        var isSelR = studio.isActiveLine(bl)
                                        ctx.save()
                                        ctx.setLineDash(isSelR ? [] : [4, 3])
                                        ctx.strokeStyle = isSelR ? "#38BDF8" : (bl.dir === "down" ? "#F59E0B" : "#22D3EE")
                                        ctx.lineWidth = isSelR ? 2.4 : 1.2
                                        for (var si = 0; si < bl.lines.length; ++si) {
                                            var pA = bl.lines[si][0], pB = bl.lines[si][1]
                                            ctx.beginPath()
                                            ctx.moveTo(ox + pA.x * sc, oy + pA.y * sc)
                                            ctx.lineTo(ox + pB.x * sc, oy + pB.y * sc)
                                            ctx.stroke()
                                        }
                                        ctx.restore()
                                    }
                                }
                            }
                        }

                        // Top-left label
                        Rectangle {
                            anchors.left: parent.left; anchors.top: parent.top; anchors.margins: 6
                            height: 18; width: mLbl.implicitWidth + 10; radius: 4; color: "#CC0F172A"
                            Text { id: mLbl; anchors.centerIn: parent; renderType: Text.NativeRendering; text: qsTr("FLAT PATTERN PREVIEW"); color: "#94A3B8"; font.bold: true; font.pixelSize: 8 }
                        }

                        // Bottom-right expand prompt
                        Rectangle {
                            anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 6
                            height: 20; width: exMiniLbl.implicitWidth + 12; radius: 4
                            color: "#2D83B2"
                            Text { id: exMiniLbl; anchors.centerIn: parent; renderType: Text.NativeRendering; text: qsTr("\u25F0 OPEN 3D / SIM"); color: "#FFFFFF"; font.bold: true; font.pixelSize: 9 }
                        }

                        MouseArea {
                            id: miniPreviewMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: studio.expandRequested()
                        }
                    }
                }

                // Loaded State: Bend Sequence Card Container (replaces cramped 14-column table!)
                Rectangle {
                    visible: studio.hasFile
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumHeight: 240
                    radius: 8
                    color: "#FFFFFF"
                    border.color: "#CBD5E1"
                    border.width: 1

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 8

                        // Sequence Toolbar
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            Text {
                                renderType: Text.NativeRendering
                                text: qsTr("BEND SEQUENCE (%1)").arg(studio.rows.length)
                                color: "#0F172A"
                                font.family: "Segoe UI"
                                font.bold: true
                                font.pixelSize: 12
                                font.letterSpacing: 0.4
                            }
                            Item { Layout.fillWidth: true }

                            SmallToolbarBtn { label: "\u25B2 UP"; active: studio.step > 0; onClicked: studio.moveStep(-1) }
                            SmallToolbarBtn { label: "\u25BC DOWN"; active: studio.step + 1 < studio.rows.length; onClicked: studio.moveStep(1) }
                            SmallToolbarBtn {
                                label: studio.bend && studio.bend.locked ? "\uD83D\uDD13 UNLOCK" : "\uD83D\uDD12 LOCK"
                                active: studio.bend !== null
                                onClicked: studio.toggleLockSelected()
                            }
                            SmallToolbarBtn { label: "\u21BA RESTORE"; active: studio.canRestore; onClicked: studio.restoreSuggested() }
                            SmallToolbarBtn {
                                label: qsTr("\u2699 TOOLING (%1)").arg(studio.toolingOptions.length)
                                accent: true
                                active: studio.hasBends
                                onClicked: { studio.viewMode = 0; studio.expandRequested() }
                            }
                            SmallToolbarBtn {
                                objectName: "cad-rerun-planner-button"
                                label: studio.planning ? qsTr("PLANNING...") : qsTr("\u26A1 RE-RUN")
                                active: studio.canRerun
                                onClicked: studio.appState.rerunCadUnfoldPlan()
                            }
                        }

                        // Precision Labeled Column Header Strip (100% locked min=pref=max widths matching every row cell!)
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 24
                            radius: 5
                            color: "#F1F5F9"
                            border.color: "#CBD5E1"
                            border.width: 1

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 8
                                anchors.rightMargin: 8
                                spacing: 4

                                Text { Layout.minimumWidth: 82; Layout.preferredWidth: 82; Layout.maximumWidth: 82; horizontalAlignment: Text.AlignHCenter; renderType: Text.NativeRendering; text: "BEND"; color: "#334155"; font.bold: true; font.pixelSize: 10 }
                                Text { Layout.minimumWidth: 44; Layout.preferredWidth: 44; Layout.maximumWidth: 44; horizontalAlignment: Text.AlignHCenter; renderType: Text.NativeRendering; text: "MODE"; color: "#334155"; font.bold: true; font.pixelSize: 10 }
                                Text { Layout.minimumWidth: 72; Layout.preferredWidth: 72; Layout.maximumWidth: 72; horizontalAlignment: Text.AlignHCenter; renderType: Text.NativeRendering; text: "ANGLE"; color: "#334155"; font.bold: true; font.pixelSize: 10 }
                                Text { Layout.minimumWidth: 56; Layout.preferredWidth: 56; Layout.maximumWidth: 56; horizontalAlignment: Text.AlignHCenter; renderType: Text.NativeRendering; text: "WIDTH"; color: "#334155"; font.bold: true; font.pixelSize: 10 }
                                Text { Layout.minimumWidth: 48; Layout.preferredWidth: 48; Layout.maximumWidth: 48; horizontalAlignment: Text.AlignHCenter; renderType: Text.NativeRendering; text: "TON"; color: "#334155"; font.bold: true; font.pixelSize: 10 }
                                Text { Layout.minimumWidth: 54; Layout.preferredWidth: 54; Layout.maximumWidth: 54; horizontalAlignment: Text.AlignHCenter; renderType: Text.NativeRendering; text: "V-DIE"; color: "#0369A1"; font.bold: true; font.pixelSize: 10 }
                                Text { Layout.minimumWidth: 48; Layout.preferredWidth: 48; Layout.maximumWidth: 48; horizontalAlignment: Text.AlignHCenter; renderType: Text.NativeRendering; text: "PUNCH"; color: "#334155"; font.bold: true; font.pixelSize: 10 }
                                Text { Layout.fillWidth: true; Layout.minimumWidth: 80; horizontalAlignment: Text.AlignHCenter; renderType: Text.NativeRendering; text: "REF / SETUP"; color: "#334155"; font.bold: true; font.pixelSize: 10 }
                                Text { Layout.minimumWidth: 68; Layout.preferredWidth: 68; Layout.maximumWidth: 68; horizontalAlignment: Text.AlignHCenter; renderType: Text.NativeRendering; text: "BG POS"; color: "#334155"; font.bold: true; font.pixelSize: 10 }
                                Text { Layout.minimumWidth: 70; Layout.preferredWidth: 70; Layout.maximumWidth: 70; horizontalAlignment: Text.AlignHCenter; renderType: Text.NativeRendering; text: "BG R"; color: "#0369A1"; font.bold: true; font.pixelSize: 10 }
                                Text { Layout.minimumWidth: 58; Layout.preferredWidth: 58; Layout.maximumWidth: 58; horizontalAlignment: Text.AlignHCenter; renderType: Text.NativeRendering; text: "STATUS"; color: "#334155"; font.bold: true; font.pixelSize: 10 }
                                Text { Layout.minimumWidth: 50; Layout.preferredWidth: 50; Layout.maximumWidth: 50; horizontalAlignment: Text.AlignHCenter; renderType: Text.NativeRendering; text: "SIM"; color: "#334155"; font.bold: true; font.pixelSize: 10 }
                            }
                        }

                        // Clean Scrollable Bend Cards (aligned to column headers + smooth drag-to-reorder)
                        Flickable {
                            id: compactSeqFlick
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            contentWidth: width
                            contentHeight: compactSeqCol.implicitHeight
                            interactive: studio.dragFrom < 0 && contentHeight > height
                            clip: true

                            Rectangle {
                                parent: compactSeqFlick
                                visible: compactSeqFlick.contentHeight > compactSeqFlick.height + 2
                                x: compactSeqFlick.width - 3
                                y: compactSeqFlick.visibleArea.yPosition * compactSeqFlick.height
                                width: 3
                                height: Math.max(24, compactSeqFlick.visibleArea.heightRatio * compactSeqFlick.height)
                                radius: 1.5
                                color: "#94A3B8"
                            }

                            ColumnLayout {
                                id: compactSeqCol
                                width: parent.width
                                spacing: 5

                                CadToolingRow {
                                    objectName: "cad-tooling-initial"
                                    Layout.fillWidth: true
                                    compact: false
                                    metric: studio.metric
                                    info: studio.toolingBefore(0)
                                    onClicked: studio.openStack(0)
                                }

                                Repeater {
                                    model: studio.rows.length
                                    delegate: Rectangle {
                                        id: cRow
                                        objectName: "cad-bend-row-" + index
                                        required property int index
                                        readonly property var row: studio.rows[index] || null
                                        readonly property var change: studio.changeBefore(index)
                                        function finishDragReorder() { studio.finishDrag() }
                                        Layout.topMargin: change ? cRowTooling.implicitHeight + 5 : 0
                                        readonly property var bObj: studio.bends[index] || studio.emptyBend
                                        readonly property bool sel: studio.selectedStepIndex === index
                                        readonly property bool isDraggingMe: studio.dragFrom === index
                                        readonly property bool isDropTarget: studio.dragFrom >= 0 && studio.dragTo === index && studio.dragFrom !== index
                                        readonly property var statusInfo: studio.stepStatus(index)
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 46
                                        radius: 6
                                        opacity: isDraggingMe ? 0.55 : 1.0
                                        color: statusInfo.kind === "error" ? (sel ? "#FEF2F2" : "#FFF7F7")
                                             : (sel ? "#EBF5FF" : "#FFFFFF")
                                        border.color: isDraggingMe ? "#38BDF8"
                                                    : (statusInfo.kind === "error" ? "#EF4444" : (sel ? "#2D83B2" : "#CBD5E1"))
                                        border.width: (sel || isDraggingMe) ? 2 : 1

                                        CadToolingRow {
                                            id: cRowTooling
                                            objectName: "cad-tool-change-" + cRow.index
                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            anchors.bottom: parent.top
                                            anchors.bottomMargin: 5
                                            compact: false
                                            metric: studio.metric
                                            info: cRow.change ? studio.toolingBefore(cRow.index) : null
                                            onClicked: studio.openStack(cRow.index)
                                        }

                                        // Drop Insertion Indicator Line
                                        Rectangle {
                                            visible: cRow.isDropTarget
                                            anchors.left: parent.left; anchors.right: parent.right
                                            anchors.top: studio.dragFrom > cRow.index ? parent.top : undefined
                                            anchors.bottom: studio.dragFrom < cRow.index ? parent.bottom : undefined
                                            height: 4; radius: 2; color: "#2D83B2"; z: 10
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            preventStealing: true
                                            property real pressY: 0
                                            property bool startedDrag: false
                                            cursorShape: startedDrag ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                                            onPressed: function(mouse) {
                                                pressY = mouse.y
                                                startedDrag = false
                                                studio.selectStep(cRow.index)
                                            }
                                            onPositionChanged: function(mouse) {
                                                if (!pressed) return
                                                if (!startedDrag && Math.abs(mouse.y - pressY) > 6) {
                                                    startedDrag = true
                                                    studio.dragFrom = cRow.index
                                                    studio.dragTo = cRow.index
                                                }
                                                if (startedDrag) {
                                                    var ptInCol = mapToItem(compactSeqCol, mouse.x, mouse.y)
                                                    studio.dragTo = studio.slotAt(compactSeqCol, ptInCol.y)
                                                }
                                            }
                                            onReleased: {
                                                if (startedDrag) studio.finishDrag()
                                                startedDrag = false
                                            }
                                            onCanceled: {
                                                startedDrag = false
                                                studio.dragFrom = -1
                                                studio.dragTo = -1
                                            }
                                        }

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 8
                                            anchors.rightMargin: 8
                                            spacing: 4

                                            // Col 1: Drag Grip + Step Circle + Bend ID (locked 82px)
                                            Item {
                                                Layout.minimumWidth: 82; Layout.preferredWidth: 82; Layout.maximumWidth: 82
                                                Layout.fillHeight: true
                                                RowLayout {
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    anchors.left: parent.left; anchors.right: parent.right
                                                    spacing: 5
                                                    Text { renderType: Text.NativeRendering; text: "\u22EE\u22EE"; color: "#64748B"; font.bold: true; font.pixelSize: 13 }
                                                    Rectangle {
                                                        Layout.preferredWidth: 24; Layout.preferredHeight: 24; radius: 12
                                                        color: cRow.statusInfo.kind === "error" ? "#DC2626" : (cRow.sel ? "#2D83B2" : "#1E293B")
                                                        Text { anchors.centerIn: parent; renderType: Text.NativeRendering; text: String(cRow.index + 1); color: "#FFFFFF"; font.bold: true; font.pixelSize: 11 }
                                                    }
                                                    Text { renderType: Text.NativeRendering; text: cRow.bObj.id; color: "#0F172A"; font.family: "Consolas"; font.bold: true; font.pixelSize: 13 }
                                                    Text { visible: cRow.bObj.locked === true; renderType: Text.NativeRendering; text: "\uD83D\uDD12"; font.pixelSize: 10 }
                                                    Item { Layout.fillWidth: true }
                                                }
                                            }

                                            // Col 2: Mode (locked 44px)
                                            Rectangle {
                                                Layout.minimumWidth: 44; Layout.preferredWidth: 44; Layout.maximumWidth: 44
                                                Layout.preferredHeight: 22
                                                radius: 4
                                                color: "#E2E8F0"
                                                Text { anchors.centerIn: parent; renderType: Text.NativeRendering; text: cRow.bObj.mode; color: "#1E293B"; font.bold: true; font.pixelSize: 10 }
                                            }

                                            // Col 3: Angle + Dir (locked 72px)
                                            ColumnLayout {
                                                Layout.minimumWidth: 72; Layout.preferredWidth: 72; Layout.maximumWidth: 72
                                                spacing: 0
                                                Text {
                                                    Layout.fillWidth: true
                                                    horizontalAlignment: Text.AlignHCenter
                                                    renderType: Text.NativeRendering
                                                    text: cRow.bObj.angle.toFixed(1) + "\u00B0"
                                                    color: "#0F172A"
                                                    font.family: "Consolas"
                                                    font.bold: true
                                                    font.pixelSize: 12
                                                }
                                                Text {
                                                    Layout.fillWidth: true
                                                    horizontalAlignment: Text.AlignHCenter
                                                    renderType: Text.NativeRendering
                                                    text: cRow.bObj.dir === "down" ? "\u2193 DOWN" : "\u2191 UP"
                                                    color: cRow.bObj.dir === "down" ? "#B45309" : "#0369A1"
                                                    font.bold: true
                                                    font.pixelSize: 10
                                                }
                                            }

                                            // Col 4: Width (locked 56px)
                                            Text {
                                                Layout.minimumWidth: 56; Layout.preferredWidth: 56; Layout.maximumWidth: 56
                                                horizontalAlignment: Text.AlignHCenter
                                                renderType: Text.NativeRendering
                                                text: studio.len(studio.stepWidth(cRow.index), 2)
                                                color: "#0F172A"
                                                font.family: "Consolas"
                                                font.bold: true
                                                font.pixelSize: 12
                                            }

                                            // Col 5: Tonnage (locked 48px)
                                            Text {
                                                Layout.minimumWidth: 48; Layout.preferredWidth: 48; Layout.maximumWidth: 48
                                                horizontalAlignment: Text.AlignHCenter
                                                renderType: Text.NativeRendering
                                                text: studio.stepTonnage(cRow.index).toFixed(1) + " T"
                                                color: "#0F172A"
                                                font.family: "Consolas"
                                                font.bold: true
                                                font.pixelSize: 12
                                            }

                                            // Col 6: V-Die (locked 54px)
                                            Rectangle {
                                                Layout.minimumWidth: 54; Layout.preferredWidth: 54; Layout.maximumWidth: 54
                                                Layout.preferredHeight: 24
                                                radius: 4
                                                color: "#F0F9FF"
                                                border.color: "#BAE6FD"
                                                border.width: 1
                                                Text {
                                                    anchors.centerIn: parent
                                                    renderType: Text.NativeRendering
                                                    text: studio.rowDie(cRow.row)
                                                    color: "#0369A1"
                                                    font.family: "Consolas"
                                                    font.bold: true
                                                    font.pixelSize: 11
                                                }
                                            }

                                            // Col 7: Punch (locked 48px)
                                            Text {
                                                Layout.minimumWidth: 48; Layout.preferredWidth: 48; Layout.maximumWidth: 48
                                                horizontalAlignment: Text.AlignHCenter
                                                renderType: Text.NativeRendering
                                                text: studio.rowPunch(cRow.row)
                                                color: "#0F172A"
                                                font.family: "Consolas"
                                                font.bold: true
                                                font.pixelSize: 12
                                            }

                                            // Col 8: Ref / Setup / Change (fillWidth, matches header exactly)
                                            ColumnLayout {
                                                Layout.fillWidth: true
                                                Layout.minimumWidth: 80
                                                spacing: 0
                                                Text {
                                                    Layout.fillWidth: true
                                                    horizontalAlignment: Text.AlignHCenter
                                                    renderType: Text.NativeRendering
                                                    text: (cRow.bObj.ref || "EDGE") + " \u00B7 " + (cRow.bObj.setup || "STD")
                                                    color: "#1E293B"
                                                    font.bold: true
                                                    font.pixelSize: 11
                                                }
                                                Text {
                                                    Layout.fillWidth: true
                                                    horizontalAlignment: Text.AlignHCenter
                                                    renderType: Text.NativeRendering
                                                    text: "S" + (cRow.bObj.station || 1) + " \u00B7 " + studio.stepChangeLabel(cRow.index)
                                                    color: cRow.bObj.swap ? "#B45309" : "#475569"
                                                    font.family: "Consolas"
                                                    font.bold: true
                                                    font.pixelSize: 10
                                                }
                                            }

                                            // Col 9: BG Pos X (locked 68px)
                                            Rectangle {
                                                Layout.minimumWidth: 68; Layout.preferredWidth: 68; Layout.maximumWidth: 68
                                                Layout.preferredHeight: 28
                                                radius: 5
                                                color: "#F8FAFC"
                                                border.color: "#CBD5E1"
                                                border.width: 1
                                                Text { anchors.centerIn: parent; renderType: Text.NativeRendering; text: studio.len(studio.stepBackgaugeX(cRow.index), 3, false); color: "#0F172A"; font.family: "Consolas"; font.bold: true; font.pixelSize: 12 }
                                            }

                                            // Col 10: Editable BG R (locked 70px)
                                            Rectangle {
                                                Layout.minimumWidth: 70; Layout.preferredWidth: 70; Layout.maximumWidth: 70
                                                Layout.preferredHeight: 28
                                                radius: 5
                                                color: "#F0F9FF"
                                                border.color: "#2D83B2"
                                                border.width: 1
                                                BgrInput { objectName: "cad-row-bgr-" + cRow.index; anchors.fill: parent; rowIndex: cRow.index }
                                            }

                                            // Col 11: Status Badge (locked 58px)
                                            Rectangle {
                                                Layout.minimumWidth: 58; Layout.preferredWidth: 58; Layout.maximumWidth: 58
                                                Layout.preferredHeight: 24
                                                radius: 5
                                                color: cRow.statusInfo.kind === "error" ? "#FEE2E2"
                                                     : (cRow.statusInfo.kind === "warn" ? "#FEF3C7" : "#DCFCE7")
                                                border.color: cRow.statusInfo.kind === "error" ? "#F87171"
                                                            : (cRow.statusInfo.kind === "warn" ? "#FBBF24" : "#86EFAC")
                                                border.width: 1
                                                Text {
                                                    anchors.centerIn: parent
                                                    renderType: Text.NativeRendering
                                                    text: cRow.statusInfo.kind === "ok" ? "\u2713 OK" : (cRow.statusInfo.kind === "error" ? "\u26A0 ERR" : "\u26A0 WRN")
                                                    color: cRow.statusInfo.kind === "error" ? "#B91C1C"
                                                         : (cRow.statusInfo.kind === "warn" ? "#B45309" : "#15803D")
                                                    font.bold: true
                                                    font.pixelSize: 10
                                                }
                                            }

                                            // Col 12: Quick Expand to Sim (locked 50px)
                                            Rectangle {
                                                Layout.minimumWidth: 50; Layout.preferredWidth: 50; Layout.maximumWidth: 50
                                                Layout.preferredHeight: 28
                                                radius: 5
                                                color: "#1E232A"
                                                Text { anchors.centerIn: parent; renderType: Text.NativeRendering; text: "\u25B6 SIM"; color: "#38BDF8"; font.bold: true; font.pixelSize: 10 }
                                                MouseArea {
                                                    anchors.fill: parent
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        studio.selectStep(cRow.index)
                                                        studio.viewMode = 0
                                                        studio.expandRequested()
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // Selected Step Inspector Strip (Full Tooling Names, Setup, Change, Warnings & Editable BG R)
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 36
                            radius: 6
                            color: "#F8FAFC"
                            border.color: "#CBD5E1"
                            border.width: 1
                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 8
                                spacing: 8
                                readonly property var selB: studio.bends[studio.step] || studio.emptyBend
                                Text {
                                    Layout.fillWidth: true
                                    renderType: Text.NativeRendering
                                    text: "STEP " + (studio.step + 1) + " (" + parent.selB.id + ") \u00B7 "
                                        + studio.punchName + " / " + studio.dieName
                                        + " \u00B7 Chg: " + studio.stepChangeLabel(studio.selectedStepIndex)
                                        + (parent.selB.warn ? (" \u00B7 \u26A0 " + parent.selB.warn) : " \u00B7 Ready")
                                    color: parent.selB.warn ? "#B45309" : "#1E293B"
                                    font.family: "Segoe UI"
                                    font.bold: true
                                    font.pixelSize: 11
                                    elide: Text.ElideRight
                                }
                                Text { renderType: Text.NativeRendering; text: "BG R"; color: "#334155"; font.bold: true; font.pixelSize: 11 }
                                Rectangle {
                                    Layout.preferredWidth: 78
                                    Layout.preferredHeight: 26
                                    radius: 4
                                    color: "#FFFFFF"
                                    border.color: "#2D83B2"
                                    border.width: 1
                                    BgrInput { objectName: "cad-bgr-input"; anchors.fill: parent; rowIndex: studio.step }
                                }
                            }
                        }
                    }
                }

                // Loaded State: Graphical Punch Stack Bar (with Part Contact Envelope) + Generate Program CTA
                RowLayout {
                    visible: studio.hasFile
                    Layout.fillWidth: true
                    Layout.preferredHeight: 60
                    Layout.minimumHeight: 60
                    Layout.maximumHeight: 60
                    spacing: 8

                    // Graphical Punch Segment Stack Bar (shows scaled part footprint outline + clicks open full layout)
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: 7
                        color: compactStackMa.containsMouse ? "#F8FAFC" : "#FFFFFF"
                        border.color: studio.punchStackCoversSelected ? (compactStackMa.containsMouse ? "#2D83B2" : "#CBD5E1") : "#DC2626"
                        border.width: studio.punchStackCoversSelected ? 1 : 2

                        MouseArea {
                            id: compactStackMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: studio.stackOpen = true
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            anchors.topMargin: 5
                            anchors.bottomMargin: 4
                            spacing: 10

                            ColumnLayout {
                                Layout.preferredWidth: 118
                                Layout.minimumWidth: 118
                                Layout.maximumWidth: 118
                                spacing: 1
                                Text {
                                    renderType: Text.NativeRendering
                                    text: "PUNCH STACK S" + studio.station + " \u25F0"
                                    color: "#0369A1"
                                    font.family: "Segoe UI"
                                    font.bold: true
                                    font.pixelSize: 10
                                }
                                Text {
                                    renderType: Text.NativeRendering
                                    text: studio.len(studio.punchStackTotalIn, 2) + " \u00B7 " + studio.currentPunchStack.length + " pcs"
                                    color: "#0F172A"
                                    font.family: "Consolas"
                                    font.bold: true
                                    font.pixelSize: 11
                                }
                                Text {
                                    renderType: Text.NativeRendering
                                    text: studio.currentPunchStack.length === 0 ? qsTr("No stack assigned")
                                        : studio.punchShort ? qsTr("INVENTORY SHORT")
                                        : studio.punchStackCoversSelected ? qsTr("Shared by %1 bends").arg(studio.sharedBends)
                                        : qsTr("NOT COVERED")
                                    color: studio.punchStackCoversSelected ? "#0F766E" : "#B91C1C"
                                    font.family: "Segoe UI"
                                    font.bold: true
                                    font.pixelSize: 10
                                }
                            }

                            // Scaled physical segments + Amber/Red Part Width Envelope Outline
                            CadToolStackBar {
                                Layout.fillWidth: true
                                bend: studio.bend
                                metric: studio.metric
                            }
                        }
                    }

                    // Generate Program Primary CTA
                    Rectangle {
                        objectName: "cad-generate-button"
                        readonly property bool active: studio.canGenerate
                        Layout.preferredWidth: 232
                        Layout.fillHeight: true
                        radius: 7
                        color: active ? "#15803D" : "#64748B"
                        opacity: active ? 1 : 0.6
                        Text {
                            anchors.centerIn: parent
                            renderType: Text.NativeRendering
                            text: studio.planning ? qsTr("PLANNING...") : qsTr("\u2713  GENERATE BEND PROGRAM")
                            color: "#FFFFFF"
                            font.family: "Segoe UI"
                            font.bold: true
                            font.pixelSize: 13
                        }
                        MouseArea {
                            anchors.fill: parent
                            enabled: parent.active
                            cursorShape: Qt.PointingHandCursor
                            onClicked: studio.generate()
                        }
                    }
                }
            }
        }

        // Studio: tooling and step details, simulation/flat/folded view, sequence.
        Loader {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.margins: 10
            active: studio.expanded
            visible: active
            sourceComponent: RowLayout {
                spacing: 10

                // -----------------------------------------------------------------
                // LEFT COLUMN (272px): Tooling Alternatives + Punch Stack + Full Step Inspector
                // -----------------------------------------------------------------
                Rectangle {
                    Layout.preferredWidth: 272
                    Layout.fillHeight: true
                    radius: 8
                    color: "#FFFFFF"
                    border.color: "#CBD5E1"
                    border.width: 1

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 9
                        spacing: 6

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            Text {
                                Layout.fillWidth: true
                                renderType: Text.NativeRendering
                                text: qsTr("PLANNER TOOLING OPTIONS")
                                color: "#334155"
                                font.family: "Segoe UI"
                                font.bold: true
                                font.pixelSize: 11
                                font.letterSpacing: 0.4
                            }
                            SmallToolbarBtn {
                                objectName: "cad-tooling-options-button"
                                Layout.preferredHeight: 22
                                label: qsTr("DETAILS")
                                accent: true
                                active: studio.toolingOptions.length > 0
                                onClicked: studio.toolingDetailsRequested()
                            }
                        }

                        // Real planner alternatives; the list scrolls when they do not fit.
                        ListView {
                            id: toolingList
                            objectName: "cad-studio-tooling-list"
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Layout.minimumHeight: 58
                            Layout.preferredHeight: count > 0 ? count * 64 - 6 : 58
                            Layout.maximumHeight: count > 0 ? count * 64 - 6 : 58
                            clip: true
                            spacing: 6
                            boundsBehavior: Flickable.StopAtBounds
                            model: studio.toolingOptions
                            delegate: Rectangle {
                                id: tOpt
                                required property int index
                                required property var modelData
                                readonly property var meta: modelData.meta || ({})
                                readonly property bool on: modelData.active === true
                                readonly property bool clear: meta.clear === true
                                width: ListView.view.width
                                height: 58
                                radius: 6
                                opacity: on || modelData.available === true ? 1 : 0.55
                                color: on ? "#EBF5FF" : "#F8FAFC"
                                border.color: on ? "#2D83B2" : "#CBD5E1"
                                border.width: on ? 2 : 1

                                MouseArea {
                                    anchors.fill: parent
                                    enabled: !tOpt.on && tOpt.modelData.available === true && !studio.planning
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: studio.appState.selectCadToolingAlternative(tOpt.modelData.index)
                                }

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: 6
                                    spacing: 2
                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text {
                                            Layout.fillWidth: true
                                            renderType: Text.NativeRendering
                                            text: qsTr("Option %1").arg(tOpt.index + 1) + " \u00B7 "
                                                + (tOpt.meta.flangeGauge ? qsTr("fingers on flange")
                                                   : "IR " + studio.len(Number(tOpt.meta.predictedInsideRadiusMm) / 25.4, 3))
                                            color: tOpt.on ? "#0369A1" : "#0F172A"
                                            font.bold: true
                                            font.pixelSize: 11
                                            elide: Text.ElideRight
                                        }
                                        Rectangle {
                                            Layout.preferredHeight: 17
                                            implicitWidth: Math.min(110, tBadge.implicitWidth + 10)
                                            radius: 3
                                            color: tOpt.clear ? "#DCFCE7" : "#FEE2E2"
                                            Text {
                                                id: tBadge
                                                anchors.centerIn: parent
                                                width: Math.min(implicitWidth, 100)
                                                renderType: Text.NativeRendering
                                                text: tOpt.clear ? "CLEAR" : String(tOpt.meta.status || qsTr("NOT VIABLE")).toUpperCase()
                                                color: tOpt.clear ? "#15803D" : "#B91C1C"
                                                font.bold: true
                                                font.pixelSize: 10
                                                elide: Text.ElideRight
                                            }
                                        }
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        renderType: Text.NativeRendering
                                        text: tOpt.meta.punchName || "-"
                                        color: "#1E293B"
                                        font.bold: true
                                        font.pixelSize: 11
                                        elide: Text.ElideRight
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        renderType: Text.NativeRendering
                                        text: (tOpt.meta.dieName || "-") + (Number(tOpt.meta.openingMm) > 0
                                            ? " \u00B7 V " + studio.len(Number(tOpt.meta.openingMm) / 25.4, 2) : "")
                                        color: "#0369A1"
                                        font.family: "Consolas"
                                        font.bold: true
                                        font.pixelSize: 10
                                        elide: Text.ElideRight
                                    }
                                }
                            }
                            Text {
                                anchors.fill: parent
                                visible: toolingList.count === 0
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                wrapMode: Text.WordWrap
                                renderType: Text.NativeRendering
                                text: studio.planning ? qsTr("Planning...") : qsTr("The planner has no tooling alternatives for this file.")
                                color: "#64748B"
                                font.bold: true
                                font.pixelSize: 11
                            }
                        }

                        Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: "#E2E8F0" }

                        // Scalable Punch & Die Segment Stack Summary (handles 6" to 60"+ with Full-Width Blueprint!)
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            Text {
                                Layout.fillWidth: true
                                renderType: Text.NativeRendering
                                text: qsTr("SEGMENT STACK (S%1)").arg(studio.station)
                                color: "#334155"
                                font.family: "Segoe UI"
                                font.bold: true
                                font.pixelSize: 11
                                font.letterSpacing: 0.4
                            }
                            Rectangle {
                                objectName: "cad-studio-stack-toggle"
                                Layout.preferredHeight: 20
                                implicitWidth: expStkLbl.implicitWidth + 12
                                radius: 4
                                color: expStkMa.containsMouse ? "#2D83B2" : "#E0F2FE"
                                border.color: "#2D83B2"
                                border.width: 1
                                Text {
                                    id: expStkLbl
                                    anchors.centerIn: parent
                                    renderType: Text.NativeRendering
                                    text: "\u25F0 FULL VIEW"
                                    color: expStkMa.containsMouse ? "#FFFFFF" : "#0369A1"
                                    font.bold: true
                                    font.pixelSize: 9
                                }
                                MouseArea {
                                    id: expStkMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: studio.stackOpen = true
                                }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: sideStackCol.implicitHeight + 14
                            radius: 6
                            color: sideStackMa.containsMouse ? "#F0F9FF" : "#F8FAFC"
                            border.color: studio.punchStackCoversSelected ? (sideStackMa.containsMouse ? "#2D83B2" : "#CBD5E1") : "#F59E0B"
                            border.width: studio.punchStackCoversSelected ? 1 : 2

                            MouseArea {
                                id: sideStackMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: studio.stackOpen = true
                            }

                            ColumnLayout {
                                id: sideStackCol
                                anchors.fill: parent
                                anchors.margins: 7
                                spacing: 5

                                // Scaled visual track with Amber/Red Part Contact Envelope Outline
                                CadToolStackBar {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 26
                                    bend: studio.bend
                                    metric: studio.metric
                                    barHeight: 18
                                    showCaption: false
                                }

                                // Readable BOM summary lines (NEVER cramped even for 44"+ multi-segment stacks!)
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 5
                                    Text { renderType: Text.NativeRendering; text: "PUNCH:"; color: "#475569"; font.bold: true; font.pixelSize: 10 }
                                    Text {
                                        Layout.fillWidth: true
                                        renderType: Text.NativeRendering
                                        text: studio.stackSummaryBom(studio.currentPunchStack) + " (" + studio.len(studio.punchStackTotalIn, 1) + ")"
                                        color: "#0F172A"
                                        font.family: "Consolas"
                                        font.bold: true
                                        font.pixelSize: 10
                                        elide: Text.ElideRight
                                    }
                                }
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 5
                                    Text { renderType: Text.NativeRendering; text: "DIE:"; color: "#475569"; font.bold: true; font.pixelSize: 10 }
                                    Text {
                                        Layout.fillWidth: true
                                        renderType: Text.NativeRendering
                                        text: studio.stackSummaryBom(studio.currentDieStack) + " (" + studio.len(studio.dieStackTotalIn, 1) + ")"
                                        color: "#334155"
                                        font.family: "Consolas"
                                        font.bold: true
                                        font.pixelSize: 10
                                        elide: Text.ElideRight
                                    }
                                }

                                Text {
                                    renderType: Text.NativeRendering
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                    text: studio.stackVerdict
                                    color: studio.punchStackCoversSelected ? "#15803D" : "#B91C1C"
                                    font.family: "Consolas"
                                    font.bold: true
                                    font.pixelSize: 10
                                }
                            }
                        }

                        Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: "#E2E8F0" }

                        // Full Selected Step Inspector (BG X, BG R, Width, Tonnage, V-Die, Punch, Mode/Dir, Ref/Setup)
                        Text {
                            renderType: Text.NativeRendering
                            text: qsTr("STEP %1 INSPECTOR").arg(studio.step + 1)
                            color: "#334155"
                            font.family: "Segoe UI"
                            font.bold: true
                            font.pixelSize: 11
                            font.letterSpacing: 0.4
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 40
                                radius: 6
                                color: "#F8FAFC"
                                border.color: "#CBD5E1"
                                border.width: 1
                                ColumnLayout {
                                    anchors.centerIn: parent; spacing: 0
                                    Text { Layout.alignment: Qt.AlignHCenter; renderType: Text.NativeRendering; text: "BG POS (X)"; color: "#475569"; font.bold: true; font.pixelSize: 10 }
                                    Text { Layout.alignment: Qt.AlignHCenter; renderType: Text.NativeRendering; text: studio.len(studio.stepBackgaugeX(studio.selectedStepIndex), 3); color: "#0F172A"; font.family: "Consolas"; font.bold: true; font.pixelSize: 12 }
                                }
                            }
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 40
                                radius: 6
                                color: "#F0F9FF"
                                border.color: "#2D83B2"
                                border.width: 1
                                ColumnLayout {
                                    anchors.centerIn: parent; spacing: 0
                                    Text { Layout.alignment: Qt.AlignHCenter; renderType: Text.NativeRendering; text: "BG R (EDIT)"; color: "#0369A1"; font.bold: true; font.pixelSize: 10 }
                                    BgrInput { objectName: "cad-studio-bgr-input"; Layout.alignment: Qt.AlignHCenter; Layout.preferredWidth: 110; rowIndex: studio.step }
                                }
                            }
                        }

                        // 2x3 Crisp Bend Parameters Grid (Width, Ton, V-Die, Punch, Ref/Setup, Mode/Chg)
                        Rectangle {
                            id: stepSpecBox
                            Layout.fillWidth: true
                            implicitHeight: stepSpecGrid.implicitHeight + 12
                            radius: 6
                            color: "#F8FAFC"
                            border.color: "#CBD5E1"
                            border.width: 1
                            readonly property var curB: studio.bends[studio.step] || studio.emptyBend

                            GridLayout {
                                id: stepSpecGrid
                                anchors.fill: parent
                                anchors.margins: 6
                                columns: 2
                                columnSpacing: 8
                                rowSpacing: 4

                                RowLayout {
                                    Layout.fillWidth: true; spacing: 4
                                    Text { renderType: Text.NativeRendering; text: "WIDTH:"; color: "#475569"; font.bold: true; font.pixelSize: 10 }
                                    Text { renderType: Text.NativeRendering; text: studio.len(studio.stepWidth(studio.selectedStepIndex), 2); color: "#0F172A"; font.family: "Consolas"; font.bold: true; font.pixelSize: 11 }
                                }
                                RowLayout {
                                    Layout.fillWidth: true; spacing: 4
                                    Text { renderType: Text.NativeRendering; text: "TON:"; color: "#475569"; font.bold: true; font.pixelSize: 10 }
                                    Text { renderType: Text.NativeRendering; text: studio.stepTonnage(studio.selectedStepIndex).toFixed(1) + " T"; color: "#0F172A"; font.family: "Consolas"; font.bold: true; font.pixelSize: 11 }
                                }
                                RowLayout {
                                    Layout.fillWidth: true; spacing: 4
                                    Text { renderType: Text.NativeRendering; text: "V-DIE:"; color: "#475569"; font.bold: true; font.pixelSize: 10 }
                                    Text { renderType: Text.NativeRendering; text: studio.rowDie(studio.bend); color: "#0369A1"; font.family: "Consolas"; font.bold: true; font.pixelSize: 11 }
                                }
                                RowLayout {
                                    Layout.fillWidth: true; spacing: 4
                                    Text { renderType: Text.NativeRendering; text: "PUNCH:"; color: "#475569"; font.bold: true; font.pixelSize: 10 }
                                    Text { renderType: Text.NativeRendering; text: studio.rowPunch(studio.bend); color: "#0F172A"; font.family: "Consolas"; font.bold: true; font.pixelSize: 11 }
                                }
                                RowLayout {
                                    Layout.fillWidth: true; spacing: 4
                                    Text { renderType: Text.NativeRendering; text: "REF:"; color: "#475569"; font.bold: true; font.pixelSize: 10 }
                                    Text { renderType: Text.NativeRendering; text: (stepSpecBox.curB.ref || "EDGE") + " \u00B7 " + (stepSpecBox.curB.setup || "STD"); color: "#1E293B"; font.family: "Consolas"; font.bold: true; font.pixelSize: 11 }
                                }
                                RowLayout {
                                    Layout.fillWidth: true; spacing: 4
                                    Text { renderType: Text.NativeRendering; text: "CHG:"; color: "#475569"; font.bold: true; font.pixelSize: 10 }
                                    Text { renderType: Text.NativeRendering; text: (stepSpecBox.curB.mode || "AIR") + " \u00B7 " + studio.stepChangeLabel(studio.selectedStepIndex); color: "#1E293B"; font.family: "Consolas"; font.bold: true; font.pixelSize: 11 }
                                }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 40
                            radius: 6
                            color: studio.planOk ? "#F0FDF4" : (studio.hasErrors ? "#FEF2F2" : "#FFFBEB")
                            border.color: studio.planOk ? "#86EFAC" : (studio.hasErrors ? "#FECACA" : "#FCD34D")
                            border.width: 1
                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 6
                                spacing: 1
                                Text {
                                    Layout.fillWidth: true
                                    renderType: Text.NativeRendering
                                    text: studio.planOk ? qsTr("\u2713 ALL BENDS CLEAR") : "\u26A0 " + studio.planText
                                    color: studio.planColor
                                    font.bold: true
                                    font.pixelSize: 11
                                    elide: Text.ElideRight
                                }
                                Text {
                                    Layout.fillWidth: true
                                    renderType: Text.NativeRendering
                                    text: studio.planDetail
                                    color: studio.planColor
                                    font.bold: true
                                    font.pixelSize: 10
                                    elide: Text.ElideRight
                                }
                            }
                        }

                        Item { Layout.fillHeight: true }
                    }
                }

                // -----------------------------------------------------------------
                // CENTER VIEWPORT (~740px): 3 REAL LIVE VISUALIZATIONS!
                // -----------------------------------------------------------------
                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: 8
                    color: "#14181F"
                    border.color: "#334155"
                    border.width: 1
                    clip: true

                    // =============================================================
                    // MODE 0: REAL Qt Quick 3D BEND SIMULATION (Shared with RUN!)
                    // =============================================================
                    Item {
                        id: cadSimHost
                        visible: studio.viewMode === 0
                        anchors.fill: parent
                        readonly property bool ready: studio.hasBends && studio.records.failedBend === 0

                        Production.RunExecutionCanvas {
                            id: simCanvas
                            visible: cadSimHost.ready
                            anchors.fill: parent
                            // Drawing only: the pose uses differences between ram targets, so the
                            // opening cancels out. Without a controller any positive value works.
                            readonly property real machineOpening: studio.appState ? studio.appState.authoritativeRamToTableOpening() : NaN
                            readonly property real opening: machineOpening > 0 ? machineOpening : 8.25
                            function ramTarget(field) {
                                return studio.appState ? studio.appState.physicalRunRamTarget(studio.record[field], opening) : NaN
                            }
                            sceneMode: "LIVE"
                            liveProjectionMode: "SIDE"
                            live3DActive: sceneLoader.status === Loader.Ready
                            liveStatusCardVisible: sceneLoader.status !== Loader.Ready
                            liveBendBadgesVisible: false
                            toolingAppearance: "SOLID"
                            onToolingAppearanceToggleRequested: toolingAppearance = toolingAppearance === "TRANSLUCENT" ? "SOLID" : "TRANSLUCENT"
                            guides: false
                            liveCameraOrientation: studio.appState ? studio.appState.runLiveCameraOrientation : "ISO_TOP_LEFT"
                            liveMaxFps: studio.appState ? studio.appState.liveAnimationMaxFps : 0
                            backgaugeFingerStyle: studio.appState ? studio.appState.backgaugeFingerStyle : "ORIGINAL"
                            metricUnits: studio.metric
                            running: studio.playing
                            simulatedPlayback: studio.playing
                            simulatedFullSequence: true
                            simJogRamSpeedIpm: studio.appState ? studio.appState.jogRamSpeed : 5
                            simBendRamSpeedIpm: studio.appState ? studio.appState.bendRamSpeed : 5
                            physicalRamToTableOpening: opening
                            physicalMaterialClampRatePercentage: studio.appState ? studio.appState.materialClampRatePercentage : 5
                            physicalStartPosition: ramTarget("startPosition")
                            physicalClampPosition: ramTarget("clampPosition")
                            physicalFinalPosition: ramTarget("finalPosition")
                            physicalExecutionPhase: studio.atDepth && !studio.playing ? "BEND_MOVE" : ""
                            physicalRamPosition: studio.atDepth && !studio.playing ? physicalFinalPosition : physicalStartPosition
                            backGaugeEnabled: !studio.appState || /^G5[4-9]$/.test(
                                String(studio.appState.backGaugeCoordinateSystem || "G54").toUpperCase())
                            backGaugeRetractDistanceIn: Number(studio.record.backGaugeRetractIn) > 0
                                ? Number(studio.record.backGaugeRetractIn)
                                : (studio.appState ? studio.appState.backGaugeRetractBetweenBendsInch : 2)
                            backGaugeBumpOffDistanceIn: studio.appState ? studio.appState.backGaugeBumpOffDistanceInch : 0.25
                            autoClampDwellSeconds: studio.appState && studio.appState.autoClampToBendEnabled
                                ? studio.appState.autoClampDwellSec : 0
                            punchCoverageSideToleranceIn: studio.appState ? studio.appState.punchCoverageSideToleranceIn : 0
                            flatPatternContourRenderer: studio.appState ? studio.appState.runFlatPatternContourRenderer : "classic"
                            programName: studio.appState ? studio.appState.cadProgramName : ""
                            programPreviewJson: studio.previewJson
                            selectedBendIndex: studio.selectedStepIndex
                            selectedBend: studio.record
                            programBends: studio.records.bends
                            punchCatalog: studio.appState ? studio.appState.cadPunchCatalog : []
                            dieCatalog: studio.appState ? studio.appState.cadDieCatalog : []
                            onSimulatedCycleCompleted: {
                                if (studio.step + 1 < studio.rows.length)
                                    studio.selectStep(studio.step + 1)
                                else
                                    studio.playing = false
                            }
                        }

                        // The scene does not redraw a still frame by itself when the step changes.
                        Timer {
                            id: syncTimer
                            interval: 60
                            onTriggered: if (sceneLoader.item) sceneLoader.item.syncFrame()
                        }
                        Connections {
                            target: studio
                            function onRecordChanged() { syncTimer.restart() }
                            function onAtDepthChanged() { syncTimer.restart() }
                        }

                        // Side views frame the bend zone: punch, die, part and gauge finger.
                        function setView(mode) {
                            if (!sceneLoader.item)
                                return
                            sceneLoader.item.setViewMode(mode)
                            sideFrameTimer.restart()
                        }
                        function frameSideView() {
                            var live = sceneLoader.item
                            if (!live || String(live.viewMode).indexOf("side") !== 0)
                                return
                            var spanIn = Math.max(5.2, studio.flatBlankLength * 0.78, studio.stepBackgaugeX(studio.selectedStepIndex) * 1.65)
                            live.userAdjusted = true
                            live.applyFit(Qt.vector3d(0, 5, 0), spanIn * 10, -120, 120)
                        }
                        Timer { id: sideFrameTimer; interval: 180; onTriggered: cadSimHost.frameSideView() }
                        onWidthChanged: sideFrameTimer.restart()
                        onHeightChanged: sideFrameTimer.restart()

                        Loader {
                            id: sceneLoader
                            objectName: "cad-studio-live-3d"
                            anchors.fill: parent
                            z: 3
                            active: cadSimHost.visible && cadSimHost.ready
                                    && !(studio.appState && studio.appState.popupVisible)
                            source: "../../LiveScene3D.qml"
                            onLoaded: {
                                item.cameraStripVisible = false
                                item.canvas = simCanvas
                                cadSimHost.setView("side-left")
                            }
                            onStatusChanged: if (status === Loader.Error)
                                console.warn("[cad-studio] Qt Quick 3D view unavailable; using 2D side view")
                        }
                        Connections {
                            target: sceneLoader.item
                            function onFramesSeenChanged() {
                                if (sceneLoader.item.framesSeen <= 3)
                                    sideFrameTimer.restart()
                            }
                        }

                        Text {
                            anchors.centerIn: parent
                            width: parent.width - 60
                            visible: !cadSimHost.ready
                            horizontalAlignment: Text.AlignHCenter
                            wrapMode: Text.WordWrap
                            renderType: Text.NativeRendering
                            color: "#FCA5A5"
                            font.bold: true
                            font.pixelSize: 14
                            text: studio.records.failedBend > 0
                                ? qsTr("Step %1 cannot be simulated or generated with the selected punch, die, material and thickness.").arg(studio.records.failedBend)
                                : qsTr("No bends to simulate")
                        }

                        // Unified Sleek Top HUD Bar
                        Rectangle {
                            anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 10
                            height: 36; radius: 7; color: "#D90F172A"; border.color: "#334155"; border.width: 1; z: 10
                            RowLayout {
                                anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8; spacing: 6
                                Rectangle {
                                    Layout.preferredHeight: 24; implicitWidth: sPill.implicitWidth + 16; radius: 5; color: "#1E293B"; border.color: "#475569"; border.width: 1
                                    Text {
                                        id: sPill; anchors.centerIn: parent; renderType: Text.NativeRendering
                                        text: "SIM \u00B7 STEP " + (studio.step + 1) + "/" + studio.rows.length + " \u00B7 " + (studio.bends[studio.step] || studio.emptyBend).id
                                        color: "#F8FAFC"; font.family: "Consolas"; font.bold: true; font.pixelSize: 10
                                    }
                                }
                                Item { Layout.fillWidth: true }
                                // View Modes
                                RowLayout {
                                    spacing: 2
                                    Repeater {
                                        model: [
                                            { k: "side-left", lbl: "2D L" },
                                            { k: "side-right", lbl: "2D R" },
                                            { k: "top", lbl: "TOP" },
                                            { k: "iso", lbl: "3D ISO" }
                                        ]
                                        delegate: Rectangle {
                                            id: vmB
                                            required property var modelData
                                            readonly property bool on: sceneLoader.item !== null && sceneLoader.item.viewMode === modelData.k
                                            Layout.preferredHeight: 24; implicitWidth: vmL.implicitWidth + 14; radius: 4
                                            color: on ? "#2D83B2" : "transparent"
                                            Text { id: vmL; anchors.centerIn: parent; renderType: Text.NativeRendering; text: vmB.modelData.lbl; color: vmB.on ? "#FFFFFF" : "#94A3B8"; font.bold: true; font.pixelSize: 10 }
                                            MouseArea {
                                                anchors.fill: parent
                                                onClicked: cadSimHost.setView(vmB.modelData.k)
                                            }
                                        }
                                    }
                                }
                                // Ghost Punch Toggle
                                Rectangle {
                                    Layout.preferredHeight: 24; implicitWidth: 58; radius: 4
                                    color: simCanvas.toolingAppearance === "TRANSLUCENT" ? "#1E3A5F" : "transparent"
                                    border.color: "#38BDF8"; border.width: 1
                                    Text { anchors.centerIn: parent; renderType: Text.NativeRendering; text: "PUNCH"; color: "#E0F2FE"; font.bold: true; font.pixelSize: 10 }
                                    MouseArea {
                                        anchors.fill: parent
                                        onClicked: simCanvas.toolingAppearanceToggleRequested()
                                    }
                                }
                            }
                        }

                        // Bottom Transport Bar
                        Rectangle {
                            anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 10
                            height: 40; radius: 7; color: "#E60F172A"; border.color: "#334155"; border.width: 1; z: 10
                            RowLayout {
                                anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10; spacing: 8
                                Rectangle {
                                    Layout.preferredWidth: 78; Layout.preferredHeight: 28; radius: 5; color: "#2A313C"
                                    Text { anchors.centerIn: parent; renderType: Text.NativeRendering; text: "\u25C0 PREV"; color: "#F8FAFC"; font.bold: true; font.pixelSize: 10 }
                                    opacity: studio.step > 0 ? 1 : 0.5
                                    MouseArea { anchors.fill: parent; onClicked: { studio.playing = false; studio.selectStep(studio.step - 1) } }
                                }
                                Rectangle {
                                    Layout.preferredWidth: 78; Layout.preferredHeight: 28; radius: 5; color: "#2D83B2"
                                    Text { anchors.centerIn: parent; renderType: Text.NativeRendering; text: "NEXT \u25B6"; color: "#FFFFFF"; font.bold: true; font.pixelSize: 10 }
                                    opacity: studio.step + 1 < studio.rows.length ? 1 : 0.5
                                    MouseArea { anchors.fill: parent; onClicked: { studio.playing = false; studio.selectStep(studio.step + 1) } }
                                }
                                Rectangle {
                                    Layout.preferredWidth: 104; Layout.preferredHeight: 28; radius: 5; color: studio.playing ? "#D97706" : "#15803D"
                                    Text { anchors.centerIn: parent; renderType: Text.NativeRendering; text: studio.playing ? "\u23F8 PAUSE" : "\u25B6 PLAY SIM"; color: "#FFFFFF"; font.bold: true; font.pixelSize: 10 }
                                    objectName: "cad-studio-play"
                                    opacity: enabled ? 1 : 0.5
                                    enabled: cadSimHost.ready && !studio.planning
                                    MouseArea { anchors.fill: parent; onClicked: { studio.playing = !studio.playing; if (studio.playing) studio.atDepth = false } }
                                }
                                Rectangle {
                                    Layout.preferredWidth: 96; Layout.preferredHeight: 28; radius: 5
                                    color: studio.atDepth ? "#0284C7" : "#2A313C"; border.color: studio.atDepth ? "#38BDF8" : "#475569"; border.width: 1
                                    Text { anchors.centerIn: parent; renderType: Text.NativeRendering; text: studio.atDepth ? "\u2B07 AT DEPTH" : "\u2B07 DEPTH"; color: "#FFFFFF"; font.bold: true; font.pixelSize: 10 }
                                    MouseArea { anchors.fill: parent; onClicked: { studio.playing = false; studio.atDepth = !studio.atDepth } }
                                }
                                Item { Layout.fillWidth: true }
                                Text {
                                    renderType: Text.NativeRendering
                                    text: "X " + studio.len(studio.stepBackgaugeX(studio.selectedStepIndex), 3) + "  \u00B7  R " + studio.len(studio.stepBackgaugeR(studio.selectedStepIndex), 3)
                                    color: "#94A3B8"; font.family: "Consolas"; font.bold: true; font.pixelSize: 11
                                }
                            }
                        }
                    }

                    // =============================================================
                    // MODE 1: HIGH-PRECISION DIMENSIONED FLAT PATTERN BLUEPRINT
                    // =============================================================
                    Item {
                        visible: studio.viewMode === 1
                        anchors.fill: parent

                        Canvas {
                            id: fullFlatCanvas
                            // Drawn as Text items: canvas text looks soft on scaled displays.
                            property var textLabels: []
                            LabelLayer { labels: fullFlatCanvas.textLabels }
                            Text {
                                anchors.centerIn: parent
                                visible: !studio.realFlatData
                                renderType: Text.NativeRendering
                                text: qsTr("This file has no flat pattern geometry")
                                color: "#94A3B8"
                                font.bold: true
                                font.pixelSize: 13
                            }
                            anchors.fill: parent
                            property real zoom: 1.0
                            property int selStep: studio.selectedStepIndex
                            property var flatRef: studio.realFlatData
                            onZoomChanged: requestPaint()
                            onSelStepChanged: requestPaint()
                            onFlatRefChanged: requestPaint()
                            onWidthChanged: requestPaint()
                            onHeightChanged: requestPaint()

                            onPaint: {
                                var ctx = getContext("2d")
                                ctx.reset()
                                if (!studio.hasFile) return

                                // Blueprint 1" grid
                                ctx.strokeStyle = "rgba(148, 163, 184, 0.08)"
                                ctx.lineWidth = 1
                                for (var gx = 0; gx < width; gx += 28) { ctx.beginPath(); ctx.moveTo(gx, 0); ctx.lineTo(gx, height); ctx.stroke() }
                                for (var gy = 0; gy < height; gy += 28) { ctx.beginPath(); ctx.moveTo(0, gy); ctx.lineTo(width, gy); ctx.stroke() }
                                var padX = 95, padY = 90
                                var lbls = []
                                textLabels = []

                                // REAL imported Fusion 360 .bend polygon contour + real cutouts + real hinge lines!
                                if (studio.realFlatData && studio.realFlatData.loops && studio.realFlatData.loops.length > 0) {
                                    var rf = studio.realFlatData
                                    var bScale = Math.min((width - padX * 2) / Math.max(0.5, rf.width), (height - padY * 2) / Math.max(0.5, rf.length))
                                    var sc = bScale * zoom
                                    var rw = rf.width * sc, rh = rf.length * sc
                                    var ox = (width - rw) / 2 - rf.minX * sc
                                    var oy = (height - rh) / 2 - rf.minY * sc
                                    var bxR = ox + rf.minX * sc, byR = oy + rf.minY * sc

                                    // Outer contour first, then interior holes/cutouts
                                    for (var pass = 0; pass < 2; ++pass) {
                                        for (var li = 0; li < rf.loops.length; ++li) {
                                            var isOuter = (li === rf.outer)
                                            if ((pass === 0 && !isOuter) || (pass === 1 && isOuter)) continue
                                            var lp = rf.loops[li]
                                            ctx.beginPath()
                                            for (var pi = 0; pi < lp.length; ++pi) {
                                                var sx = ox + lp[pi].x * sc, sy = oy + lp[pi].y * sc
                                                if (pi === 0) ctx.moveTo(sx, sy); else ctx.lineTo(sx, sy)
                                            }
                                            ctx.closePath()
                                            ctx.fillStyle = isOuter ? "rgba(148, 163, 184, 0.22)" : "#14181F"
                                            ctx.strokeStyle = isOuter ? "#E2E8F0" : "#94A3B8"
                                            ctx.lineWidth = isOuter ? 2.2 : 1.5
                                            ctx.fill(); ctx.stroke()
                                        }
                                    }

                                    // Real Bend Hinge Lines
                                    for (var bi = 0; bi < rf.bendLines.length; ++bi) {
                                        var bl = rf.bendLines[bi]
                                        var isSelR = studio.isActiveLine(bl)
                                        ctx.save()
                                        ctx.setLineDash(isSelR ? [] : [8, 5])
                                        ctx.strokeStyle = isSelR ? "#38BDF8" : (bl.dir === "down" ? "#F59E0B" : "#22D3EE")
                                        ctx.lineWidth = isSelR ? 3.0 : 1.6
                                        var midX = 0, midY = 0, cnt = 0
                                        for (var si = 0; si < bl.lines.length; ++si) {
                                            var pA = bl.lines[si][0], pB = bl.lines[si][1]
                                            var ax = ox + pA.x * sc, ay = oy + pA.y * sc
                                            var bx2 = ox + pB.x * sc, by2 = oy + pB.y * sc
                                            ctx.beginPath(); ctx.moveTo(ax, ay); ctx.lineTo(bx2, by2); ctx.stroke()
                                            midX += (ax + bx2) * 0.5; midY += (ay + by2) * 0.5; cnt++
                                        }
                                        ctx.restore()
                                        if (cnt > 0) {
                                            midX /= cnt; midY /= cnt
                                            var tTxt = bl.id + " \u00B7 " + (isFinite(bl.angle) ? bl.angle.toFixed(0) : "?") + "\u00B0 " + (bl.dir === "down" ? "\u2193" : "\u2191")
                                            ctx.font = "bold 10px Consolas"
                                            var twR = ctx.measureText(tTxt).width + 12
                                            ctx.fillStyle = isSelR ? "#0284C7" : "rgba(30, 41, 59, 0.90)"
                                            ctx.strokeStyle = isSelR ? "#7DD3FC" : "#475569"; ctx.lineWidth = 1
                                            ctx.beginPath(); ctx.roundedRect(midX - twR / 2, midY - 10, twR, 20, 4, 4); ctx.fill(); ctx.stroke()
                                            lbls.push({ x: midX, y: midY, text: tTxt, color: "#FFFFFF", size: 10 })
                                        }
                                    }

                                    // Overall Width & Length Dimensions
                                    var topY = byR - 24
                                    ctx.strokeStyle = "#94A3B8"; ctx.lineWidth = 1.2
                                    ctx.beginPath(); ctx.moveTo(bxR, topY); ctx.lineTo(bxR + rw, topY); ctx.moveTo(bxR, topY - 5); ctx.lineTo(bxR, byR - 4); ctx.moveTo(bxR + rw, topY - 5); ctx.lineTo(bxR + rw, byR - 4); ctx.stroke()
                                    ctx.fillStyle = "#1E293B"; ctx.fillRect(bxR + rw / 2 - 44, topY - 10, 88, 20)
                                    lbls.push({ x: bxR + rw / 2, y: topY, text: "W " + studio.len(rf.width, 3), color: "#E2E8F0", size: 11 })

                                    lbls.push({ x: width / 2, y: byR + rh + 24, color: "#94A3B8", size: 11,
                                                text: "FLAT BLANK: " + studio.len(rf.width, 3) + " \u00D7 " + studio.len(rf.length, 3)
                                                    + "  \u00B7  " + rf.holes + " CUTOUTS  \u00B7  " + studio.bends.length + " BENDS" })
                                    textLabels = lbls
                                }
                            }
                        }

                        // Zoom Controls
                        Row {
                            anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 12; spacing: 4
                            Rectangle {
                                width: 28; height: 28; radius: 5; color: "#E61E293B"; border.color: "#475569"; border.width: 1
                                Text { anchors.centerIn: parent; renderType: Text.NativeRendering; text: "-"; color: "#F8FAFC"; font.bold: true; font.pixelSize: 14 }
                                MouseArea { anchors.fill: parent; onClicked: fullFlatCanvas.zoom = Math.max(0.6, fullFlatCanvas.zoom - 0.15) }
                            }
                            Rectangle {
                                width: 52; height: 28; radius: 5; color: "#E61E293B"; border.color: "#475569"; border.width: 1
                                Text { anchors.centerIn: parent; renderType: Text.NativeRendering; text: Math.round(fullFlatCanvas.zoom * 100) + "%"; color: "#CBD5E1"; font.family: "Consolas"; font.bold: true; font.pixelSize: 10 }
                                MouseArea { anchors.fill: parent; onClicked: fullFlatCanvas.zoom = 1.0 }
                            }
                            Rectangle {
                                width: 28; height: 28; radius: 5; color: "#E61E293B"; border.color: "#475569"; border.width: 1
                                Text { anchors.centerIn: parent; renderType: Text.NativeRendering; text: "+"; color: "#F8FAFC"; font.bold: true; font.pixelSize: 14 }
                                MouseArea { anchors.fill: parent; onClicked: fullFlatCanvas.zoom = Math.min(2.0, fullFlatCanvas.zoom + 0.15) }
                            }
                        }
                    }

                    // =============================================================
                    // MODE 2: REAL sheetMetalGraph 3D FOLDED PART VIEWER
                    // Uses production Rodrigues hinge-tree folding for ANY Fusion 360
                    // .bend geometry (4-sided boxes, perpendicular bends, holes/cutouts!)
                    // =============================================================
                    Item {
                        visible: studio.viewMode === 2
                        anchors.fill: parent

                        readonly property var foldedModel: !visible ? null : studio.buildFoldedModel(folded3DCanvas.stepFoldMode, studio.selectedStepIndex)

                        Canvas {
                            id: folded3DCanvas
                            property var textLabels: []
                            LabelLayer { labels: folded3DCanvas.textLabels }
                            anchors.fill: parent
                            property real yawDeg: -35
                            property real pitchDeg: 30
                            property real zoom: 1.0
                            property bool stepFoldMode: false // true = show folded only up to selectedStepIndex!
                            property var modelRef: parent.foldedModel
                            onYawDegChanged: requestPaint()
                            onPitchDegChanged: requestPaint()
                            onZoomChanged: requestPaint()
                            onStepFoldModeChanged: requestPaint()
                            onModelRefChanged: requestPaint()
                            onWidthChanged: requestPaint()
                            onHeightChanged: requestPaint()

                            onPaint: {
                                var ctx = getContext("2d")
                                ctx.reset()
                                if (!studio.hasFile) return

                                textLabels = []
                                // Studio radial backdrop
                                var grad = ctx.createRadialGradient(width / 2, height / 2, 20, width / 2, height / 2, width * 0.62)
                                grad.addColorStop(0, "#1E293B")
                                grad.addColorStop(1, "#0F172A")
                                ctx.fillStyle = grad
                                ctx.fillRect(0, 0, width, height)

                                var m = folded3DCanvas.modelRef
                                if (!m || !m.faces || m.faces.length === 0) return

                                var cy = Math.cos(yawDeg * Math.PI / 180), sy = Math.sin(yawDeg * Math.PI / 180)
                                var cp = Math.cos(pitchDeg * Math.PI / 180), sp = Math.sin(pitchDeg * Math.PI / 180)
                                var span = Math.max(m.size[0], m.size[1], m.size[2], 1e-4)
                                var sc = Math.min(width - 80, height - 110) * 0.80 / span * zoom

                                function view(v) {
                                    var x = v[0] - m.center[0], y = v[1] - m.center[1], z = v[2] - m.center[2]
                                    var x1 = cy * x - sy * y
                                    var y1 = sy * x + cy * y
                                    var sY = cp * z - sp * y1
                                    var depth = sp * z + cp * y1
                                    return [width / 2 + x1 * sc, height / 2 - sY * sc, depth]
                                }

                                var light = [0.35, -0.5, 0.8]
                                var drawn = []
                                for (var f = 0; f < m.faces.length; ++f) {
                                    var face = m.faces[f]
                                    var rings = [], depth = 0, n = 0
                                    for (var r = 0; r < face.rings.length; ++r) {
                                        var ring = []
                                        for (var i = 0; i < face.rings[r].length; ++i) {
                                            var p = view(face.rings[r][i])
                                            ring.push(p)
                                            if (r === 0) { depth += p[2]; ++n }
                                        }
                                        rings.push(ring)
                                    }
                                    // Robust face normal from Newell's method across outer loop
                                    var w = face.rings[0]
                                    var nx = 0, ny = 0, nz = 0
                                    for (var wi = 0; wi < w.length; ++wi) {
                                        var cur = w[wi], nxt = w[(wi + 1) % w.length]
                                        nx += (cur[1] - nxt[1]) * (cur[2] + nxt[2])
                                        ny += (cur[2] - nxt[2]) * (cur[0] + nxt[0])
                                        nz += (cur[0] - nxt[0]) * (cur[1] + nxt[1])
                                    }
                                    var nl = Math.hypot(nx, ny, nz) || 1
                                    var shade = Math.abs((nx * light[0] + ny * light[1] + nz * light[2]) / nl)
                                    drawn.push({ rings: rings, depth: n ? depth / n : 0, shade: shade, root: face.root, active: face.active })
                                }
                                drawn.sort(function(l, r) { return r.depth - l.depth })

                                for (var d = 0; d < drawn.length; ++d) {
                                    var item = drawn[d]
                                    ctx.beginPath()
                                    for (var rr = 0; rr < item.rings.length; ++rr) {
                                        var pts = item.rings[rr]
                                        if (!pts || pts.length < 3) continue
                                        ctx.moveTo(pts[0][0], pts[0][1])
                                        for (var k = 1; k < pts.length; ++k) ctx.lineTo(pts[k][0], pts[k][1])
                                        ctx.closePath()
                                    }
                                    var level = Math.round(78 + 122 * item.shade)
                                    if (item.active)
                                        ctx.fillStyle = Qt.rgba(level / 255 * 0.45, level / 255 * 0.78, level / 255 * 1.0, 0.94)
                                    else if (item.root)
                                        ctx.fillStyle = Qt.rgba(level / 255 * 0.56, level / 255 * 0.76, level / 255 * 0.94, 0.92)
                                    else
                                        ctx.fillStyle = Qt.rgba(level / 255 * 0.70, level / 255 * 0.78, level / 255 * 0.86, 0.92)
                                    ctx.fillRule = Qt.OddEvenFill
                                    ctx.fill()
                                    ctx.strokeStyle = item.active ? "#7DD3FC" : "#E2E8F0"
                                    ctx.lineWidth = item.active ? 1.8 : 1.1
                                    ctx.stroke()
                                }

                                // Highlight REAL active bend hinge edge in 3D space
                                if (m.activeHinges && m.activeHinges.length > 0) {
                                    var mx = 0, my = 0, mc = 0
                                    ctx.strokeStyle = "#38BDF8"
                                    ctx.lineWidth = 3.5
                                    for (var hi = 0; hi < m.activeHinges.length; ++hi) {
                                        var hp0 = view(m.activeHinges[hi][0])
                                        var hp1 = view(m.activeHinges[hi][1])
                                        ctx.beginPath(); ctx.moveTo(hp0[0], hp0[1]); ctx.lineTo(hp1[0], hp1[1]); ctx.stroke()
                                        mx += (hp0[0] + hp1[0]) * 0.5; my += (hp0[1] + hp1[1]) * 0.5; mc++
                                    }
                                    if (mc > 0) {
                                        mx /= mc; my /= mc
                                        var tagT = m.activeBendId + " ACTIVE"
                                        ctx.font = "bold 10px Consolas"
                                        var tw = ctx.measureText(tagT).width + 14
                                        ctx.fillStyle = "#0284C7"
                                        ctx.beginPath(); ctx.roundedRect(mx - tw / 2, my - 26, tw, 20, 4, 4); ctx.fill()
                                        textLabels = [{ x: mx, y: my - 16, text: tagT, color: "#FFFFFF", size: 10 }]
                                    }
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                property real lastX: 0
                                property real lastY: 0
                                cursorShape: Qt.OpenHandCursor
                                onPressed: function(mouse) { lastX = mouse.x; lastY = mouse.y }
                                onPositionChanged: function(mouse) {
                                    if (pressed) {
                                        folded3DCanvas.yawDeg += (mouse.x - lastX) * 0.55
                                        folded3DCanvas.pitchDeg = Math.max(-85, Math.min(85, folded3DCanvas.pitchDeg + (mouse.y - lastY) * 0.55))
                                        lastX = mouse.x; lastY = mouse.y
                                    }
                                }
                                onWheel: function(wheel) {
                                    folded3DCanvas.zoom = Math.max(0.4, Math.min(4.0, folded3DCanvas.zoom * (wheel.angleDelta.y > 0 ? 1.12 : 0.89)))
                                }
                            }
                        }

                        // Top 3D Controls Bar
                        Rectangle {
                            anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 10
                            height: 36; radius: 7; color: "#D90F172A"; border.color: "#334155"; border.width: 1
                            RowLayout {
                                anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10; spacing: 6
                                Text { renderType: Text.NativeRendering; text: qsTr("DRAG TO ORBIT \u00B7 WHEEL TO ZOOM"); color: "#94A3B8"; font.bold: true; font.pixelSize: 10 }
                                Item { Layout.fillWidth: true }
                                Repeater {
                                    model: [
                                        { lbl: "ISO", y: -35, p: 30 },
                                        { lbl: "SIDE", y: -90, p: 0 },
                                        { lbl: "TOP", y: 0, p: 84 }
                                    ]
                                    delegate: Rectangle {
                                        required property var modelData
                                        Layout.preferredHeight: 24; implicitWidth: 44; radius: 4; color: "#1E293B"; border.color: "#475569"; border.width: 1
                                        Text { anchors.centerIn: parent; renderType: Text.NativeRendering; text: modelData.lbl; color: "#E2E8F0"; font.bold: true; font.pixelSize: 10 }
                                        MouseArea { anchors.fill: parent; onClicked: { folded3DCanvas.yawDeg = modelData.y; folded3DCanvas.pitchDeg = modelData.p; folded3DCanvas.zoom = 1.0 } }
                                    }
                                }
                                Rectangle {
                                    objectName: "cad-studio-fold-step"
                                    Layout.preferredHeight: 24; implicitWidth: stfLbl.implicitWidth + 14; radius: 4
                                    color: folded3DCanvas.stepFoldMode ? "#2D83B2" : "#1E293B"; border.color: "#38BDF8"; border.width: 1
                                    Text { id: stfLbl; anchors.centerIn: parent; renderType: Text.NativeRendering; text: folded3DCanvas.stepFoldMode ? qsTr("FOLD: UP TO STEP") : qsTr("FOLD: FINISHED 100%"); color: "#FFFFFF"; font.bold: true; font.pixelSize: 10 }
                                    MouseArea { anchors.fill: parent; onClicked: folded3DCanvas.stepFoldMode = !folded3DCanvas.stepFoldMode }
                                }
                            }
                        }

                        // Bottom Folded Envelope Readout + Zoom Pills
                        Rectangle {
                            anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 10
                            height: 34; radius: 7; color: "#D90F172A"; border.color: "#334155"; border.width: 1
                            RowLayout {
                                anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 8; spacing: 8
                                readonly property var fm: parent.parent.foldedModel
                                Text {
                                    Layout.fillWidth: true
                                    renderType: Text.NativeRendering
                                    text: parent.fm
                                        ? ("FOLDED ENVELOPE: " + studio.len(parent.fm.size[0], 2) + " \u00D7 " + studio.len(parent.fm.size[1], 2) + " \u00D7 " + studio.len(parent.fm.size[2], 2) + "  \u00B7  " + parent.fm.panelCount + " PANELS  \u00B7  " + studio.bends.length + " BENDS")
                                        : qsTr("No sheetMetalGraph geometry")
                                    color: "#CBD5E1"
                                    font.family: "Consolas"
                                    font.bold: true
                                    font.pixelSize: 10
                                    elide: Text.ElideRight
                                }
                                Rectangle {
                                    Layout.preferredWidth: 24; Layout.preferredHeight: 22; radius: 4; color: "#1E293B"; border.color: "#475569"; border.width: 1
                                    Text { anchors.centerIn: parent; renderType: Text.NativeRendering; text: "-"; color: "#F8FAFC"; font.bold: true; font.pixelSize: 13 }
                                    MouseArea { anchors.fill: parent; onClicked: folded3DCanvas.zoom = Math.max(0.4, folded3DCanvas.zoom - 0.15) }
                                }
                                Rectangle {
                                    Layout.preferredWidth: 46; Layout.preferredHeight: 22; radius: 4; color: "#1E293B"; border.color: "#475569"; border.width: 1
                                    Text { anchors.centerIn: parent; renderType: Text.NativeRendering; text: Math.round(folded3DCanvas.zoom * 100) + "%"; color: "#CBD5E1"; font.family: "Consolas"; font.bold: true; font.pixelSize: 10 }
                                    MouseArea { anchors.fill: parent; onClicked: folded3DCanvas.zoom = 1.0 }
                                }
                                Rectangle {
                                    Layout.preferredWidth: 24; Layout.preferredHeight: 22; radius: 4; color: "#1E293B"; border.color: "#475569"; border.width: 1
                                    Text { anchors.centerIn: parent; renderType: Text.NativeRendering; text: "+"; color: "#F8FAFC"; font.bold: true; font.pixelSize: 13 }
                                    MouseArea { anchors.fill: parent; onClicked: folded3DCanvas.zoom = Math.min(3.0, folded3DCanvas.zoom + 0.15) }
                                }
                            }
                        }
                    }
                }

                // -----------------------------------------------------------------
                // RIGHT COLUMN (304px): Interactive Bend Sequence (Full Data + High Legibility)
                // -----------------------------------------------------------------
                Rectangle {
                    Layout.preferredWidth: 304
                    Layout.fillHeight: true
                    radius: 8
                    color: "#FFFFFF"
                    border.color: "#CBD5E1"
                    border.width: 1

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 9
                        spacing: 7

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 34
                                radius: 6
                                color: "#2D83B2"
                                objectName: "cad-studio-rerun"
                                readonly property bool active: studio.canRerun
                                opacity: active ? 1 : 0.5
                                Text { anchors.centerIn: parent; renderType: Text.NativeRendering; text: studio.planning ? qsTr("PLANNING...") : qsTr("\u26A1 RE-RUN PLANNER"); color: "#FFFFFF"; font.bold: true; font.pixelSize: 11 }
                                MouseArea { anchors.fill: parent; enabled: parent.active; onClicked: studio.appState.rerunCadUnfoldPlan() }
                            }
                            Rectangle {
                                Layout.preferredWidth: 82
                                Layout.preferredHeight: 34
                                radius: 6
                                color: "#F1F5F9"
                                border.color: "#CBD5E1"
                                border.width: 1
                                Text { anchors.centerIn: parent; renderType: Text.NativeRendering; text: "\u21BA RESET"; color: "#1E293B"; font.bold: true; font.pixelSize: 11 }
                                objectName: "cad-studio-restore"
                                opacity: studio.canRestore ? 1 : 0.5
                                MouseArea { anchors.fill: parent; enabled: studio.canRestore; onClicked: studio.restoreSuggested() }
                            }
                        }

                        Text {
                            renderType: Text.NativeRendering
                            text: qsTr("BEND SEQUENCE (DRAG TO REORDER)")
                            color: "#334155"
                            font.family: "Segoe UI"
                            font.bold: true
                            font.pixelSize: 11
                            font.letterSpacing: 0.4
                        }

                        Flickable {
                            id: rightSeqFlick
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            contentWidth: width
                            contentHeight: rightSeqCol.implicitHeight
                            interactive: studio.dragFrom < 0 && contentHeight > height
                            clip: true

                            Rectangle {
                                parent: rightSeqFlick
                                visible: rightSeqFlick.contentHeight > rightSeqFlick.height + 2
                                x: rightSeqFlick.width - 3
                                y: rightSeqFlick.visibleArea.yPosition * rightSeqFlick.height
                                width: 3
                                height: Math.max(24, rightSeqFlick.visibleArea.heightRatio * rightSeqFlick.height)
                                radius: 1.5
                                color: "#94A3B8"
                            }

                            ColumnLayout {
                                id: rightSeqCol
                                width: parent.width
                                spacing: 6

                                CadToolingRow {
                                    objectName: "cad-studio-tooling-initial"
                                    Layout.fillWidth: true
                                    compact: true
                                    metric: studio.metric
                                    info: studio.toolingBefore(0)
                                    onClicked: studio.openStack(0)
                                }

                                Repeater {
                                    model: studio.rows.length
                                    delegate: Rectangle {
                                        id: rCard
                                        objectName: "cad-studio-step-" + index
                                        required property int index
                                        readonly property var row: studio.rows[index] || null
                                        readonly property var change: studio.changeBefore(index)
                                        Layout.topMargin: change ? rCardTooling.implicitHeight + 6 : 0
                                        readonly property var bObj: studio.bends[index] || studio.emptyBend
                                        readonly property bool sel: studio.selectedStepIndex === index
                                        readonly property bool isDraggingMe: studio.dragFrom === index
                                        readonly property bool isDropTarget: studio.dragFrom >= 0 && studio.dragTo === index && studio.dragFrom !== index
                                        readonly property var sInfo: studio.stepStatus(index)
                                        Layout.fillWidth: true
                                        implicitHeight: rcInner.implicitHeight + 14
                                        radius: 7
                                        opacity: isDraggingMe ? 0.55 : 1.0
                                        color: sInfo.kind === "error" ? (sel ? "#FEF2F2" : "#FFF8F8") : (sel ? "#EBF5FF" : "#FFFFFF")
                                        border.color: isDraggingMe ? "#38BDF8" : (sInfo.kind === "error" ? "#EF4444" : (sel ? "#2D83B2" : "#CBD5E1"))
                                        border.width: (sel || isDraggingMe) ? 2 : 1

                                        CadToolingRow {
                                            id: rCardTooling
                                            objectName: "cad-tool-change-" + rCard.index
                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            anchors.bottom: parent.top
                                            anchors.bottomMargin: 6
                                            compact: true
                                            metric: studio.metric
                                            info: rCard.change ? studio.toolingBefore(rCard.index) : null
                                            onClicked: studio.openStack(rCard.index)
                                        }

                                        Rectangle {
                                            visible: rCard.isDropTarget
                                            anchors.left: parent.left; anchors.right: parent.right
                                            anchors.top: studio.dragFrom > rCard.index ? parent.top : undefined
                                            anchors.bottom: studio.dragFrom < rCard.index ? parent.bottom : undefined
                                            height: 4; radius: 2; color: "#2D83B2"; z: 10
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            preventStealing: true
                                            property real pressY: 0
                                            property bool startedDrag: false
                                            cursorShape: startedDrag ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                                            onPressed: function(mouse) {
                                                pressY = mouse.y
                                                startedDrag = false
                                                studio.selectStep(rCard.index)
                                            }
                                            onPositionChanged: function(mouse) {
                                                if (!pressed) return
                                                if (!startedDrag && Math.abs(mouse.y - pressY) > 6) {
                                                    startedDrag = true
                                                    studio.dragFrom = rCard.index
                                                    studio.dragTo = rCard.index
                                                }
                                                if (startedDrag) {
                                                    var ptInCol = mapToItem(rightSeqCol, mouse.x, mouse.y)
                                                    studio.dragTo = studio.slotAt(rightSeqCol, ptInCol.y)
                                                }
                                            }
                                            onReleased: {
                                                if (startedDrag) studio.finishDrag()
                                                startedDrag = false
                                            }
                                            onCanceled: {
                                                startedDrag = false
                                                studio.dragFrom = -1
                                                studio.dragTo = -1
                                            }
                                        }

                                        ColumnLayout {
                                            id: rcInner
                                            anchors.fill: parent
                                            anchors.margins: 7
                                            spacing: 5

                                            // Row 1: Grip + Step + Bend + Angle + Dir + Move Up/Down
                                            RowLayout {
                                                Layout.fillWidth: true
                                                spacing: 5
                                                Text { renderType: Text.NativeRendering; text: "\u22EE\u22EE"; color: "#64748B"; font.bold: true; font.pixelSize: 12 }
                                                Rectangle {
                                                    Layout.preferredWidth: 22; Layout.preferredHeight: 22; radius: 11
                                                    color: rCard.sInfo.kind === "error" ? "#DC2626" : (rCard.sel ? "#2D83B2" : "#1E293B")
                                                    Text { anchors.centerIn: parent; renderType: Text.NativeRendering; text: String(rCard.index + 1); color: "#FFFFFF"; font.bold: true; font.pixelSize: 11 }
                                                }
                                                Text { renderType: Text.NativeRendering; text: rCard.bObj.id + " \u00B7 " + rCard.bObj.angle.toFixed(1) + "\u00B0"; color: "#0F172A"; font.family: "Consolas"; font.bold: true; font.pixelSize: 12 }
                                                Rectangle {
                                                    Layout.preferredHeight: 18; implicitWidth: dirL.implicitWidth + 10; radius: 4
                                                    color: rCard.bObj.dir === "down" ? "#FEF3C7" : "#E0F2FE"
                                                    Text {
                                                        id: dirL; anchors.centerIn: parent; renderType: Text.NativeRendering
                                                        text: rCard.bObj.dir === "down" ? "\u2193 DN" : "\u2191 UP"
                                                        color: rCard.bObj.dir === "down" ? "#B45309" : "#0369A1"
                                                        font.bold: true; font.pixelSize: 10
                                                    }
                                                }
                                                Item { Layout.fillWidth: true }
                                                Rectangle {
                                                    Layout.preferredWidth: 24; Layout.preferredHeight: 22; radius: 4; color: "#F1F5F9"; border.color: "#CBD5E1"; border.width: 1
                                                    Text { anchors.centerIn: parent; renderType: Text.NativeRendering; text: "\u25B2"; color: "#1E293B"; font.pixelSize: 9 }
                                                    MouseArea { anchors.fill: parent; onClicked: { studio.selectStep(rCard.index); studio.moveStep(-1) } }
                                                }
                                                Rectangle {
                                                    Layout.preferredWidth: 24; Layout.preferredHeight: 22; radius: 4; color: "#F1F5F9"; border.color: "#CBD5E1"; border.width: 1
                                                    Text { anchors.centerIn: parent; renderType: Text.NativeRendering; text: "\u25BC"; color: "#1E293B"; font.pixelSize: 9 }
                                                    MouseArea { anchors.fill: parent; onClicked: { studio.selectStep(rCard.index); studio.moveStep(1) } }
                                                }
                                            }

                                            // Row 2: High-Legibility Width · Ton · V-Die · Punch Strip
                                            Rectangle {
                                                Layout.fillWidth: true
                                                Layout.preferredHeight: 24
                                                radius: 4
                                                color: "#F1F5F9"
                                                border.color: "#E2E8F0"
                                                border.width: 1
                                                RowLayout {
                                                    anchors.fill: parent
                                                    anchors.leftMargin: 7
                                                    anchors.rightMargin: 7
                                                    spacing: 6
                                                    Text { renderType: Text.NativeRendering; text: "W " + studio.len(studio.stepWidth(rCard.index), 1); color: "#0F172A"; font.family: "Consolas"; font.bold: true; font.pixelSize: 11 }
                                                    Text { renderType: Text.NativeRendering; text: "\u00B7"; color: "#94A3B8"; font.bold: true; font.pixelSize: 10 }
                                                    Text { renderType: Text.NativeRendering; text: studio.stepTonnage(rCard.index).toFixed(1) + " T"; color: "#0F172A"; font.family: "Consolas"; font.bold: true; font.pixelSize: 11 }
                                                    Text { renderType: Text.NativeRendering; text: "\u00B7"; color: "#94A3B8"; font.bold: true; font.pixelSize: 10 }
                                                    Text { renderType: Text.NativeRendering; text: studio.rowDie(rCard.row); color: "#0369A1"; font.family: "Consolas"; font.bold: true; font.pixelSize: 11 }
                                                    Text { renderType: Text.NativeRendering; text: "\u00B7"; color: "#94A3B8"; font.bold: true; font.pixelSize: 10 }
                                                    Text { renderType: Text.NativeRendering; text: studio.rowPunch(rCard.row); color: "#1E293B"; font.family: "Consolas"; font.bold: true; font.pixelSize: 11 }
                                                    Item { Layout.fillWidth: true }
                                                    Text {
                                                        renderType: Text.NativeRendering
                                                        text: rCard.sInfo.kind === "ok" ? "\u2713 OK" : "\u26A0"
                                                        color: rCard.sInfo.kind === "ok" ? "#15803D" : "#B91C1C"
                                                        font.bold: true; font.pixelSize: 10
                                                    }
                                                }
                                            }

                                            // Row 3: BG X, Editable BG R, Lock
                                            RowLayout {
                                                Layout.fillWidth: true
                                                spacing: 5
                                                Rectangle {
                                                    Layout.fillWidth: true; Layout.preferredHeight: 26; radius: 4; color: "#F8FAFC"; border.color: "#CBD5E1"; border.width: 1
                                                    Text { anchors.centerIn: parent; renderType: Text.NativeRendering; text: "X " + studio.len(studio.stepBackgaugeX(rCard.index), 2); color: "#0F172A"; font.family: "Consolas"; font.bold: true; font.pixelSize: 11 }
                                                }
                                                Rectangle {
                                                    Layout.fillWidth: true; Layout.preferredHeight: 26; radius: 4; color: "#F0F9FF"; border.color: "#2D83B2"; border.width: 1
                                                    Text { anchors.left: parent.left; anchors.leftMargin: 7; anchors.verticalCenter: parent.verticalCenter; renderType: Text.NativeRendering; text: "R"; color: "#0369A1"; font.family: "Consolas"; font.bold: true; font.pixelSize: 11 }
                                                    BgrInput { anchors.fill: parent; anchors.leftMargin: 12; font.pixelSize: 11; rowIndex: rCard.index }
                                                }
                                                Rectangle {
                                                    Layout.preferredWidth: 56; Layout.preferredHeight: 26; radius: 4
                                                    color: rCard.bObj.locked ? "#FEF3C7" : "#F1F5F9"
                                                    border.color: rCard.bObj.locked ? "#F59E0B" : "#CBD5E1"; border.width: 1
                                                    Text { anchors.centerIn: parent; renderType: Text.NativeRendering; text: rCard.bObj.locked ? "\uD83D\uDD12 ON" : "LOCK"; color: rCard.bObj.locked ? "#B45309" : "#334155"; font.bold: true; font.pixelSize: 10 }
                                                    MouseArea { anchors.fill: parent; onClicked: { studio.selectStep(rCard.index); studio.toggleLockSelected() } }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // Bottom Dark Metrics Card
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 48
                            radius: 6
                            color: "#1E232A"
                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                ColumnLayout {
                                    spacing: 0
                                    Text { renderType: Text.NativeRendering; text: "IR / OR"; color: "#CBD5E1"; font.bold: true; font.pixelSize: 10 }
                                    Text { renderType: Text.NativeRendering; text: studio.len(studio.insideRadius, 2) + " / " + studio.len(studio.outsideRadius, 2); color: "#FFFFFF"; font.family: "Consolas"; font.bold: true; font.pixelSize: 12 }
                                }
                                Item { Layout.fillWidth: true }
                                ColumnLayout {
                                    spacing: 0
                                    Text { Layout.alignment: Qt.AlignRight; renderType: Text.NativeRendering; text: "MAX TONNAGE"; color: "#CBD5E1"; font.bold: true; font.pixelSize: 10 }
                                    Text { Layout.alignment: Qt.AlignRight; renderType: Text.NativeRendering; text: studio.estTonnage.toFixed(1) + " T / 25.0 T"; color: studio.estTonnage > 25.0 ? "#F87171" : "#4ADE80"; font.family: "Consolas"; font.bold: true; font.pixelSize: 13 }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // OVERLAY 0: FULL-WIDTH SEGMENT STACK BLUEPRINT (scales cleanly to 44"+ / 60"!)
    // =========================================================================
    Rectangle {
        objectName: "cad-studio-stack-overlay"
        visible: studio.stackOpen && studio.bend !== null
        anchors.fill: parent
        z: 38
        color: "#A60F172A"
        MouseArea { anchors.fill: parent; onClicked: studio.stackOpen = false }

        Rectangle {
            anchors.centerIn: parent
            width: Math.min(parent.width - 36, 1040)
            height: Math.min(parent.height - 40, 480)
            radius: 10
            color: "#F1F5F9"
            border.color: "#94A3B8"
            border.width: 1
            clip: true
            MouseArea { anchors.fill: parent }

            ColumnLayout {
                anchors.fill: parent
                spacing: 0

                // Dark Precision Header
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 50
                    color: "#1E232A"
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 16
                        anchors.rightMargin: 14
                        spacing: 10
                        Rectangle {
                            Layout.preferredWidth: 28; Layout.preferredHeight: 28; radius: 6; color: "#2D83B2"
                            Text { anchors.centerIn: parent; renderType: Text.NativeRendering; text: "\u25A5"; color: "#FFFFFF"; font.bold: true; font.pixelSize: 15 }
                        }
                        Text {
                            renderType: Text.NativeRendering
                            text: qsTr("SEGMENT STACK LAYOUT \u00B7 STATION S%1").arg(studio.station)
                            color: "#FFFFFF"; font.family: "Segoe UI"; font.bold: true; font.pixelSize: 14
                        }
                        Rectangle {
                            Layout.preferredHeight: 22; implicitWidth: stkCovBadge.implicitWidth + 14; radius: 4
                            color: studio.punchStackCoversSelected ? "#14532D" : "#7F1D1D"
                            border.color: studio.punchStackCoversSelected ? "#22C55E" : "#EF4444"; border.width: 1
                            Text {
                                id: stkCovBadge; anchors.centerIn: parent; renderType: Text.NativeRendering
                                text: studio.stackVerdict
                                color: "#FFFFFF"; font.family: "Consolas"; font.bold: true; font.pixelSize: 10
                            }
                        }
                        Item { Layout.fillWidth: true }
                        Rectangle {
                            Layout.preferredHeight: 32; implicitWidth: clsStkLbl.implicitWidth + 20; radius: 6
                            color: "#2A313C"; border.color: "#475569"; border.width: 1
                            Text { id: clsStkLbl; anchors.centerIn: parent; renderType: Text.NativeRendering; text: "\u2715  CLOSE"; color: "#F8FAFC"; font.bold: true; font.pixelSize: 11 }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: studio.stackOpen = false }
                        }
                    }
                }

                // Full-Scale Proportional Blueprint Canvas
                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.margins: 14
                    radius: 8
                    color: "#FFFFFF"
                    border.color: "#CBD5E1"
                    border.width: 1

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 14
                        spacing: 12

                        // Tooling Names Strip
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 16
                            Text {
                                renderType: Text.NativeRendering
                                text: "PUNCH: " + studio.punchName + (studio.punchShort ? " \u00B7 " + qsTr("INVENTORY SHORT") : "")
                                color: "#0F172A"; font.bold: true; font.pixelSize: 12
                            }
                            Text {
                                renderType: Text.NativeRendering
                                text: "DIE: " + studio.dieName + (studio.dieShort ? " \u00B7 " + qsTr("INVENTORY SHORT") : "")
                                color: "#0369A1"; font.bold: true; font.pixelSize: 12
                            }
                            Item { Layout.fillWidth: true }
                            Text {
                                renderType: Text.NativeRendering
                                text: "LEFT-TO-RIGHT, OPERATOR VIEW"
                                color: "#64748B"; font.bold: true; font.pixelSize: 10
                            }
                        }

                        // Scaled Ruler + Punch Segments + Bend Width Overlay + Die Segments
                        Canvas {
                            id: fullStackCanvas
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            property var punchData: studio.punchStack
                            property var dieData: studio.dieStack
                            property bool metric: studio.metric
                            property var textLabels: []
                            onPunchDataChanged: requestPaint()
                            onDieDataChanged: requestPaint()
                            onMetricChanged: requestPaint()
                            onWidthChanged: requestPaint()
                            onHeightChanged: requestPaint()
                            LabelLayer { labels: fullStackCanvas.textLabels }

                            // Real table positions: CL is the table centre, not the bend centre.
                            onPaint: {
                                var ctx = getContext("2d")
                                ctx.reset()
                                var lbls = []
                                textLabels = []
                                var pS = punchData, dS = dieData
                                var bendW = pS.required
                                var lo = Math.min(pS.lo, dS.lo), hi = Math.max(pS.hi, dS.hi)
                                var maxSpan = Math.max(12.0, hi - lo) * 1.06
                                var padL = 62, padR = 24
                                var trackW = Math.max(100, width - padL - padR)
                                var pxPerIn = trackW / maxSpan
                                var viewCenter = (lo + hi) / 2
                                function px(x) { return padL + trackW * 0.5 + (x - viewCenter) * pxPerIn }

                                // 1. Top Ruler
                                var rulerY = 26
                                ctx.strokeStyle = "#CBD5E1"; ctx.lineWidth = 1
                                ctx.beginPath(); ctx.moveTo(padL, rulerY); ctx.lineTo(padL + trackW, rulerY); ctx.stroke()
                                var stepTick = maxSpan > 36 ? 6 : (maxSpan > 18 ? 4 : 2)
                                var first = Math.ceil((viewCenter - maxSpan / 2) / stepTick) * stepTick
                                for (var t = first; t <= viewCenter + maxSpan / 2; t += stepTick) {
                                    ctx.beginPath(); ctx.moveTo(px(t), rulerY - 5); ctx.lineTo(px(t), rulerY + 5); ctx.stroke()
                                    lbls.push({ x: px(t), y: rulerY - 13, color: "#64748B", size: 10,
                                                text: t === 0 ? "CL" : (t > 0 ? "+" : "") + studio.pieceLen(t) })
                                }

                                var bPix = bendW * pxPerIn
                                var bX0 = px(pS.center - bendW / 2)
                                var pY = 48, segH = 48, bY = 110, bH = 26, dY = 148
                                var covered = studio.punchStackCoversSelected
                                var partStroke = covered ? "#F59E0B" : "#DC2626"

                                // 1b. Vertical Dashed Part-Boundary Projection Lines (Ruler -> Punch -> Die)
                                ctx.save()
                                ctx.setLineDash([5, 4])
                                ctx.strokeStyle = covered ? "rgba(245, 158, 11, 0.55)" : "rgba(220, 38, 38, 0.65)"
                                ctx.lineWidth = 1.5
                                ctx.beginPath()
                                ctx.moveTo(bX0, rulerY + 6); ctx.lineTo(bX0, dY + segH + 10)
                                ctx.moveTo(bX0 + bPix, rulerY + 6); ctx.lineTo(bX0 + bPix, dY + segH + 10)
                                ctx.stroke()
                                ctx.restore()

                                // 2. Punch and die segments, gaps and part contact envelope
                                function drawStack(data, y, title, even, odd, edge, ink, sub, ok) {
                                    ctx.fillStyle = ok ? "rgba(245, 158, 11, 0.10)" : "rgba(220, 38, 38, 0.14)"
                                    ctx.beginPath(); ctx.roundedRect(bX0, y - 4, bPix, segH + 8, 5, 5); ctx.fill()
                                    lbls.push({ x: 26, y: y + segH / 2, text: title, color: "#334155", size: 11 })
                                    for (var i = 0; i < data.pieces.length; ++i) {
                                        var piece = data.pieces[i]
                                        var sw = piece.w * pxPerIn, sx = px(piece.x)
                                        ctx.globalAlpha = piece.active ? 1 : 0.45
                                        ctx.fillStyle = i % 2 === 0 ? even : odd
                                        ctx.strokeStyle = edge; ctx.lineWidth = 1.5
                                        ctx.beginPath(); ctx.roundedRect(sx + 1, y, Math.max(4, sw - 2), segH, 4, 4); ctx.fill(); ctx.stroke()
                                        ctx.globalAlpha = 1
                                        if (sw >= 34) {
                                            lbls.push({ x: sx + sw / 2, y: y + segH / 2 - 7, text: studio.pieceLen(piece.w), color: ink, size: 12 })
                                            lbls.push({ x: sx + sw / 2, y: y + segH / 2 + 10, text: "#" + (i + 1), color: sub, size: 9 })
                                        }
                                    }
                                    for (var g = 0; g < data.gaps.length; ++g) {
                                        var gx = px(data.gaps[g].x), gw = data.gaps[g].w * pxPerIn
                                        ctx.strokeStyle = "#DC2626"; ctx.lineWidth = 1
                                        ctx.beginPath(); ctx.moveTo(gx, y + segH / 2); ctx.lineTo(gx + gw, y + segH / 2); ctx.stroke()
                                        lbls.push({ x: gx + gw / 2, y: y + segH / 2 - 9, text: "GAP " + studio.len(data.gaps[g].w, 2), color: "#B91C1C", size: 9 })
                                    }
                                    ctx.strokeStyle = ok ? "#F59E0B" : "#DC2626"; ctx.lineWidth = 2.5
                                    ctx.beginPath(); ctx.roundedRect(bX0, y - 4, bPix, segH + 8, 5, 5); ctx.stroke()
                                }
                                drawStack(pS, pY, "PUNCH", "#475569", "#3B526B", "#0F172A", "#FFFFFF", "#CBD5E1", covered)

                                // 3. Active bend width band
                                ctx.fillStyle = covered ? "rgba(245, 158, 11, 0.16)" : "rgba(239, 68, 68, 0.16)"
                                ctx.strokeStyle = partStroke; ctx.lineWidth = 2
                                ctx.beginPath(); ctx.roundedRect(bX0, bY, bPix, bH, 4, 4); ctx.fill(); ctx.stroke()
                                lbls.push({ x: px(pS.center), y: bY + bH / 2, color: covered ? "#B45309" : "#B91C1C", size: 11,
                                            text: "PART BEND WIDTH: " + studio.len(bendW, 3) })

                                drawStack(dS, dY, "DIE", "#B4A38A", "#C5B59C", "#786956", "#1E293B", "#475569",
                                          dS.total + 0.01 >= dS.required)
                                textLabels = lbls
                            }
                        }

                        // Left-to-Right Explicit Piece Order Strip (makes even 0.5"/1" end segments 100% explicit!)
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            Text { renderType: Text.NativeRendering; text: "ORDER (L\u2192R):"; color: "#475569"; font.bold: true; font.pixelSize: 10 }
                            Flow {
                                Layout.fillWidth: true
                                spacing: 4
                                Repeater {
                                    model: studio.currentPunchStack
                                    delegate: Rectangle {
                                        required property int index
                                        required property var modelData
                                        height: 22
                                        width: ordChipTxt.implicitWidth + 12
                                        radius: 4
                                        color: "#F1F5F9"
                                        border.color: "#CBD5E1"
                                        border.width: 1
                                        Text {
                                            id: ordChipTxt
                                            anchors.centerIn: parent
                                            renderType: Text.NativeRendering
                                            text: "#" + (parent.index + 1) + " " + studio.pieceLen(parent.modelData)
                                            color: "#0F172A"
                                            font.family: "Consolas"
                                            font.bold: true
                                            font.pixelSize: 10
                                        }
                                    }
                                }
                            }
                        }

                        // Bill of Materials Footer Strip
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 54
                            radius: 6
                            color: "#F8FAFC"
                            border.color: "#CBD5E1"
                            border.width: 1
                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 14
                                anchors.rightMargin: 14
                                spacing: 20
                                ColumnLayout {
                                    spacing: 1
                                    Text { renderType: Text.NativeRendering; text: "PUNCH BOM (" + studio.currentPunchStack.length + " PCS)"; color: "#64748B"; font.bold: true; font.pixelSize: 10 }
                                    Text { renderType: Text.NativeRendering; text: studio.stackSummaryBom(studio.currentPunchStack) + "  =  " + studio.len(studio.punchStackTotalIn, 2); color: "#0F172A"; font.family: "Consolas"; font.bold: true; font.pixelSize: 12 }
                                }
                                Rectangle { Layout.preferredWidth: 1; Layout.fillHeight: true; Layout.topMargin: 10; Layout.bottomMargin: 10; color: "#E2E8F0" }
                                ColumnLayout {
                                    spacing: 1
                                    Text { renderType: Text.NativeRendering; text: "DIE BOM (" + studio.currentDieStack.length + " PCS)"; color: "#64748B"; font.bold: true; font.pixelSize: 10 }
                                    Text { renderType: Text.NativeRendering; text: studio.stackSummaryBom(studio.currentDieStack) + "  =  " + studio.len(studio.dieStackTotalIn, 2); color: "#0F172A"; font.family: "Consolas"; font.bold: true; font.pixelSize: 12 }
                                }
                                Item { Layout.fillWidth: true }
                                ColumnLayout {
                                    spacing: 1
                                    Text { Layout.alignment: Qt.AlignRight; renderType: Text.NativeRendering; text: "CLEARANCE MARGIN"; color: "#64748B"; font.bold: true; font.pixelSize: 10 }
                                    Text {
                                        Layout.alignment: Qt.AlignRight
                                        renderType: Text.NativeRendering
                                        readonly property real diff: studio.punchStackTotalIn - studio.stepWidth(studio.selectedStepIndex)
                                        text: (diff >= 0 ? "+" : "") + studio.len(diff, 2)
                                        color: diff >= 0 ? "#15803D" : "#B91C1C"
                                        font.family: "Consolas"; font.bold: true; font.pixelSize: 13
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    component SmallToolbarBtn: Rectangle {
        id: tb
        property string label: ""
        property bool accent: false
        property bool active: true
        opacity: active ? 1 : 0.45
        signal clicked()
        Layout.preferredHeight: 28
        implicitWidth: tbLbl.implicitWidth + 16
        radius: 5
        color: tbMouse.pressed ? "#CBD5E1" : (accent ? "#E0F2FE" : "#F1F5F9")
        border.color: accent ? "#2D83B2" : "#CBD5E1"
        border.width: 1
        Text {
            id: tbLbl
            anchors.centerIn: parent
            renderType: Text.NativeRendering
            text: tb.label
            color: tb.accent ? "#0369A1" : "#1E293B"
            font.family: "Segoe UI"
            font.bold: true
            font.pixelSize: 10
        }
        MouseArea { id: tbMouse; anchors.fill: parent; enabled: tb.active; cursorShape: Qt.PointingHandCursor; onClicked: tb.clicked() }
    }
}
