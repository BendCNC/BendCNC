import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Dialogs
import QtQuick.Layouts
import "views/panels" as Panels

Rectangle {
    id: root
    objectName: "manual-mode-view cad-import-view"
    property var appState: null
    property alias draggedBendIndex: layout.dragFrom
    property alias draggedBendTargetIndex: layout.dragTo
    property int selectedBendIndex: -1
    onSelectedBendIndexChanged: if (appState) appState.cadSelectedBendIndex = selectedBendIndex

    readonly property color red: "#A82011"
    readonly property color green: "#59A60C"
    readonly property color teal: "#1B7A5A"
    readonly property color charcoal: "#334155"
    readonly property color ink: "#0F172A"
    readonly property color white: "#FFFFFF"
    readonly property color cadWarning: "#F5A623"
    color: "#E5E7EB"

    DataStore { id: dataStore }

    onAppStateChanged: {
        if (appState && appState.cadBends && appState.cadBends.length > 0 && selectedBendIndex < 0)
            selectedBendIndex = 0
    }

    Connections {
        target: root.appState
        function onCadSelectedBendIndexChanged() {
            root.selectedBendIndex = root.appState.cadSelectedBendIndex
        }
        function onCadBendsChanged() {
            if (!root.appState || !root.appState.cadBends || root.appState.cadBends.length === 0)
                root.selectedBendIndex = -1
            else
                root.selectedBendIndex = Math.max(0, Math.min(root.selectedBendIndex,
                                                               root.appState.cadBends.length - 1))
        }
    }

    function selectedBend() {
        if (!appState || !appState.cadBends || selectedBendIndex < 0 || selectedBendIndex >= appState.cadBends.length)
            return null
        return appState.cadBends[selectedBendIndex]
    }

    function moveSelected(offset) {
        if (!appState || !appState.cadBends || selectedBendIndex < 0)
            return
        var destination = selectedBendIndex + offset
        if (destination < 0 || destination >= appState.cadBends.length)
            return
        var from = selectedBendIndex
        selectedBendIndex = destination
        if (!appState.moveCadBend(from, destination))
            selectedBendIndex = from
    }

    property string importCurrentDirectory: ""
    property var importEntries: []

    function refreshImportEntries(path) {
        if (typeof fileIo === "undefined" || !fileIo)
            return
        var target = String(path || "")
        if (target.length === 0)
            target = fileIo.importDirectory()
        importCurrentDirectory = target
        importEntries = fileIo.directoryEntries(importCurrentDirectory)
        var root0 = fileIo.importDirectory()
        importRootFolders = (fileIo.directoryEntries(root0) || []).filter(function(e) { return e.directory })
            .sort(function(a, b) { return String(a.name).localeCompare(String(b.name), undefined, { numeric: true, sensitivity: "base" }) })
        importMessage = ""
    }

    property var importRootFolders: []
    property string importFilter: ""
    // Sort column (name/date/size/type) + direction; folders always first.
    property string importSortKey: "date"
    property bool importSortDesc: true
    function setImportSort(key) {
        if (importSortKey === key)
            importSortDesc = !importSortDesc
        else {
            importSortKey = key
            importSortDesc = key === "date" || key === "size"
        }
    }
    function importSortArrow(key) {
        return importSortKey === key ? (importSortDesc ? " ▼" : " ▲") : ""
    }
    function importExt(entry) {
        return entry.directory ? "" : String(entry.name).split(".").pop().toUpperCase()
    }
    function importRelativeDate(ms) {
        if (!ms)
            return ""
        var d = new Date(ms), now = new Date()
        var day0 = new Date(now.getFullYear(), now.getMonth(), now.getDate()).getTime()
        if (ms >= day0)
            return qsTr("Today ") + Qt.formatDateTime(d, "hh:mm")
        if (ms >= day0 - 86400000)
            return qsTr("Yesterday ") + Qt.formatDateTime(d, "hh:mm")
        return Qt.formatDateTime(d, "yyyy-MM-dd hh:mm")
    }
    function importSizeText(size) {
        size = size || 0
        return size >= 1048576 ? (size / 1048576).toFixed(1) + " MB" : (size / 1024).toFixed(1) + " KB"
    }
    property string importMessage: ""
    property bool importMessageError: false
    readonly property bool importCanOrganize: importCurrentDirectory.length > 0
        && importCurrentDirectory !== "assets/bcbends"
        && importCurrentDirectory.indexOf("assets/") !== 0
    readonly property var importVisibleEntries: {
        var query = importFilter.trim().toLowerCase()
        var list = (importEntries || []).filter(function(e) {
            return query.length === 0 || String(e.name).toLowerCase().indexOf(query) >= 0
        })
        var key = importSortKey, dir = importSortDesc ? -1 : 1
        var byName = function(a, b) {
            return String(a.name).localeCompare(String(b.name), undefined, { numeric: true, sensitivity: "base" })
        }
        list.sort(function(a, b) {
            if (a.directory !== b.directory)
                return a.directory ? -1 : 1
            var c = 0
            if (key === "date")
                c = (a.modified || 0) - (b.modified || 0)
            else if (key === "size")
                c = a.directory ? (a.count || 0) - (b.count || 0) : (a.size || 0) - (b.size || 0)
            else if (key === "type")
                c = importExt(a).localeCompare(importExt(b))
            if (c === 0)
                c = byName(a, b)
            return c * dir
        })
        return list
    }

    function importBreadcrumbs() {
        var path = String(importCurrentDirectory || "").replace(/\\/g, "/")
        var parts = path.split("/")
        var crumbs = []
        var acc = ""
        for (var i = 0; i < parts.length; i++) {
            if (parts[i].length === 0 && i > 0)
                continue
            acc = i === 0 ? (parts[0].length === 0 ? "/" : parts[0]) : (acc.endsWith("/") ? acc + parts[i] : acc + "/" + parts[i])
            crumbs.push({ name: parts[i].length === 0 ? "/" : parts[i], path: acc })
        }
        return crumbs
    }

    function importEntryDetail(entry) {
        if (entry.directory)
            return (entry.count || 0) + qsTr(" CAD files")
        var size = entry.size || 0
        var sizeText = size >= 1048576 ? (size / 1048576).toFixed(1) + " MB" : (size / 1024).toFixed(1) + " KB"
        var date = entry.modified ? Qt.formatDateTime(new Date(entry.modified), "yyyy-MM-dd hh:mm") : ""
        var ext = String(entry.name).split(".").pop().toUpperCase()
        return ext + "  ·  " + sizeText + (date.length ? "  ·  " + date : "")
    }

    function setImportMessage(text, error) {
        importMessage = text
        importMessageError = !!error
    }

    function openImportNameDialog(mode, entry) {
        importNameDialog.mode = mode
        importNameDialog.entry = entry
        importNameField.text = mode === "rename" && entry ? entry.name : ""
        importNameDialog.open()
    }

    function commitImportNameDialog() {
        var name = importNameField.text.trim()
        var ok = false
        if (importNameDialog.mode === "mkdir")
            ok = fileIo.makeDirectory(importCurrentDirectory, name)
        else if (importNameDialog.entry)
            ok = fileIo.renameEntry(importNameDialog.entry.path, name)
        if (!ok) {
            setImportMessage(qsTr("Invalid or existing name: ") + name, true)
            return
        }
        setImportMessage((importNameDialog.mode === "mkdir" ? qsTr("Folder created: ") : qsTr("Renamed to: ")) + name, false)
        importNameDialog.close()
        refreshImportEntries(importCurrentDirectory)
    }

    function openImportDeleteDialog(entry) {
        importDeleteDialog.entry = entry
        importDeleteDialog.open()
    }

    function commitImportDelete() {
        var entry = importDeleteDialog.entry
        importDeleteDialog.close()
        if (!entry)
            return
        if (fileIo.deleteEntry(entry.path))
            setImportMessage(qsTr("Deleted ") + entry.name, false)
        else
            setImportMessage(qsTr("Cannot delete ") + entry.name
                             + (entry.directory ? qsTr(" (folder not empty?)") : ""), true)
        refreshImportEntries(importCurrentDirectory)
    }

    function openImportMoveDialog(entry) {
        var targets = []
        var parentDir = fileIo.parentDirectory(importCurrentDirectory)
        if (parentDir && parentDir !== importCurrentDirectory)
            targets.push({ label: qsTr("▲ Parent folder"), path: parentDir })
        for (var i = 0; i < importEntries.length; i++) {
            var e = importEntries[i]
            if (e.directory && e.path !== entry.path)
                targets.push({ label: "📁 " + e.name, path: e.path })
        }
        importMoveDialog.entry = entry
        importMoveDialog.targets = targets
        importMoveDialog.open()
    }

    function commitImportMove(targetPath) {
        var entry = importMoveDialog.entry
        importMoveDialog.close()
        if (!entry)
            return
        if (fileIo.moveEntry(entry.path, targetPath))
            setImportMessage(qsTr("Moved ") + entry.name, false)
        else
            setImportMessage(qsTr("Cannot move ") + entry.name + qsTr(" (name exists?)"), true)
        refreshImportEntries(importCurrentDirectory)
    }

    component PickerButton: Rectangle {
        id: pickerButton
        property string label: ""
        property bool checked: false
        property color base: "#FFFFFF"
        property color hot: "#2D83B2"
        readonly property bool plain: Qt.colorEqual(base, "#FFFFFF")
        signal clicked()
        Layout.preferredWidth: 90
        Layout.preferredHeight: 34
        radius: 6
        color: checked ? hot : (plain ? (pickerMouse.containsMouse ? "#F0F9FF" : base)
                                      : (pickerMouse.containsMouse ? Qt.lighter(base, 1.3) : base))
        border.color: checked ? hot : "#CBD5E1"
        border.width: plain ? 1 : 0
        Text {
            anchors.centerIn: parent
            text: pickerButton.label
            color: pickerButton.plain && !pickerButton.checked ? "#334155" : "#FFFFFF"
            font.pixelSize: 12
            font.bold: true
        }
        MouseArea {
            id: pickerMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: pickerButton.clicked()
        }
    }

    function openToolingOptions() { toolingOptionsPopup.open() }

    function openImportPicker() {
        if (typeof fileIo !== "undefined" && fileIo && typeof fileIo.directoryEntries === "function") {
            if (importCurrentDirectory.length === 0) {
                if (fileIo.exists("assets/bcbends"))
                    importCurrentDirectory = "assets/bcbends"
                else
                    importCurrentDirectory = fileIo.importDirectory()
            }
            refreshImportEntries(importCurrentDirectory)
            cadImportPicker.open()
        } else {
            cadFileDialog.open()
        }
    }

    FileDialog {
        id: cadFileDialog
        title: "Select Fusion 360 bend file"
        nameFilters: ["BendCNC CAD files (*.bend *.bcbend)", "JSON files (*.json)", "All files (*)"]
        onAccepted: if (root.appState) root.appState.cadLoadFile(selectedFile, dataStore.punches, dataStore.dies, dataStore.materials, dataStore.userSettings)
    }

    // Planner tooling alternatives ranked by how closely they reproduce the CAD
    // sheet-metal rule radius; selecting one re-applies its collision-checked plan
    // (table + LIVE 3D preview) and stores it in the .bend.
    CadGeometryModal {
        id: cadGeometryModal
        cadJson: root.appState ? root.appState.cadLoadedJson : null
    }

    Popup {
        id: toolingOptionsPopup
        objectName: "cad-tooling-options-popup"
        parent: Overlay.overlay
        anchors.centerIn: parent
        width: Math.min(980, root.width - 40)
        height: Math.min(470, root.height - 40)
        modal: true
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
        readonly property var selection: root.appState && root.appState.cadUnfoldPlan
                                         ? root.appState.cadUnfoldPlan.toolingSelection : null
        background: Rectangle { color: "#1E293B"; radius: 8; border.color: "#475569"; border.width: 1 }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 8
            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: "TOOLING OPTIONS"
                    color: white; font.pixelSize: 15; font.bold: true
                }
                Text {
                    readonly property var s: toolingOptionsPopup.selection
                    text: s ? ("Design R " + Number(s.designInsideRadiusMm).toFixed(2) + " mm (±"
                               + Number(s.radiusToleranceMm).toFixed(2) + ")  t " + Number(s.thicknessMm).toFixed(2)
                               + " mm  min angle " + Number(s.includedAngleDegrees).toFixed(0) + "°  "
                               + s.viableCandidateCount + "/" + s.candidateCount + " pairs match design") : ""
                    color: "#CBD5E1"; font.pixelSize: 11
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                }
                SequenceButton { label: "CLOSE"; onClicked: toolingOptionsPopup.close() }
            }
            Text {
                visible: !!(toolingOptionsPopup.selection && toolingOptionsPopup.selection.preferred
                            && !toolingOptionsPopup.selection.preferred.matchesDesign)
                text: visible ? "Material preference does not match the design: "
                                + toolingOptionsPopup.selection.preferred.reasons.join(", ") : ""
                color: cadWarning; font.pixelSize: 11
                Layout.fillWidth: true; wrapMode: Text.WordWrap
            }
            ListView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                orientation: ListView.Horizontal
                spacing: 10
                clip: true
                model: root.appState ? root.appState.cadToolingOptions : []
                delegate: Rectangle {
                    id: optionCard
                    required property var modelData
                    readonly property var meta: modelData.meta
                    readonly property var selection: toolingOptionsPopup.selection
                    width: 300
                    height: ListView.view.height
                    radius: 6
                    color: modelData.active ? "#0F3B2E" : "#273449"
                    border.color: modelData.active ? green : "#475569"
                    border.width: modelData.active ? 2 : 1

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 4
                        RowLayout {
                            spacing: 4
                            Repeater {
                                model: {
                                    var tags = []
                                    if (optionCard.meta.flangeGauge)
                                        return [[optionCard.meta.flangeGaugeApplied ? "FINGERS WIDEST" : "FINGERS ON FLANGE", "#7C3AED"]]
                                    if (optionCard.modelData.active) tags.push(["ACTIVE", green])
                                    if (optionCard.meta.preferred) tags.push(["PREFERRED", "#0284C7"])
                                    var options = root.appState ? root.appState.cadToolingOptions : []
                                    var closest = true
                                    for (var i = 0; i < options.length; i++)
                                        if (!options[i].meta.flangeGauge
                                                && Math.abs(options[i].meta.radiusErrorMm) < Math.abs(optionCard.meta.radiusErrorMm))
                                            closest = false
                                    if (closest) tags.push(["CLOSEST R", teal])
                                    if (!optionCard.meta.clear) tags.push(["NOT VIABLE", red])
                                    return tags
                                }
                                delegate: Rectangle {
                                    required property var modelData
                                    width: tagText.implicitWidth + 10; height: 16; radius: 3; color: modelData[1]
                                    Text { id: tagText; anchors.centerIn: parent; text: parent.modelData[0]
                                           color: white; font.pixelSize: 11; font.bold: true }
                                }
                            }
                        }
                        Text { text: optionCard.meta.dieName; color: white; font.pixelSize: 12; font.bold: true
                               Layout.fillWidth: true; elide: Text.ElideRight }
                        Text { text: optionCard.meta.punchName; color: "#CBD5E1"; font.pixelSize: 11
                               Layout.fillWidth: true; elide: Text.ElideRight }
                        Canvas {
                            id: sectionCanvas
                            Layout.fillWidth: true
                            Layout.preferredHeight: 120
                            onPaint: {
                                var ctx = getContext("2d")
                                ctx.reset()
                                ctx.fillStyle = "#111827"; ctx.fillRect(0, 0, width, height)
                                var v = Number(optionCard.meta.openingMm), r = Number(optionCard.meta.predictedInsideRadiusMm)
                                var t = Number(optionCard.selection ? optionCard.selection.thicknessMm : 1)
                                var design = Number(optionCard.selection ? optionCard.selection.designInsideRadiusMm : r)
                                if (!(v > 0)) return
                                var s = width / (v * 2.2), cx = width / 2, top = height * 0.55
                                var dieHalf = Math.tan(Math.max(15, Number(optionCard.meta.dieAngleDegrees || 30)) * Math.PI / 360)
                                var depth = (v / 2) / Math.max(0.2, dieHalf)
                                // Die V and shoulders
                                ctx.fillStyle = "#64748B"; ctx.beginPath()
                                ctx.moveTo(cx - v * 1.05 * s, top); ctx.lineTo(cx - v / 2 * s, top)
                                ctx.lineTo(cx, top + Math.min(depth * s, height - top - 4))
                                ctx.lineTo(cx + v / 2 * s, top); ctx.lineTo(cx + v * 1.05 * s, top)
                                ctx.lineTo(cx + v * 1.05 * s, height); ctx.lineTo(cx - v * 1.05 * s, height)
                                ctx.closePath(); ctx.fill()
                                // Sheet in air bend with predicted inside radius
                                var sag = Math.min((r + t) * s * 1.2, height * 0.25)
                                ctx.strokeStyle = "#F59E0B"; ctx.lineWidth = Math.max(2, t * s)
                                ctx.beginPath(); ctx.moveTo(cx - v * 1.0 * s, top - t * s / 2 - sag * 0.15)
                                ctx.quadraticCurveTo(cx, top + sag, cx + v * 1.0 * s, top - t * s / 2 - sag * 0.15); ctx.stroke()
                                // Punch tip
                                ctx.fillStyle = "#94A3B8"; ctx.beginPath()
                                var tipY = top + sag - t * s * 1.1
                                ctx.moveTo(cx - v * 0.35 * s, 0); ctx.lineTo(cx, tipY); ctx.lineTo(cx + v * 0.35 * s, 0)
                                ctx.closePath(); ctx.fill()
                                ctx.fillStyle = white; ctx.font = "11px sans-serif"
                                ctx.fillText("V " + v.toFixed(1) + " mm", 4, height - 6)
                                ctx.fillText("Ri " + r.toFixed(2) + " / design " + design.toFixed(2), 4, 12)
                            }
                            Component.onCompleted: requestPaint()
                            onWidthChanged: requestPaint()
                        }
                        ColumnLayout {
                            spacing: 1
                            Layout.fillWidth: true
                            Repeater {
                                model: [
                                    ["Predicted Ri", Number(optionCard.meta.predictedInsideRadiusMm).toFixed(2) + " mm ("
                                     + (optionCard.meta.radiusErrorMm >= 0 ? "+" : "") + Number(optionCard.meta.radiusErrorMm).toFixed(2) + ")"],
                                    ["Outside R", (Number(optionCard.meta.predictedInsideRadiusMm)
                                                   + Number(optionCard.selection ? optionCard.selection.thicknessMm : 0)).toFixed(2) + " mm"],
                                    ["Tonnage", optionCard.meta.tonnagePerMeterKn !== null && optionCard.meta.tonnagePerMeterKn !== undefined
                                                ? Number(optionCard.meta.tonnagePerMeterKn).toFixed(0) + " kN/m" : "-"],
                                    ["Min flange", Number(optionCard.meta.minFlangeMm).toFixed(1) + " mm"],
                                    ["Strokes / setups", optionCard.meta.stageCount + " / " + optionCard.meta.setupCount],
                                    ["Route", optionCard.meta.clear ? "collision-free" : String(optionCard.meta.status)]
                                ]
                                delegate: Text {
                                    required property var modelData
                                    text: modelData[0] + ":  " + modelData[1]
                                    color: "#E2E8F0"; font.pixelSize: 11
                                }
                            }
                        }
                        Text {
                            visible: !!optionCard.meta.flangeGauge
                            Layout.fillWidth: true
                            wrapMode: Text.WordWrap
                            color: "#E9D5FF"; font.pixelSize: 11
                            text: {
                                var steps = optionCard.meta.flangeSteps || []
                                var lines = [optionCard.meta.flangeGaugeApplied
                                             ? "Same tooling and route; fingers back to widest spacing:"
                                             : "Same tooling and route; fingers on the flange being bent:"]
                                for (var i = 0; i < steps.length; i++)
                                    lines.push("Stroke " + steps[i].stroke + ": BG " + Number(steps[i].fromIn).toFixed(4)
                                               + " -> " + Number(steps[i].toIn).toFixed(4) + " in")
                                return lines.join("\n")
                            }
                        }
                        Item { Layout.fillHeight: true }
                        SequenceButton {
                            objectName: "cad-tooling-option-use"
                            label: optionCard.modelData.active ? "IN USE" : "USE + PREVIEW"
                            enabledValue: !optionCard.modelData.active && optionCard.modelData.available
                            base: teal
                            Layout.fillWidth: true
                            onClicked: if (root.appState) root.appState.selectCadToolingAlternative(optionCard.modelData.index)
                        }
                    }
                }
            }
        }
    }

    Popup {
        id: cadImportPicker
        objectName: "cad-import-picker"
        parent: Overlay.overlay
        anchors.centerIn: parent
        width: Math.min(1000, root.width - 40)
        height: Math.min(640, root.height - 40)
        modal: true
        padding: 0
        closePolicy: Popup.CloseOnEscape
        background: Rectangle {
            color: "#F1F5F9"
            radius: 10
            border.color: "#94A3B8"
            border.width: 1
            Rectangle {
                width: parent.width
                height: 52
                topLeftRadius: 10
                topRightRadius: 10
                color: "#1E232A"
            }
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 14
            anchors.topMargin: 7
            spacing: 10

            // Header
            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: 38
                Layout.bottomMargin: 6
                spacing: 10
                Rectangle {
                    Layout.preferredWidth: 30; Layout.preferredHeight: 30; radius: 6
                    color: "#2D83B2"
                    Text { anchors.centerIn: parent; text: "\u25F0"; color: white; font.bold: true; font.pixelSize: 15 }
                }
                Text {
                    text: qsTr("IMPORT FUSION 360 / CAD FILE")
                    color: white
                    font.pixelSize: 15
                    font.bold: true
                    font.letterSpacing: 0.4
                }
                Rectangle {
                    Layout.preferredWidth: itemCount.implicitWidth + 14; Layout.preferredHeight: 22; radius: 4
                    color: "#14181F"
                    border.color: "#334155"
                    Text {
                        id: itemCount
                        anchors.centerIn: parent
                        text: root.importVisibleEntries.length + qsTr(" ITEMS")
                        color: "#38BDF8"
                        font.family: "Consolas"
                        font.pixelSize: 11
                        font.bold: true
                    }
                }
                Item { Layout.fillWidth: true }
                PickerButton {
                    label: qsTr("✕  CLOSE")
                    base: "#2A313C"
                    Layout.preferredWidth: 84
                    onClicked: cadImportPicker.close()
                }
            }

            // Locations + folder actions
            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                PickerButton {
                    label: qsTr("IMPORTS")
                    checked: root.importCurrentDirectory === fileIo.importDirectory()
                    onClicked: root.refreshImportEntries(fileIo.importDirectory())
                }
                PickerButton {
                    label: qsTr("SAMPLES")
                    visible: typeof fileIo !== "undefined" && fileIo && fileIo.exists("assets/bcbends")
                    onClicked: root.refreshImportEntries("assets/bcbends")
                }
                PickerButton {
                    label: qsTr("USB")
                    onClicked: {
                        var usbCandidates = ["/media", "/mnt", "D:/", "E:/", "F:/"]
                        for (var i = 0; i < usbCandidates.length; i++) {
                            if (fileIo.exists(usbCandidates[i])) {
                                root.refreshImportEntries(usbCandidates[i])
                                return
                            }
                        }
                        root.refreshImportEntries("/media")
                    }
                }
                Item { Layout.fillWidth: true }
                PickerButton {
                    objectName: "cad-import-new-folder"
                    label: qsTr("+ NEW FOLDER")
                    base: teal
                    Layout.preferredWidth: 120
                    onClicked: root.openImportNameDialog("mkdir", null)
                }
                PickerButton {
                    label: qsTr("BROWSE (PC)...")
                    Layout.preferredWidth: 120
                    onClicked: {
                        cadImportPicker.close()
                        cadFileDialog.open()
                    }
                }
            }

            // Breadcrumb + search + sort
            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                PickerButton {
                    objectName: "cad-import-up"
                    label: qsTr("▲ UP")
                    Layout.preferredWidth: 64
                    onClicked: root.refreshImportEntries(fileIo.parentDirectory(root.importCurrentDirectory))
                }
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 34
                    radius: 4
                    color: "#F8FAFC"
                    border.color: "#CBD5E1"
                    Flickable {
                        id: crumbFlick
                        anchors.fill: parent
                        anchors.leftMargin: 6
                        anchors.rightMargin: 6
                        contentWidth: crumbRow.width
                        clip: true
                        onContentWidthChanged: contentX = Math.max(0, contentWidth - width)
                        Row {
                            id: crumbRow
                            height: parent.height
                            spacing: 2
                            Repeater {
                                model: root.importBreadcrumbs()
                                delegate: Row {
                                    required property var modelData
                                    required property int index
                                    height: crumbRow.height
                                    Text {
                                        visible: index > 0
                                        text: " › "
                                        color: "#CBD5E1"
                                        font.pixelSize: 13
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                    Text {
                                        text: modelData.name
                                        color: crumbMouse.containsMouse ? "#0369A1" : "#334155"
                                        font.pixelSize: 13
                                        font.bold: index === root.importBreadcrumbs().length - 1
                                        anchors.verticalCenter: parent.verticalCenter
                                        MouseArea {
                                            id: crumbMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.refreshImportEntries(modelData.path)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
                TextField {
                    id: importSearch
                    objectName: "cad-import-search"
                    Layout.preferredWidth: 170
                    Layout.preferredHeight: 34
                    placeholderText: qsTr("Search...")
                    color: ink
                    placeholderTextColor: "#64748B"
                    font.pixelSize: 13
                    background: Rectangle { radius: 4; color: "#F8FAFC"; border.color: importSearch.activeFocus ? "#2D83B2" : "#CBD5E1" }
                    onTextChanged: root.importFilter = text
                    TapHandler {
                        onTapped: if (root.appState) root.appState.openOnScreenKeyboard(
                            importSearch, false, qsTr("SEARCH"))
                    }
                }
                Repeater {
                    model: [{ k: "name", t: qsTr("NAME") }, { k: "date", t: qsTr("DATE") },
                            { k: "size", t: qsTr("SIZE") }, { k: "type", t: qsTr("TYPE") }]
                    delegate: PickerButton {
                        required property var modelData
                        objectName: "cad-import-sort-" + modelData.k
                        label: modelData.t + root.importSortArrow(modelData.k)
                        checked: root.importSortKey === modelData.k
                        hot: "#1E232A"
                        Layout.preferredWidth: 72
                        onClicked: root.setImportSort(modelData.k)
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 8

            // Folder sidebar: one tap to any folder of the imports library.
            Rectangle {
                Layout.preferredWidth: 204
                Layout.fillHeight: true
                color: "#FFFFFF"
                radius: 8
                border.color: "#CBD5E1"
                clip: true
                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 6
                    spacing: 4
                    Text {
                        text: qsTr("FOLDERS")
                        color: "#64748B"
                        font.pixelSize: 11
                        font.bold: true
                        Layout.leftMargin: 4
                    }
                    ListView {
                        id: folderSidebar
                        objectName: "cad-import-folder-sidebar"
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        spacing: 2
                        model: [{ name: qsTr("All imports"), path: fileIo.importDirectory(), root: true }].concat(root.importRootFolders)
                        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
                        delegate: Rectangle {
                            id: folderItem
                            required property var modelData
                            readonly property bool current: String(root.importCurrentDirectory).replace(/\\/g, "/") === String(modelData.path).replace(/\\/g, "/")
                            width: folderSidebar.width
                            height: 40
                            radius: 4
                            border.color: current ? "#2D83B2" : "transparent"
                            color: current ? "#F0F9FF" : (folderMouse.containsMouse ? "#F0F9FF" : "transparent")
                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 8
                                anchors.rightMargin: 8
                                spacing: 6
                                Text { text: folderItem.modelData.root ? "🏠" : "📁"; font.pixelSize: 13 }
                                Text {
                                    text: folderItem.modelData.name
                                    color: folderItem.current ? "#0369A1" : "#334155"
                                    font.pixelSize: 13
                                    font.bold: folderItem.current
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                                Text {
                                    visible: !folderItem.modelData.root
                                    text: String(folderItem.modelData.count || 0)
                                    color: "#64748B"
                                    font.pixelSize: 11
                                }
                            }
                            MouseArea {
                                id: folderMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.refreshImportEntries(folderItem.modelData.path)
                            }
                        }
                    }
                }
            }

            // File list
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                color: "#FFFFFF"
                radius: 8
                border.color: "#CBD5E1"
                border.width: 1
                clip: true

                ListView {
                    id: importFileList
                    objectName: "cad-import-file-list"
                    anchors.fill: parent
                    anchors.margins: 10
                    clip: true
                    spacing: 7
                    model: root.importVisibleEntries
                    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                    delegate: Rectangle {
                        id: fileItem
                        required property var modelData
                        width: importFileList.width
                        height: 58
                        border.color: fileItemMouse.containsMouse ? "#2D83B2" : "#CBD5E1"
                        border.width: fileItemMouse.containsMouse ? 2 : 1
                        radius: 7
                        color: fileItemMouse.containsMouse ? "#F0F9FF" : "#F8FAFC"

                        MouseArea {
                            id: fileItemMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (fileItem.modelData.directory) {
                                    root.refreshImportEntries(fileItem.modelData.path)
                                    return
                                }
                                cadImportPicker.close()
                                if (root.appState) {
                                    var targetUrl = fileIo.localFileUrl(fileItem.modelData.path)
                                    root.appState.cadLoadFile(targetUrl, dataStore.punches, dataStore.dies, dataStore.materials, dataStore.userSettings)
                                }
                            }
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 8
                            spacing: 12

                            Rectangle {
                                Layout.preferredWidth: 52
                                Layout.preferredHeight: 38
                                radius: 6
                                color: fileItem.modelData.directory ? "#FEF3C7" : "#E0F2FE"
                                border.color: fileItem.modelData.directory ? "#F59E0B" : "#7DD3FC"
                                Text {
                                    anchors.centerIn: parent
                                    text: fileItem.modelData.directory ? "📁"
                                          : String(fileItem.modelData.name).split(".").pop().toUpperCase().slice(0, 6)
                                    color: fileItem.modelData.directory ? "#B45309" : "#0369A1"
                                    font.bold: true
                                    font.pixelSize: fileItem.modelData.directory ? 16 : 11
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 120
                                spacing: 1
                                Text {
                                    text: fileItem.modelData.name
                                    color: ink
                                    font.pixelSize: 14
                                    font.bold: true
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                }
                                Text {
                                    text: (fileItem.modelData.directory ? (fileItem.modelData.count || 0) + qsTr(" files") : root.importSizeText(fileItem.modelData.size))
                                          + "   ·   " + root.importRelativeDate(fileItem.modelData.modified)
                                    color: "#64748B"
                                    font.pixelSize: 12
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                }
                            }

                            PickerButton {
                                label: "✎"
                                visible: root.importCanOrganize
                                Layout.preferredWidth: 34
                                onClicked: root.openImportNameDialog("rename", fileItem.modelData)
                            }
                            PickerButton {
                                label: "⇄"
                                visible: root.importCanOrganize
                                Layout.preferredWidth: 34
                                onClicked: root.openImportMoveDialog(fileItem.modelData)
                            }
                            PickerButton {
                                objectName: "cad-import-delete-button"
                                label: "✕"
                                visible: root.importCanOrganize
                                base: "#7F1D1D"
                                hot: "#DC2626"
                                Layout.preferredWidth: 34
                                onClicked: root.openImportDeleteDialog(fileItem.modelData)
                            }
                            // The whole row opens the entry; this only marks it.
                            Rectangle {
                                Layout.preferredWidth: fileItem.modelData.directory ? 96 : 76
                                Layout.preferredHeight: 34
                                radius: 6
                                color: fileItem.modelData.directory ? "#E2E8F0" : "#2D83B2"
                                Text {
                                    anchors.centerIn: parent
                                    text: fileItem.modelData.directory ? qsTr("OPEN DIR") : qsTr("OPEN")
                                    color: fileItem.modelData.directory ? "#1E293B" : white
                                    font.pixelSize: 11
                                    font.bold: true
                                }
                            }
                        }
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: importFileList.count === 0
                        text: root.importFilter.length > 0
                              ? qsTr("No files match \"") + root.importFilter + "\""
                              : qsTr("No .bend, .bcbend or .json files found in this folder")
                        color: "#64748B"
                        font.pixelSize: 14
                    }
                }
            }
            }

            Text {
                Layout.fillWidth: true
                text: root.importMessage
                visible: text.length > 0
                color: root.importMessageError ? "#B91C1C" : "#15803D"
                font.pixelSize: 12
                elide: Text.ElideRight
            }
            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: qsTr("SUPPORTED FORMATS:  .BEND  ·  .BCBEND  ·  .JSON")
                    color: "#64748B"; font.family: "Consolas"; font.bold: true; font.pixelSize: 11
                }
                Item { Layout.fillWidth: true }
                Text {
                    text: qsTr("Tap any file to load flat pattern, 3D geometry & bend sequence")
                    color: "#64748B"; font.pixelSize: 11
                }
            }
        }

        // New folder / rename
        Popup {
            id: importNameDialog
            parent: Overlay.overlay
            anchors.centerIn: parent
            width: 420
            height: 170
            modal: true
            closePolicy: Popup.CloseOnEscape
            property string mode: "mkdir"
            property var entry: null
            onOpened: { importNameField.forceActiveFocus(); importNameField.selectAll() }
            background: Rectangle { color: "#FFFFFF"; radius: 8; border.color: "#2D83B2" }
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 10
                Text {
                    text: importNameDialog.mode === "mkdir" ? qsTr("NEW FOLDER") : qsTr("RENAME")
                    color: ink
                    font.pixelSize: 15
                    font.bold: true
                }
                TextField {
                    id: importNameField
                    objectName: "cad-import-name-field"
                    Layout.fillWidth: true
                    Layout.preferredHeight: 36
                    color: ink
                    font.pixelSize: 14
                    background: Rectangle { radius: 4; color: "#F8FAFC"; border.color: "#2D83B2" }
                    onAccepted: root.commitImportNameDialog()
                    TapHandler {
                        onTapped: if (root.appState) root.appState.openOnScreenKeyboard(
                            importNameField, false,
                            importNameDialog.mode === "mkdir" ? qsTr("NEW FOLDER") : qsTr("RENAME"))
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    Item { Layout.fillWidth: true }
                    PickerButton { label: qsTr("CANCEL"); Layout.preferredWidth: 90; onClicked: importNameDialog.close() }
                    PickerButton {
                        label: qsTr("OK")
                        base: "#0F766E"
                        hot: "#14B8A6"
                        Layout.preferredWidth: 90
                        onClicked: root.commitImportNameDialog()
                    }
                }
            }
        }

        // Delete confirmation
        Popup {
            id: importDeleteDialog
            objectName: "cad-import-delete-dialog"
            parent: Overlay.overlay
            anchors.centerIn: parent
            width: 440
            height: 190
            modal: true
            closePolicy: Popup.CloseOnEscape
            property var entry: null
            background: Rectangle { color: "#FFFFFF"; radius: 8; border.color: "#DC2626" }
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 10
                Text {
                    text: importDeleteDialog.entry && importDeleteDialog.entry.directory
                          ? qsTr("DELETE FOLDER?") : qsTr("DELETE FILE?")
                    color: ink
                    font.pixelSize: 15
                    font.bold: true
                }
                Text {
                    Layout.fillWidth: true
                    text: importDeleteDialog.entry ? importDeleteDialog.entry.name : ""
                    color: "#B91C1C"
                    font.pixelSize: 14
                    elide: Text.ElideMiddle
                }
                Text {
                    Layout.fillWidth: true
                    text: qsTr("This cannot be undone.")
                    color: "#64748B"
                    font.pixelSize: 12
                }
                Item { Layout.fillHeight: true }
                RowLayout {
                    Layout.fillWidth: true
                    Item { Layout.fillWidth: true }
                    PickerButton { label: qsTr("CANCEL"); Layout.preferredWidth: 90; onClicked: importDeleteDialog.close() }
                    PickerButton {
                        objectName: "cad-import-delete-confirm"
                        label: qsTr("DELETE")
                        base: "#7F1D1D"
                        hot: "#DC2626"
                        Layout.preferredWidth: 90
                        onClicked: root.commitImportDelete()
                    }
                }
            }
        }

        // Move into a sub-folder or the parent folder
        Popup {
            id: importMoveDialog
            parent: Overlay.overlay
            anchors.centerIn: parent
            width: 440
            height: 380
            modal: true
            closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
            property var entry: null
            property var targets: []
            background: Rectangle { color: "#FFFFFF"; radius: 8; border.color: "#2D83B2" }
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 8
                Text {
                    text: qsTr("MOVE ") + (importMoveDialog.entry ? importMoveDialog.entry.name : "") + qsTr(" TO")
                    color: ink
                    font.pixelSize: 15
                    font.bold: true
                    Layout.fillWidth: true
                    elide: Text.ElideMiddle
                }
                ListView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    spacing: 3
                    model: importMoveDialog.targets
                    delegate: Rectangle {
                        required property var modelData
                        width: ListView.view.width
                        height: 40
                        radius: 4
                        color: moveMouse.containsMouse ? "#F0F9FF" : "#F8FAFC"
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.leftMargin: 12
                            text: modelData.label
                            color: "#0369A1"
                            font.pixelSize: 14
                            font.bold: true
                        }
                        MouseArea {
                            id: moveMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.commitImportMove(modelData.path)
                        }
                    }
                    Text {
                        anchors.centerIn: parent
                        visible: parent.count === 0
                        text: qsTr("No folders here - create one with + NEW FOLDER")
                        color: "#64748B"
                        font.pixelSize: 13
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    Item { Layout.fillWidth: true }
                    PickerButton { label: qsTr("CANCEL"); Layout.preferredWidth: 90; onClicked: importMoveDialog.close() }
                }
            }
        }
    }

    Item { objectName: "manual-mode-view, cad-import-view button-run-manual-stroke, cad-import-button button-tonnage-hold, cad-generate-button"; visible: false }

    // CAD file processing progress; blocks input until the staged load ends.
    Rectangle {
        objectName: "cad-import-progress"
        anchors.fill: parent
        z: 100
        visible: root.appState ? root.appState.cadLoadBusy : false
        color: "#B0000000"
        MouseArea { anchors.fill: parent; hoverEnabled: true; preventStealing: true }
        Rectangle {
            anchors.centerIn: parent
            width: Math.min(520, parent.width - 40)
            height: 150
            radius: 8
            color: "#1E293B"
            border.color: "#38BDF8"
            Column {
                anchors.fill: parent
                anchors.margins: 20
                spacing: 12
                Text {
                    text: "Processing CAD file..."
                    color: "white"
                    font.pixelSize: 18
                    font.bold: true
                }
                Text {
                    width: parent.width
                    text: root.appState ? root.appState.cadLoadStage : ""
                    color: "#CBD5E1"
                    font.pixelSize: 14
                    elide: Text.ElideRight
                }
                Rectangle {
                    width: parent.width
                    height: 14
                    radius: 7
                    clip: true
                    color: "#334155"
                    Rectangle {
                        width: parent.width * (root.appState ? root.appState.cadLoadProgress : 0)
                        height: parent.height
                        radius: 7
                        color: "#38BDF8"
                        Behavior on width { NumberAnimation { duration: 200 } }
                    }
                    // Moving sheen: shows the worker is alive between stages.
                    Rectangle {
                        width: 40
                        height: parent.height
                        radius: 7
                        color: "#80FFFFFF"
                        SequentialAnimation on x {
                            running: root.appState ? root.appState.cadLoadBusy : false
                            loops: Animation.Infinite
                            NumberAnimation { from: 0; to: 480; duration: 1200 }
                        }
                    }
                }
                Text {
                    text: Math.round((root.appState ? root.appState.cadLoadProgress : 0) * 100) + " %"
                    color: "#94A3B8"
                    font.pixelSize: 12
                }
            }
        }
    }

    // Designer layout shared with the expanded studio (main.qml).
    Panels.CadStudioView {
        id: layout
        anchors.fill: parent
        expanded: false
        appState: root.appState
        onExpandRequested: root.appState.cadStudioOpen = true
        onImportRequested: root.openImportPicker()
        onToolingDetailsRequested: root.openToolingOptions()
        onGeometryRequested: cadGeometryModal.open()
    }

    component SequenceButton: Rectangle {
        signal clicked()
        property string label: ""
        property bool enabledValue: true
        property color base: charcoal
        Layout.preferredWidth: 78
        Layout.preferredHeight: 34
        radius: 6
        color: seqMouse.containsMouse && enabledValue ? Qt.darker(base, 1.15) : base
        opacity: enabledValue ? 1 : 0.45

        Text {
            anchors.centerIn: parent
            text: parent.label
            color: white
            font.pixelSize: 11
            font.bold: true
        }

        MouseArea {
            id: seqMouse
            anchors.fill: parent
            enabled: parent.enabledValue
            hoverEnabled: true
            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: parent.clicked()
        }
    }
}
