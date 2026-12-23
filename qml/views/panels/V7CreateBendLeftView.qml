import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic
import QtQuick.Shapes
import "../.."
import "../../core/BendCalculator.js" as BendCalculator

// =============================================================================
// BENDCONTROL V10 PRECISION - CREATE BEND STUDIO (864 × 638)
// High-fidelity QML implementation matching the approved Proposal 1 HTML design:
// - Crisp Segoe UI + Consolas typography (min 11px for press screen clarity)
// - Clean white cards (#FFFFFF, 1px #CBD5E1 border) with uppercase section headers
// - True rounded left-edge color accents on Punch / Die / Material selectors
// - Labels above Backgauge inputs (with Backgauge Profile)
// - Clearly framed full-text multiline Program Notes box (+ X/R note pills)
// - Live Blueprint CAD / Vertical Y Diagram + all 6 calculated readouts
//   (including Retract After Bend) + Manual Ram Override
// - Zero inline keypad, zero edit icons on fields, zero animations
// =============================================================================

Item {
    id: root
    objectName: "create-bend-view bend-notes body button-append-new button-cancel button-compensation-direction button-create-new button-delete button-duplicate button-edit button-info button-open-vertical-diagram button-reset button-save combo-die combo-material combo-punch create-bend-press-toggle fields highlighted-text-field highlight-left-rounded icon-small item-selection label-overridden label-warning-orange label-warning-red measurement-text-field-override multi-icon panel-empty panel-warning-container pdm second-title small text-bend-notes text-bend-notes-bottom white-combo-box"
    property var appState: null
    property bool show2DWizardButton: false
    signal open2DWizardRequested()

    readonly property real sx: width / 864
    readonly property real sy: height / 638.4

    // Bundled app font (Fira Sans) so PC and press render identical metrics.
    readonly property string uiFont: Qt.application.font.family
    readonly property string monoFont: "Consolas"

    // Exact Proposal 1 Palette
    readonly property color canvasBg: "#E5E7EB"
    readonly property color cardBg: "#FFFFFF"
    readonly property color cardBorderColor: "#CBD5E1"
    readonly property color inputBg: "#FFFFFF"
    readonly property color inputBorderColor: "#CBD5E1"
    readonly property color primaryInputBg: "#F0F9FF"
    readonly property color primaryInputBorder: "#38BDF8"
    readonly property color textPrimary: "#0F172A"
    readonly property color textSecondary: "#334155"
    readonly property color textMuted: "#475569"

    readonly property color darkPanel: "#181D24"
    readonly property color darkCard: "#1F242D"
    readonly property color darkBorder: "#334155"
    readonly property color blueprintBg: "#161E28"

    readonly property color red: "#A82011"
    readonly property color green: "#59A60C"
    readonly property color blue: "#2D83B2"
    readonly property color charcoal: "#1E232A"
    readonly property color headerDark: "#2B2C2B"
    readonly property color amber: "#D97706"
    readonly property color orange: "#EA580C"
    readonly property color slate: "#475569"

    property string previewMode: "TOOLING" // "TOOLING" | "VERTICAL"

    property int selectedBendIndex: 0
    property int selectedPunchIndex: indexById(dataStore.punches, currentBend.punchId)
    property int selectedDieIndex: indexById(dataStore.dies, currentBend.dieId)
    property int selectedMaterialIndex: indexById(dataStore.materials, currentBend.materialId)
    property bool editingName: false
    property bool editing: false
    property bool creatingNew: false
    property var editSnapshot: ({})
    property var draftBend: ({})
    property var workingBends: []
    property bool hasUnsavedChanges: editing && (creatingNew || JSON.stringify(currentBend) !== JSON.stringify(editSnapshot))
    readonly property bool backGaugeEnabled: currentBend.backGaugeRefEdgeStopEnabled !== false
    readonly property bool overrideEnabled: currentBend.overrideFinalBendPositionEnabled === true
    readonly property var currentBend: editing
        ? draftBend
        : (workingBends.length > 0 ? workingBends[Math.min(selectedBendIndex, workingBends.length - 1)] : ({}))
    readonly property var currentPunch: {
        if (selectedPunchIndex >= 0 && selectedPunchIndex < dataStore.punches.length)
            return dataStore.punches[selectedPunchIndex]
        return dataStore.punches.length > 0 ? dataStore.punches[0] : ({})
    }
    readonly property var currentDie: {
        if (selectedDieIndex >= 0 && selectedDieIndex < dataStore.dies.length)
            return dataStore.dies[selectedDieIndex]
        return dataStore.dies.length > 0 ? dataStore.dies[0] : ({})
    }
    readonly property var currentMaterial: {
        if (selectedMaterialIndex >= 0 && selectedMaterialIndex < dataStore.materials.length)
            return dataStore.materials[selectedMaterialIndex]
        return dataStore.materials.length > 0 ? dataStore.materials[0] : ({})
    }
    readonly property var backGaugeReferenceStopIds: appState
        ? appState.backGaugeActiveCoordinateSystems
        : ["G54", "G55", "G59"]
    readonly property var punchItems: dataStore.punches
    readonly property var dieItems: dataStore.dies
    readonly property var materialItems: dataStore.materials
    readonly property var calculation: calculateBend()
    readonly property var activeWarnings: warningItems()
    readonly property bool hasBends: workingBends.length > 0 || creatingNew
    readonly property bool canSave: editing && hasUnsavedChanges
        && bendIsValid(currentBend) && isNameUnique(currentBend.name)

    DataStore { id: dataStore }

    Connections {
        target: root.appState
        ignoreUnknownSignals: true
        function onProgramBendsChanged() { if (!root.editing) root.syncWorkingBends() }
        function onActiveProgramChanged() { if (!root.editing) root.syncWorkingBends() }
    }

    Component.onCompleted: syncWorkingBends()
    onAppStateChanged: if (!editing) syncWorkingBends()
    onCurrentBendChanged: blueprintCanvas.requestPaint()
    onPreviewModeChanged: blueprintCanvas.requestPaint()
    onSelectedPunchIndexChanged: blueprintCanvas.requestPaint()
    onSelectedDieIndexChanged: blueprintCanvas.requestPaint()
    onWidthChanged: blueprintCanvas.requestPaint()
    onHeightChanged: blueprintCanvas.requestPaint()


    function cloneValue(val) {
        if (val === undefined || val === null) return ({})
        return JSON.parse(JSON.stringify(val))
    }
    function syncWorkingBends() {
        workingBends = cloneValue(appState ? (appState.storedProgramBends !== undefined
            ? appState.storedProgramBends : appState.programBends) || [] : [])
        selectedBendIndex = workingBends.length > 0
            ? Math.max(0, Math.min(selectedBendIndex, workingBends.length - 1)) : -1
        syncSelectedToolIndexes()
        blueprintCanvas.requestPaint()
    }
    function ensureEditing() {
        if (editing) return
        if (!hasBends) return
        editSnapshot = cloneValue(currentBend)
        draftBend = cloneValue(currentBend)
        editing = true
        creatingNew = false
    }
    function beginEdit(openNameKeyboard) {
        ensureEditing()
        if (!editing) return
        if (openNameKeyboard) beginNameEdit(bendNameEditor)
    }
    function defaultBend() {
        return {
            id: "bend-" + String(Date.now()), name: nextUnusedName("UNTITLED BEND"), stock: false,
            materialThickness: 0.0600, desiredBendAngle: 90.0, angleCompensation: 0.0,
            angleCompensationReversed: false, punchToMaterialClearance: 0.050,
            additionalRetractAfterBend: 0.000, bendWidth: 12.0,
            backGaugeRefEdgeStop: "G54", backGaugeRefEdgeStopEnabled: false,
            backGaugeXPosition: 2.000, backGaugeRPosition: appState ? Number(appState.defaultBackGaugeRPositionInch || 0) : 0,
            backGaugeJogSpeed: 100, overrideFinalBendPositionEnabled: false,
            overriddenFinalBendPosition: 0, notes: "", xAxisNotes: "", rAxisNotes: "",
            punchId: dataStore.punches.length > 0 ? dataStore.punches[0].id : "",
            dieId: dataStore.dies.length > 0 ? dataStore.dies[0].id : "",
            materialId: dataStore.materials.length > 0 ? dataStore.materials[0].id : "",
            dateCreated: new Date().toISOString()
        }
    }
    function nextUnusedName(base) {
        var taken = ({})
        for (var i = 0; i < workingBends.length; i++) taken[String(workingBends[i].name || "")] = true
        if (!taken[base]) return base
        for (var s = 1; s < 1000; s++) {
            var c = base + " " + s
            if (!taken[c]) return c
        }
        return base + " " + Date.now()
    }
    function isNameUnique(name) {
        if (!name || String(name).trim().length === 0) return false
        var trimmed = String(name).trim()
        var curId = currentBend.id
        for (var i = 0; i < workingBends.length; i++) {
            if (workingBends[i].id !== curId && String(workingBends[i].name || "").trim() === trimmed) return false
        }
        return true
    }
    function bendIsValid(b) {
        if (!b) return false
        if (isNaN(Number(b.desiredBendAngle)) || Number(b.desiredBendAngle) < 15 || Number(b.desiredBendAngle) > 170) return false
        if (isNaN(Number(b.materialThickness)) || Number(b.materialThickness) <= 0) return false
        return true
    }
    function syncSelectedToolIndexes() {
        selectedPunchIndex = indexById(dataStore.punches, currentBend.punchId)
        selectedDieIndex = indexById(dataStore.dies, currentBend.dieId)
        selectedMaterialIndex = indexById(dataStore.materials, currentBend.materialId)
    }
    function selectTool(kind, index) {
        ensureEditing()
        if (kind === "Punch" && index >= 0 && index < dataStore.punches.length) {
            setBendValue("punchId", dataStore.punches[index].id)
            selectedPunchIndex = index
        } else if (kind === "Die" && index >= 0 && index < dataStore.dies.length) {
            setBendValue("dieId", dataStore.dies[index].id)
            selectedDieIndex = index
        } else if (kind === "Material" && index >= 0 && index < dataStore.materials.length) {
            setBendValue("materialId", dataStore.materials[index].id)
            selectedMaterialIndex = index
        }
    }
    function punchOutline() {
        if (!appState || typeof appState.cadPunchSilhouette !== "function") return null
        return appState.cadPunchSilhouette(currentPunch.id || "")
            || appState.cadPunchSilhouette(currentPunch.name || "")
    }
    function dieOutline() {
        if (!appState || typeof appState.cadDieSilhouette !== "function") return null
        return appState.cadDieSilhouette(currentDie.id || "", dieOutlineCache)
            || appState.cadDieSilhouette(currentDie.name || "", dieOutlineCache)
    }
    property var dieOutlineCache: ({})
    function stopDatumLabel(id) {
        var name = appState && appState.backGaugeCoordinateDisplayName
            ? appState.backGaugeCoordinateDisplayName(id) : id
        return name && name !== id ? name + " \u00b7 " + id : id
    }
    function setBendValue(field, value) {
        ensureEditing()
        draftBend[field] = value
        draftBend = cloneValue(draftBend)
    }
    function setNumericValue(field, value, min, max) {
        var num = Number(value)
        if (isNaN(num)) return
        if (min !== undefined && max !== undefined) num = Math.max(min, Math.min(max, num))
        setBendValue(field, num)
    }
    function createNew() {
        draftBend = defaultBend()
        editSnapshot = cloneValue(draftBend)
        editing = true
        creatingNew = true
        selectedBendIndex = workingBends.length
        syncSelectedToolIndexes()
    }
    function duplicateCurrent() {
        if (!hasBends) return
        var dup = cloneValue(currentBend)
        dup.id = "bend-" + String(Date.now())
        dup.name = nextUnusedName((currentBend.name || "BEND") + " COPY")
        dup.dateCreated = new Date().toISOString()
        draftBend = dup
        editSnapshot = cloneValue(draftBend)
        editing = true
        creatingNew = true
        selectedBendIndex = workingBends.length
        syncSelectedToolIndexes()
    }
    function cancelEditing() {
        editing = false
        creatingNew = false
        editingName = false
        syncWorkingBends()
    }
    function resetEditing() {
        if (!editing) return
        draftBend = cloneValue(editSnapshot)
        syncSelectedToolIndexes()
    }
    // Persists through the selected program in programs.json (AppState has
    // no saveProgramBends()).
    function saveEditing() {
        if (!canSave || !appState) return false
        var savedBend = appState.bendFromCreateDraft(
            String(currentBend.name || "").trim(), cloneValue(draftBend),
            currentPunch, currentDie, currentMaterial,
            calculation.inUseFinalBendPosition, calculation.bendTonnage)
        var saved = creatingNew
            ? appState.appendProgramBend(savedBend)
            : appState.replaceProgramBend(selectedBendIndex, savedBend)
        if (!saved) {
            appState.showAlarm("SAVE BEND",
                "Could not write programs.json safely. The selected program was not confirmed as saved.")
            return false
        }
        var savedId = String(savedBend.id || "")
        editing = false
        creatingNew = false
        editingName = false
        syncWorkingBends()
        for (var i = 0; i < workingBends.length; i++) {
            if (String(workingBends[i].id || "") === savedId) {
                selectedBendIndex = i
                break
            }
        }
        syncSelectedToolIndexes()
        return true
    }
    function requestDelete() {
        if (creatingNew) { cancelEditing(); return }
        if (!hasBends || selectedBendIndex < 0 || !appState) return
        var index = selectedBendIndex
        appState.showConfirmation("DELETE BEND MOVE",
            "Delete \u201c" + String(currentBend.name || ("Bend " + (index + 1))) + "\u201d from "
                + appState.activeProgram + "?",
            function() {
                if (!appState.removeProgramBend(index)) {
                    appState.showAlarm("DELETE BEND MOVE",
                        "Could not write programs.json safely. The selected program was not confirmed as saved.")
                    return
                }
                editing = false
                creatingNew = false
                editingName = false
                root.syncWorkingBends()
            }, null)
    }
    function ramToTableOpening() {
        if (!appState) return 8.250
        var opening = typeof appState.authoritativeRamToTableOpening === "function"
            ? Number(appState.authoritativeRamToTableOpening()) : NaN
        if (opening > 0) return opening
        return appState.offlineSimulationEnabled ? 8.250 : NaN
    }
    function machineRamPosition(value) {
        var v = Number(value)
        if (!isFinite(v) || (v >= -4.0 && v <= -0.05) || !(v > 0)) return v
        var opening = ramToTableOpening()
        return opening > 0 ? v - opening : NaN
    }
    function calculateBend() {
        var opening = ramToTableOpening()
        return BendCalculator.computeBend({
            bend: {
                materialThickness: Number(currentBend.materialThickness || 0.060),
                bendWidth: Number(currentBend.bendWidth || 12.0),
                desiredBendAngle: Number(currentBend.desiredBendAngle || 90.0),
                angleCompensation: Number(currentBend.angleCompensation || 0.0),
                angleCompensationReversed: currentBend.angleCompensationReversed === true,
                punchToMaterialClearance: Number(currentBend.punchToMaterialClearance || 0.050),
                additionalRetractAfterBend: Number(currentBend.additionalRetractAfterBend || 0.000),
                overrideFinalBendPositionEnabled: overrideEnabled,
                overriddenFinalBendPosition: machineRamPosition(currentBend.overriddenFinalBendPosition || 0.0)
            },
            punch: { heightInch: Number(currentPunch.heightInch || 4.603) },
            die: { heightInch: Number(currentDie.heightInch || 1.870), vdieOpeningInch: Number(currentDie.vdieOpeningInch || 0.472) },
            material: {
                materialTensileStrengthPsi: Number(currentMaterial.materialTensileStrengthPsi || 60000),
                insideRadiusRuleOfThumb: Number(currentMaterial.insideRadiusRuleOfThumb || 0.16),
                materialSpringback: Number(currentMaterial.materialSpringback || 1.0)
            },
            settings: { materialClampRatePercentage: appState ? appState.materialClampRatePercentage : 5 },
            machine: { ramToTableOpening: opening, validRangeInchMin: -4.0, validRangeInchMax: -0.05, jogStepPaddingInch: 0.01 },
            limits: { tonnageWarningThreshold: 12.5, tonnageErrorThreshold: 25.0, punchToMaterialClearanceWarningThreshold: 0.3 }
        })
    }
    function warningItems() {
        var list = []
        if (calculation.tonnageError) list.push({ level: "error", text: qsTr("TONNAGE EXCEEDED: Exceeds 25.0 T limit") })
        else if (calculation.tonnageWarning) list.push({ level: "warning", text: qsTr("TONNAGE WARNING: Near capacity") })
        if (calculation.punchToMaterialClearanceWarning) list.push({ level: "warning", text: qsTr("CLEARANCE WARNING: Exceeds 0.300 in") })
        if (calculation.upperLimitExceededError) list.push({ level: "error", text: qsTr("TRAVEL LIMIT: Exceeds upper travel") })
        if (calculation.lowerLimitExceededError) list.push({ level: "error", text: qsTr("TRAVEL LIMIT: Exceeds lower bed limit") })
        return list
    }
    function showVerticalDiagram() {
        if (!appState) return
        appState.showImagePopup("VERTICAL POSITIONS DIAGRAM",
            "START SAFETY CLEARANCE  " + numberText(calculation.startSafetyClearance, 3, "—") + " in\n\n"
            + "BEND CLAMP POSITION  " + numberText(calculation.clampPosition, 3, "—") + " in\n\n"
            + "FINAL BEND POSITION  " + numberText(calculation.inUseFinalBendPosition, 3, "—") + " in\n\n"
            + "RETRACT AFTER BEND  " + numberText(calculation.retractAfterBend, 3, "—") + " in\n\n"
            + "TOTAL BEND STROKE  " + numberText(overrideEnabled ? calculation.overriddenTotalBendStroke : calculation.totalBendStroke, 3, "—") + " in",
            "images/info/create_bend/vertical_diagram.png")
    }
    function names(items) {
        var res = []
        for (var i = 0; i < items.length; i++) res.push(items[i].name || ("Bend " + (i + 1)))
        return res
    }
    function indexById(items, id) {
        if (!id) return -1
        for (var i = 0; i < items.length; i++) if (items[i].id === id) return i
        return -1
    }
    function numberText(val, digits, fallback) {
        if (val === undefined || val === null || isNaN(Number(val))) return fallback || "0"
        return Number(val).toFixed(digits)
    }
    function beginNameEdit(editor) {
        ensureEditing()
        editingName = true
        if (editor) Qt.callLater(function() { editor.openKeyboard() })
    }

    Rectangle {
        anchors.fill: parent
        color: root.canvasBg
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 8
        spacing: 7

        // =====================================================================
        // 1. TOP SEQUENCE & MOVE NAVIGATION HEADER (height: 44)
        // =====================================================================
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 44
            radius: 6
            color: root.headerDark
            border.color: "#3F4246"
            border.width: 1

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 9
                anchors.rightMargin: 9
                spacing: 7

                Rectangle {
                    Layout.preferredWidth: 86
                    Layout.preferredHeight: 30
                    radius: 5
                    color: "#383A3D"
                    border.color: "#475569"
                    border.width: 1
                    Text {
                        anchors.centerIn: parent
                        renderType: Text.NativeRendering
                        text: qsTr("BEND %1/%2").arg(root.workingBends.length > 0 ? (root.selectedBendIndex + 1) : 0).arg(root.workingBends.length)
                        font.bold: true
                        font.pixelSize: 12
                        font.family: root.monoFont
                        color: "#FFFFFF"
                    }
                }

                Rectangle {
                    Layout.preferredWidth: 32
                    Layout.preferredHeight: 30
                    radius: 5
                    color: navPrevMouse.containsMouse ? "#4B5563" : "#383A3D"
                    border.color: "#475569"
                    opacity: root.selectedBendIndex > 0 ? 1.0 : 0.4
                    Text { renderType: Text.NativeRendering; anchors.centerIn: parent; text: "◀"; font.pixelSize: 11; font.bold: true; color: "#FFFFFF" }
                    MouseArea {
                        id: navPrevMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: root.selectedBendIndex > 0 && !root.editing
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: { root.selectedBendIndex--; root.syncSelectedToolIndexes() }
                    }
                }

                Rectangle {
                    Layout.preferredWidth: 32
                    Layout.preferredHeight: 30
                    radius: 5
                    color: navNextMouse.containsMouse ? "#4B5563" : "#383A3D"
                    border.color: "#475569"
                    opacity: root.selectedBendIndex < (root.workingBends.length - 1) ? 1.0 : 0.4
                    Text { renderType: Text.NativeRendering; anchors.centerIn: parent; text: "▶"; font.pixelSize: 11; font.bold: true; color: "#FFFFFF" }
                    MouseArea {
                        id: navNextMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: root.selectedBendIndex < (root.workingBends.length - 1) && !root.editing
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: { root.selectedBendIndex++; root.syncSelectedToolIndexes() }
                    }
                }

                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 30

                    Rectangle {
                        objectName: "create-bend-selector-field"
                        readonly property bool menuOpen: bendSelectorMenu.visible
                        visible: !root.editingName
                        anchors.fill: parent
                        radius: 5
                        color: "#1E232A"
                        border.color: "#475569"
                        border.width: 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 10
                            spacing: 8
                            Text {
                                renderType: Text.NativeRendering
                                text: root.currentBend.name || qsTr("Untitled Bend Move")
                                font.family: root.uiFont
                                font.bold: true
                                font.pixelSize: 13
                                color: "#FFFFFF"
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                            Text { renderType: Text.NativeRendering; text: "▼"; font.pixelSize: 10; color: "#94A3B8" }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: bendSelectorMenu.visible ? bendSelectorMenu.close() : bendSelectorMenu.open()
                        }

                        Menu {
                            id: bendSelectorMenu
                            closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutsideParent
                            y: parent.height + 2
                            width: Math.max(implicitWidth, parent.width)
                            Repeater {
                                model: root.names(root.workingBends)
                                MenuItem {
                                    text: modelData
                                    onTriggered: {
                                        root.selectedBendIndex = index
                                        root.syncSelectedToolIndexes()
                                    }
                                }
                            }
                        }
                    }

                    Rectangle {
                        id: bendNameEditor
                        visible: root.editingName
                        anchors.fill: parent
                        radius: 5
                        color: "#FFFFFF"
                        border.color: root.blue
                        border.width: 2

                        function openKeyboard() {
                            if (!root.appState) return
                            var t = { text: root.currentBend.name || "" }
                            root.appState.openOnScreenKeyboard(t, false, qsTr("BEND MOVE NAME"), function(v) {
                                root.setBendValue("name", String(v).trim())
                                root.editingName = false
                            })
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            Text {
                                text: root.currentBend.name || ""
                                font.family: root.uiFont
                                font.bold: true
                                font.pixelSize: 13
                                color: root.textPrimary
                                Layout.fillWidth: true
                            }
                            Text { text: qsTr("TAP TO RENAME"); font.family: root.uiFont; font.pixelSize: 11; font.bold: true; color: root.blue }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: bendNameEditor.openKeyboard()
                        }
                    }
                }

                Rectangle {
                    visible: root.show2DWizardButton
                    Layout.preferredWidth: 106
                    Layout.preferredHeight: 30
                    radius: 5
                    color: wizBtnMouse.pressed ? "#1E5F82" : "#2D83B2"
                    border.color: "#38BDF8"
                    border.width: 1
                    Text {
                        anchors.centerIn: parent
                        renderType: Text.NativeRendering
                        text: "\u25F0  " + qsTr("2D WIZARD")
                        font.family: root.uiFont
                        font.pixelSize: 11
                        font.bold: true
                        color: "#FFFFFF"
                    }
                    MouseArea {
                        id: wizBtnMouse
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.open2DWizardRequested()
                    }
                }

                Rectangle {
                    Layout.preferredWidth: 78
                    Layout.preferredHeight: 30
                    radius: 5
                    color: root.editingName ? root.slate : root.blue
                    Text {
                        anchors.centerIn: parent
                        renderType: Text.NativeRendering
                        text: root.editingName ? qsTr("DONE") : qsTr("RENAME")
                        font.family: root.uiFont
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                        color: "#FFFFFF"
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (root.editingName) root.editingName = false
                            else root.beginEdit(true)
                        }
                    }
                }

                Rectangle {
                    Layout.preferredWidth: 72
                    Layout.preferredHeight: 30
                    radius: 5
                    color: root.red
                    opacity: root.hasBends ? 1.0 : 0.45
                    Text {
                        anchors.centerIn: parent
                        renderType: Text.NativeRendering
                        text: qsTr("DELETE")
                        font.family: root.uiFont
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                        color: "#FFFFFF"
                    }
                    MouseArea {
                        anchors.fill: parent
                        enabled: root.hasBends
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.requestDelete()
                    }
                }
            }
        }

        // =====================================================================
        // 2. MAIN 2-COLUMN STUDIO BODY (520px Left + 320px Right)
        // =====================================================================
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 8

            // -----------------------------------------------------------------
            // LEFT COLUMN (520 px)
            // -----------------------------------------------------------------
            ColumnLayout {
                Layout.preferredWidth: Math.round(520 * root.sx)
                Layout.minimumWidth: Math.round(520 * root.sx)
                Layout.maximumWidth: Math.round(520 * root.sx)
                Layout.fillWidth: false
                Layout.fillHeight: true
                spacing: 7

                // CARD A: TOOLING & MATERIAL
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 132
                    radius: 7
                    color: root.cardBg
                    border.color: root.cardBorderColor
                    border.width: 1

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 6

                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                renderType: Text.NativeRendering
                                text: qsTr("TOOLING & MATERIAL")
                                font.family: root.uiFont
                                font.weight: Font.DemiBold
                                font.pixelSize: 11
                                font.letterSpacing: 0.6
                                color: "#475569"
                            }
                            Item { Layout.fillWidth: true }
                            Text {
                                renderType: Text.NativeRendering
                                text: qsTr("Tap any selector to change")
                                font.family: root.uiFont
                                font.pixelSize: 11
                                color: "#64748B"
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            ToolSelectorTile {
                                objectName: "create-bend-tool-selector-punch"
                                Layout.fillWidth: true
                                Layout.preferredHeight: 50
                                category: "▼ PUNCH"
                                toolName: root.currentPunch.name || "Standard Punch"
                                specText: "H " + numberText(root.currentPunch.heightInch, 3, "4.603") + "\""
                                accent: root.red
                                items: root.punchItems
                                currentIndex: root.selectedPunchIndex >= 0 ? root.selectedPunchIndex : 0
                                onSelected: function(idx) { root.selectTool("Punch", idx) }
                            }

                            ToolSelectorTile {
                                objectName: "create-bend-tool-selector-die"
                                Layout.fillWidth: true
                                Layout.preferredHeight: 50
                                category: "▲ DIE"
                                toolName: root.currentDie.name || "Standard Die"
                                specText: "V " + numberText(root.currentDie.vdieOpeningInch, 3, "0.472") + "\" · H " + numberText(root.currentDie.heightInch, 3, "1.870") + "\""
                                accent: root.blue
                                items: root.dieItems
                                currentIndex: root.selectedDieIndex >= 0 ? root.selectedDieIndex : 0
                                onSelected: function(idx) { root.selectTool("Die", idx) }
                            }
                        }

                        ToolSelectorRow {
                            objectName: "create-bend-tool-selector-material"
                            Layout.fillWidth: true
                            Layout.preferredHeight: 38
                            category: "■ MATERIAL"
                            toolName: root.currentMaterial.name || "Cold Rolled Steel"
                            specText: (root.currentMaterial.materialTensileStrengthPsi ? Math.round(root.currentMaterial.materialTensileStrengthPsi / 1000) + "k PSI" : "60k PSI")
                            accent: root.green
                            items: root.materialItems
                            currentIndex: root.selectedMaterialIndex >= 0 ? root.selectedMaterialIndex : 0
                            onSelected: function(idx) { root.selectTool("Material", idx) }
                        }
                    }
                }

                // CARD B: BEND TARGET & WORKPIECE
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 144
                    radius: 7
                    color: root.cardBg
                    border.color: root.cardBorderColor
                    border.width: 1

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 7

                        Text {
                            renderType: Text.NativeRendering
                            text: qsTr("BEND TARGET & WORKPIECE")
                            font.family: root.uiFont
                            font.weight: Font.DemiBold
                            font.pixelSize: 11
                            font.letterSpacing: 0.6
                            color: "#475569"
                        }

                        // Row 1: Angle Hero + Steppers + Over/Under + Compensation
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 44
                            spacing: 6

                            Rectangle {
                                Layout.preferredWidth: 46
                                Layout.fillHeight: true
                                radius: 5
                                color: decAngleArea.containsMouse ? "#E2E8F0" : "#F1F5F9"
                                border.color: "#CBD5E1"
                                border.width: 1
                                opacity: root.overrideEnabled ? 0.45 : 1.0
                                Text { renderType: Text.NativeRendering; anchors.centerIn: parent; text: "−0.5°"; font.family: root.uiFont; font.weight: Font.DemiBold; font.pixelSize: 12; color: root.textPrimary }
                                MouseArea {
                                    id: decAngleArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    enabled: !root.overrideEnabled
                                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onClicked: root.setNumericValue("desiredBendAngle", Number(root.currentBend.desiredBendAngle || 90) - 0.5, 15, 170)
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: 6
                                color: root.charcoal
                                border.color: root.overrideEnabled ? "#64748B" : "#38BDF8"
                                border.width: 2
                                opacity: root.overrideEnabled ? 0.5 : 1.0

                                Text {
                                    renderType: Text.NativeRendering
                                    anchors.centerIn: parent
                                    text: numberText(root.currentBend.desiredBendAngle, 1, "90.0") + "°"
                                    font.bold: true
                                    font.pixelSize: 24
                                    font.family: root.monoFont
                                    color: "#FFFFFF"
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    enabled: !root.overrideEnabled
                                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onClicked: {
                                        if (!root.appState) return
                                        var t = { text: numberText(root.currentBend.desiredBendAngle, 1, "90.0") }
                                        root.appState.openOnScreenKeyboard(t, true, qsTr("DESIRED BEND ANGLE (15° - 170°)"), function(v) {
                                            root.setNumericValue("desiredBendAngle", v, 15, 170)
                                        })
                                    }
                                }
                            }

                            Rectangle {
                                Layout.preferredWidth: 46
                                Layout.fillHeight: true
                                radius: 5
                                color: incAngleArea.containsMouse ? "#E2E8F0" : "#F1F5F9"
                                border.color: "#CBD5E1"
                                border.width: 1
                                opacity: root.overrideEnabled ? 0.45 : 1.0
                                Text { renderType: Text.NativeRendering; anchors.centerIn: parent; text: "+0.5°"; font.family: root.uiFont; font.weight: Font.DemiBold; font.pixelSize: 12; color: root.textPrimary }
                                MouseArea {
                                    id: incAngleArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    enabled: !root.overrideEnabled
                                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onClicked: root.setNumericValue("desiredBendAngle", Number(root.currentBend.desiredBendAngle || 90) + 0.5, 15, 170)
                                }
                            }

                            Rectangle {
                                Layout.preferredWidth: 60
                                Layout.fillHeight: true
                                radius: 5
                                color: root.currentBend.angleCompensationReversed ? root.blue : root.amber
                                opacity: root.overrideEnabled ? 0.45 : 1.0
                                Text {
                                    renderType: Text.NativeRendering
                                    anchors.centerIn: parent
                                    text: root.currentBend.angleCompensationReversed ? qsTr("UNDER") : qsTr("OVER")
                                    font.family: root.uiFont
                                    font.weight: Font.DemiBold
                                    font.pixelSize: 11
                                    color: "#FFFFFF"
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    enabled: !root.overrideEnabled
                                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onClicked: root.setBendValue("angleCompensationReversed", !root.currentBend.angleCompensationReversed)
                                }
                            }

                            InputTile {
                                Layout.preferredWidth: 100
                                Layout.fillHeight: true
                                label: qsTr("COMP")
                                value: numberText(root.currentBend.angleCompensation, 1, "0.0") + "°"
                                unit: ""
                                editable: !root.overrideEnabled
                                onTriggered: {
                                    if (!root.appState) return
                                    var t = { text: numberText(root.currentBend.angleCompensation, 1, "0.0") }
                                    root.appState.openOnScreenKeyboard(t, true, qsTr("ANGLE COMPENSATION (0° - 90°)"), function(v) {
                                        root.setNumericValue("angleCompensation", v, 0, 90)
                                    })
                                }
                            }
                        }

                        // Row 2: 4 Crisp Workpiece & Clearance Inputs
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 54
                            spacing: 6

                            InputTile {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                label: qsTr("THICKNESS")
                                value: numberText(root.currentBend.materialThickness, 4, "0.0600")
                                unit: "in"
                                primary: true
                                editable: !root.overrideEnabled
                                onTriggered: {
                                    if (!root.appState) return
                                    var t = { text: numberText(root.currentBend.materialThickness, 4, "0.0600") }
                                    root.appState.openOnScreenKeyboard(t, true, qsTr("MATERIAL THICKNESS (0.01 - 2.5 IN)"), function(v) {
                                        root.setNumericValue("materialThickness", v, 0.01, 2.5)
                                    })
                                }
                            }

                            InputTile {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                label: qsTr("BEND LENGTH")
                                value: numberText(root.currentBend.bendWidth, 3, "12.000")
                                unit: "in"
                                primary: true
                                editable: true
                                onTriggered: {
                                    if (!root.appState) return
                                    var t = { text: numberText(root.currentBend.bendWidth, 3, "12.000") }
                                    root.appState.openOnScreenKeyboard(t, true, qsTr("BEND LENGTH (0.1 - 33.3 IN)"), function(v) {
                                        root.setNumericValue("bendWidth", v, 0.1, 33.3)
                                    })
                                }
                            }

                            InputTile {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                label: qsTr("PUNCH GAP")
                                value: numberText(root.currentBend.punchToMaterialClearance, 4, "0.0500")
                                unit: "in"
                                editable: true
                                onTriggered: {
                                    if (!root.appState) return
                                    var t = { text: numberText(root.currentBend.punchToMaterialClearance, 4, "0.0500") }
                                    root.appState.openOnScreenKeyboard(t, true, qsTr("PUNCH TO MATERIAL CLEARANCE"), function(v) {
                                        root.setNumericValue("punchToMaterialClearance", v, 0.01, 5.0)
                                    })
                                }
                            }

                            InputTile {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                label: qsTr("ADD. RETRACT")
                                value: numberText(root.currentBend.additionalRetractAfterBend, 4, "0.0000")
                                unit: "in"
                                editable: true
                                onTriggered: {
                                    if (!root.appState) return
                                    var t = { text: numberText(root.currentBend.additionalRetractAfterBend, 4, "0.0000") }
                                    root.appState.openOnScreenKeyboard(t, true, qsTr("ADDITIONAL RETRACT (0 - 3.75 IN)"), function(v) {
                                        root.setNumericValue("additionalRetractAfterBend", v, 0, 3.75)
                                    })
                                }
                            }
                        }
                    }
                }

                // CARD C: BACKGAUGE (Labels cleanly ABOVE input boxes like HTML!)
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 108
                    radius: 7
                    color: root.cardBg
                    border.color: root.cardBorderColor
                    border.width: 1

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 6

                        RowLayout {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 22
                            spacing: 8

                            Text {
                                renderType: Text.NativeRendering
                                text: qsTr("BACKGAUGE")
                                font.family: root.uiFont
                                font.weight: Font.DemiBold
                                font.pixelSize: 11
                                font.letterSpacing: 0.6
                                color: "#475569"
                            }
                            Rectangle {
                                Layout.preferredHeight: 20
                                Layout.preferredWidth: bgStatusTxt.implicitWidth + 12
                                radius: 4
                                color: root.backGaugeEnabled ? "#DCFCE7" : "#F1F5F9"
                                Text {
                                    id: bgStatusTxt
                                    renderType: Text.NativeRendering
                                    anchors.centerIn: parent
                                    text: root.backGaugeEnabled ? qsTr("MOVES TO STOP") : qsTr("DISABLED")
                                    font.family: root.uiFont
                                    font.weight: Font.DemiBold
                                    font.pixelSize: 10
                                    color: root.backGaugeEnabled ? "#166534" : "#64748B"
                                }
                            }
                            Item { Layout.fillWidth: true }

                            Rectangle {
                                width: 44; height: 22; radius: 11
                                color: root.backGaugeEnabled ? root.green : "#94A3B8"
                                Rectangle {
                                    width: 16; height: 16; radius: 8
                                    anchors.verticalCenter: parent.verticalCenter
                                    x: root.backGaugeEnabled ? (parent.width - 19) : 3
                                    color: "#FFFFFF"
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.setBendValue("backGaugeRefEdgeStopEnabled", !root.backGaugeEnabled)
                                }
                            }
                        }

                        // Labels Above Crisp Input Boxes (Exact HTML structure!)
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            spacing: 6
                            enabled: root.backGaugeEnabled
                            opacity: root.backGaugeEnabled ? 1.0 : 0.72

                            // Backgauge Profile
                            ColumnLayout {
                                Layout.preferredWidth: 152
                                Layout.fillHeight: true
                                spacing: 3
                                Text {
                                    renderType: Text.NativeRendering
                                    text: qsTr("BACKGAUGE PROFILE")
                                    font.family: root.uiFont
                                    font.bold: true
                                    font.pixelSize: 11
                                    color: root.textSecondary
                                }
                                Rectangle {
                                    objectName: "create-bend-stop-datum-field"
                                    readonly property bool menuOpen: bgProfileMenu.visible
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 36
                                    radius: 5
                                    color: "#FFFFFF"
                                    border.color: root.inputBorderColor
                                    border.width: 1

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 9
                                        anchors.rightMargin: 8
                                        Text {
                                            renderType: Text.NativeRendering
                                            text: root.stopDatumLabel(root.currentBend.backGaugeRefEdgeStop || "G54")
                                            font.bold: true
                                            font.pixelSize: 13
                                            font.family: root.monoFont
                                            color: root.textPrimary
                                            Layout.fillWidth: true
                                            elide: Text.ElideRight
                                        }
                                        Text { renderType: Text.NativeRendering; text: "▼"; font.pixelSize: 10; color: "#64748B" }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: bgProfileMenu.visible ? bgProfileMenu.close() : bgProfileMenu.open()
                                    }

                                    Menu {
                                        id: bgProfileMenu
                                        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutsideParent
                                        y: parent.height + 2
                                        width: Math.max(implicitWidth, parent.width)
                                        Repeater {
                                            model: root.backGaugeReferenceStopIds
                                            MenuItem {
                                                text: root.stopDatumLabel(modelData)
                                                onTriggered: root.setBendValue("backGaugeRefEdgeStop", modelData)
                                            }
                                        }
                                    }
                                }
                            }

                            // X Axis Stop
                            LabeledInputBox {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                label: qsTr("X AXIS STOP")
                                value: numberText(root.currentBend.backGaugeXPosition, 4, "0.0000")
                                unit: "in"
                                primary: true
                                editable: root.backGaugeEnabled
                                onTriggered: {
                                    if (!root.appState) return
                                    var t = { text: numberText(root.currentBend.backGaugeXPosition, 4, "0.0000") }
                                    root.appState.openOnScreenKeyboard(t, true, qsTr("BACK GAUGE X POSITION"), function(v) {
                                        root.setNumericValue("backGaugeXPosition", v)
                                    })
                                }
                            }

                            // R Elevation
                            LabeledInputBox {
                                Layout.preferredWidth: 98
                                Layout.fillHeight: true
                                label: qsTr("R ELEV.")
                                value: numberText(root.currentBend.backGaugeRPosition, 3, "0.000")
                                unit: "in"
                                editable: root.backGaugeEnabled
                                onTriggered: {
                                    if (!root.appState) return
                                    var t = { text: numberText(root.currentBend.backGaugeRPosition, 3, "0.000") }
                                    root.appState.openOnScreenKeyboard(t, true, qsTr("BACK GAUGE R ELEVATION"), function(v) {
                                        root.setNumericValue("backGaugeRPosition", v)
                                    })
                                }
                            }

                            // Speed
                            LabeledInputBox {
                                Layout.preferredWidth: 88
                                Layout.fillHeight: true
                                label: qsTr("SPEED")
                                value: numberText(root.currentBend.backGaugeJogSpeed, 0, "100")
                                unit: "IPM"
                                editable: root.backGaugeEnabled
                                onTriggered: {
                                    if (!root.appState) return
                                    var t = { text: numberText(root.currentBend.backGaugeJogSpeed, 0, "100") }
                                    root.appState.openOnScreenKeyboard(t, true, qsTr("BACK GAUGE JOG SPEED (1 - 500 IPM)"), function(v) {
                                        root.setNumericValue("backGaugeJogSpeed", v, 1, 500)
                                    })
                                }
                            }
                        }
                    }
                }

                // CARD D: PROGRAM NOTES (Single clean note box — no X/R note split)
                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: 7
                    color: root.cardBg
                    border.color: root.cardBorderColor
                    border.width: 1

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 6

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Text {
                                renderType: Text.NativeRendering
                                text: qsTr("PROGRAM NOTES")
                                font.family: root.uiFont
                                font.weight: Font.DemiBold
                                font.pixelSize: 11
                                font.letterSpacing: 0.6
                                color: "#475569"
                            }
                            Item { Layout.fillWidth: true }
                            Text {
                                renderType: Text.NativeRendering
                                text: qsTr("Tap text box to edit")
                                font.family: root.uiFont
                                font.pixelSize: 11
                                color: "#64748B"
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 5
                            color: notesArea.containsMouse ? "#F0F9FF" : "#FFFFFF"
                            border.color: notesArea.containsMouse ? root.blue : "#94A3B8"
                            border.width: 1
                            clip: true

                            Flickable {
                                anchors.fill: parent
                                anchors.margins: 8
                                contentWidth: width
                                contentHeight: notesText.implicitHeight
                                clip: true
                                boundsBehavior: Flickable.StopAtBounds

                                Text {
                                    id: notesText
                                    renderType: Text.NativeRendering
                                    width: parent.width
                                    text: (root.currentBend && root.currentBend.notes && String(root.currentBend.notes).trim().length > 0)
                                        ? root.currentBend.notes
                                        : qsTr("Tap here to write operator notes for this bend move...")
                                    font.family: root.uiFont
                                    font.pixelSize: 12
                                    lineHeight: 1.25
                                    color: (root.currentBend && root.currentBend.notes && String(root.currentBend.notes).trim().length > 0)
                                        ? root.textPrimary : "#64748B"
                                    wrapMode: Text.WordWrap
                                }
                            }

                            MouseArea {
                                id: notesArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (!root.appState) return
                                    var t = { text: (root.currentBend && root.currentBend.notes) ? root.currentBend.notes : "" }
                                    root.appState.openOnScreenKeyboard(t, false, qsTr("PROGRAM NOTES"), function(v) {
                                        root.setBendValue("notes", v)
                                    })
                                }
                            }
                        }
                    }
                }
            }

            // -----------------------------------------------------------------
            // RIGHT COLUMN (320 px): Blueprint + Calculated Result + Override
            // -----------------------------------------------------------------
            ColumnLayout {
                Layout.fillWidth: true
                Layout.minimumWidth: 280
                Layout.fillHeight: true
                spacing: 7

                // CARD 1: LIVE BLUEPRINT CAD / VERTICAL Y DIAGRAM (height: 186)
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 186
                    radius: 7
                    color: root.blueprintBg
                    border.color: root.darkBorder
                    border.width: 1
                    clip: true

                    ColumnLayout {
                        anchors.fill: parent
                        spacing: 0

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 28
                            color: "#0F172A"

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 6
                                spacing: 6

                                Text {
                                    renderType: Text.NativeRendering
                                    text: qsTr("LIVE PREVIEW")
                                    font.family: root.uiFont
                                    font.weight: Font.DemiBold
                                    font.pixelSize: 11
                                    font.letterSpacing: 0.6
                                    color: "#94A3B8"
                                }
                                Item { Layout.fillWidth: true }

                                Rectangle {
                                    Layout.preferredWidth: 152
                                    Layout.preferredHeight: 20
                                    radius: 4
                                    color: "#1E293B"
                                    border.color: "#334155"

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.margins: 1
                                        spacing: 1

                                        Rectangle {
                                            Layout.fillWidth: true
                                            Layout.fillHeight: true
                                            radius: 3
                                            color: root.previewMode === "TOOLING" ? root.blue : "transparent"
                                            Text {
                                                renderType: Text.NativeRendering
                                                anchors.centerIn: parent
                                                text: qsTr("TOOLING")
                                                font.family: root.uiFont
                                                font.weight: Font.DemiBold
                                                font.pixelSize: 10
                                                color: root.previewMode === "TOOLING" ? "#FFFFFF" : "#94A3B8"
                                            }
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: root.previewMode = "TOOLING"
                                            }
                                        }

                                        Rectangle {
                                            Layout.fillWidth: true
                                            Layout.fillHeight: true
                                            radius: 3
                                            color: root.previewMode === "VERTICAL" ? root.blue : "transparent"
                                            Text {
                                                renderType: Text.NativeRendering
                                                anchors.centerIn: parent
                                                text: qsTr("VERTICAL Y")
                                                font.family: root.uiFont
                                                font.weight: Font.DemiBold
                                                font.pixelSize: 10
                                                color: root.previewMode === "VERTICAL" ? "#FFFFFF" : "#94A3B8"
                                            }
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: root.previewMode = "VERTICAL"
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        Canvas {
                            id: blueprintCanvas
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            antialiasing: true

                            onPaint: {
                                var ctx = getContext("2d")
                                var w = width
                                var h = height
                                ctx.clearRect(0, 0, w, h)

                                ctx.strokeStyle = "#223143"
                                ctx.lineWidth = 1
                                for (var gx = 20; gx < w; gx += 20) {
                                    ctx.beginPath(); ctx.moveTo(gx, 0); ctx.lineTo(gx, h); ctx.stroke()
                                }
                                for (var gy = 20; gy < h; gy += 20) {
                                    ctx.beginPath(); ctx.moveTo(0, gy); ctx.lineTo(w, gy); ctx.stroke()
                                }

                                if (root.previewMode === "VERTICAL") {
                                    var xLine = 42
                                    ctx.strokeStyle = "#475569"
                                    ctx.lineWidth = 2
                                    ctx.beginPath(); ctx.moveTo(xLine, 14); ctx.lineTo(xLine, h - 14); ctx.stroke()

                                    var rows = [
                                        { y: 26, color: "#38BDF8", label: "SAFETY CLEAR", val: root.numberText(root.calculation.startSafetyClearance, 3, "—") + "\"" },
                                        { y: 60, color: "#A78BFA", label: "RETRACT AFTER", val: root.numberText(root.calculation.retractAfterBend, 3, "—") + "\"" },
                                        { y: 94, color: "#FACC15", label: "CLAMP POS", val: root.numberText(root.calculation.clampPosition, 3, "—") + "\"" },
                                        { y: 130, color: "#4ADE80", label: "FINAL BEND Y", val: root.numberText(root.calculation.inUseFinalBendPosition, 3, "—") + "\"" }
                                    ]
                                    for (var i = 0; i < rows.length; i++) {
                                        var r = rows[i]
                                        ctx.fillStyle = r.color
                                        ctx.beginPath(); ctx.arc(xLine, r.y, 4, 0, Math.PI * 2); ctx.fill()
                                        ctx.strokeStyle = r.color
                                        ctx.lineWidth = 1
                                        ctx.beginPath(); ctx.moveTo(xLine + 6, r.y); ctx.lineTo(w - 10, r.y); ctx.stroke()

                                        ctx.font = "bold 11px Consolas"
                                        ctx.fillStyle = "#CBD5E1"
                                        ctx.textAlign = "left"
                                        ctx.fillText(r.label, xLine + 12, r.y - 4)
                                        ctx.fillStyle = r.color
                                        ctx.textAlign = "right"
                                        ctx.fillText(r.val, w - 10, r.y - 4)
                                    }
                                    return
                                }

                                // Real catalog tooling (same DXF outlines the RUN canvas
                                // uses), scaled 1:1 with the material thickness.
                                var angle = Number(root.currentBend.desiredBendAngle || 90.0)
                                var vOpen = Number(root.currentDie.vdieOpeningInch || 0.472)
                                var thick = Math.max(0.005, Number(root.currentBend.materialThickness || 0.060))
                                var punchPoly = root.punchOutline()
                                var dieShape = root.dieOutline()
                                var punchH = Number(root.currentPunch.heightInch || 4.603)
                                var dieH = dieShape ? dieShape.height : Number(root.currentDie.heightInch || 1.870)
                                if (punchPoly) {
                                    punchH = 0
                                    for (var pi = 0; pi < punchPoly.length; pi++) punchH = Math.max(punchH, punchPoly[pi].y)
                                }
                                // Air-bend depth below the die top for the requested angle.
                                var halfA = Math.max(5, Math.min(89.5, angle * 0.5)) * Math.PI / 180
                                var depth = Math.min(dieH * 0.9, (vOpen * 0.5) / Math.tan(halfA))
                                var spanTop = punchH + thick - depth
                                var s = Math.min((h - 20) / (spanTop + dieH), (w - 20) / 4.2)
                                var cx = w * 0.45
                                var dieY = 10 + spanTop * s
                                function px(x) { return cx + x * s }
                                function py(y) { return dieY - y * s }
                                function drawPoly(poly, dx, dy, fill0, fill1, stroke) {
                                    ctx.beginPath()
                                    for (var k = 0; k < poly.length; k++) {
                                        var X = px(poly[k].x + dx), Y = py(poly[k].y + dy)
                                        if (k === 0) ctx.moveTo(X, Y); else ctx.lineTo(X, Y)
                                    }
                                    ctx.closePath()
                                    var g = ctx.createLinearGradient(0, py(dy + 1), 0, py(dy - 1))
                                    g.addColorStop(0, fill0); g.addColorStop(1, fill1)
                                    ctx.fillStyle = g
                                    ctx.fill()
                                    ctx.strokeStyle = stroke
                                    ctx.lineWidth = 1.4
                                    ctx.stroke()
                                }

                                // Die (top at y = 0)
                                if (dieShape) {
                                    var minX = Infinity, maxX = -Infinity
                                    for (var di = 0; di < dieShape.poly.length; di++) {
                                        minX = Math.min(minX, dieShape.poly[di].x)
                                        maxX = Math.max(maxX, dieShape.poly[di].x)
                                    }
                                    drawPoly(dieShape.poly, -(minX + maxX) * 0.5, 0, "#334155", "#1E293B", "#60A5FA")
                                } else {
                                    var hw = Math.max(vOpen, 1.0)
                                    drawPoly([{ x: -hw, y: 0 }, { x: -vOpen * 0.5, y: 0 }, { x: 0, y: -vOpen * 0.5 },
                                              { x: vOpen * 0.5, y: 0 }, { x: hw, y: 0 }, { x: hw, y: -dieH }, { x: -hw, y: -dieH }],
                                             0, 0, "#334155", "#1E293B", "#60A5FA")
                                }

                                // Bent sheet: outer vertex at -depth, legs rest on the V shoulders.
                                var legRise = (Math.PI - 2 * halfA) * 0.5
                                var leg = Math.max(vOpen * 1.4, 1.2, 56 / s)
                                var vy = -depth + thick * 0.5
                                ctx.beginPath()
                                ctx.moveTo(px(-Math.cos(legRise) * leg), py(vy + Math.sin(legRise) * leg))
                                ctx.lineTo(px(0), py(vy))
                                ctx.lineTo(px(Math.cos(legRise) * leg), py(vy + Math.sin(legRise) * leg))
                                ctx.strokeStyle = "#CBD5E1"
                                ctx.lineWidth = Math.max(2, thick * s)
                                ctx.lineJoin = "round"
                                ctx.lineCap = "butt"
                                ctx.stroke()

                                // Punch (tip on the inside of the bend)
                                var tipY = -depth + thick
                                if (punchPoly) {
                                    drawPoly(punchPoly, 0, tipY, "#475569", "#293548", "#F87171")
                                } else {
                                    drawPoly([{ x: -0.3, y: punchH }, { x: 0.3, y: punchH }, { x: 0.3, y: punchH * 0.7 },
                                              { x: 0.08, y: 0.4 }, { x: 0, y: 0 }, { x: -0.08, y: 0.4 }, { x: -0.3, y: punchH * 0.7 }],
                                             0, tipY, "#475569", "#293548", "#F87171")
                                }
                                var lx = px(-Math.cos(legRise) * leg), rx = px(Math.cos(legRise) * leg)
                                var ry = py(vy + Math.sin(legRise) * leg)
                                if (root.backGaugeEnabled) {
                                    ctx.fillStyle = "#0284C7"
                                    ctx.fillRect(rx + 4, ry - 7, 28, 14)
                                    ctx.strokeStyle = "#38BDF8"
                                    ctx.lineWidth = 1
                                    ctx.strokeRect(rx + 4, ry - 7, 28, 14)
                                    ctx.fillStyle = "#FFFFFF"
                                    ctx.font = "bold 10px Consolas"
                                    ctx.textAlign = "center"
                                    ctx.fillText("BG", rx + 18, ry + 3)
                                }

                                ctx.fillStyle = "rgba(15, 23, 42, 0.92)"
                                ctx.fillRect(10, 10, 56, 22)
                                ctx.strokeStyle = "#FACC15"
                                ctx.lineWidth = 1.2
                                ctx.strokeRect(10, 10, 56, 22)
                                ctx.fillStyle = "#FEF08A"
                                ctx.font = "bold 12px Consolas"
                                ctx.textAlign = "center"
                                ctx.fillText(angle.toFixed(1) + "°", 38, 25)

                                ctx.font = "bold 11px Consolas"
                                ctx.textAlign = "right"
                                ctx.fillStyle = "#60A5FA"
                                ctx.fillText("V " + vOpen.toFixed(3) + "\"", w - 10, 21)
                                ctx.fillStyle = "#CBD5E1"
                                ctx.fillText("t " + root.numberText(root.currentBend.materialThickness, 3, "0.060") + "\"", w - 10, 37)
                            }
                        }
                    }
                }

                // CARD 2: CALCULATED RESULT & MANUAL OVERRIDE
                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: 7
                    color: root.darkPanel
                    border.color: root.darkBorder
                    border.width: 1

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 6

                        // Final Ram Position Hero
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 44
                            radius: 5
                            color: root.overrideEnabled ? root.red : root.blue

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                Column {
                                    spacing: 1
                                    Text {
                                        renderType: Text.NativeRendering
                                        text: qsTr("FINAL RAM POSITION")
                                        font.family: root.uiFont
                                        font.weight: Font.DemiBold
                                        font.pixelSize: 11
                                        color: "#E0F2FE"
                                    }
                                    Text {
                                        renderType: Text.NativeRendering
                                        text: root.overrideEnabled ? qsTr("MANUAL OVERRIDE") : qsTr("CALCULATED TARGET")
                                        font.family: root.uiFont
                                        font.weight: Font.DemiBold
                                        font.pixelSize: 10
                                        color: "#FFFFFF"
                                    }
                                }
                                Item { Layout.fillWidth: true }
                                Text {
                                    renderType: Text.NativeRendering
                                    text: numberText(root.calculation.inUseFinalBendPosition, 3, "—") + "\""
                                    font.bold: true
                                    font.pixelSize: 20
                                    font.family: root.monoFont
                                    color: "#FFFFFF"
                                }
                            }
                        }

                        // Bend Tonnage + Verification
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 50
                            radius: 5
                            color: root.darkCard
                            border.color: root.activeWarnings.length > 0 ? (root.calculation.tonnageError ? root.red : root.amber) : root.darkBorder
                            border.width: 1

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 7
                                spacing: 3

                                RowLayout {
                                    Layout.fillWidth: true
                                    Text { renderType: Text.NativeRendering; text: qsTr("BEND TONNAGE"); font.family: root.uiFont; font.weight: Font.DemiBold; font.pixelSize: 11; color: "#94A3B8" }
                                    Item { Layout.fillWidth: true }
                                    Text {
                                        renderType: Text.NativeRendering
                                        text: numberText(root.calculation.bendTonnage, 1, "0.0") + " T / 25.0 T"
                                        font.bold: true
                                        font.pixelSize: 12
                                        font.family: root.monoFont
                                        color: root.calculation.tonnageError ? "#F87171" : (root.calculation.tonnageWarning ? "#FBBF24" : "#4ADE80")
                                    }
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 6
                                    radius: 3
                                    color: "#334155"
                                    Rectangle {
                                        width: Math.min(parent.width, Math.max(4, parent.width * (Number(root.calculation.bendTonnage || 0) / 25.0)))
                                        height: parent.height
                                        radius: 3
                                        color: root.calculation.tonnageError ? root.red : (root.calculation.tonnageWarning ? root.amber : root.green)
                                    }
                                }

                                Text {
                                    renderType: Text.NativeRendering
                                    Layout.fillWidth: true
                                    text: root.activeWarnings.length > 0 ? root.activeWarnings[0].text : qsTr("✓ GEOMETRY & TONNAGE VERIFIED")
                                    font.family: root.uiFont
                                    font.weight: Font.DemiBold
                                    font.pixelSize: 10
                                    elide: Text.ElideRight
                                    color: root.activeWarnings.length > 0 ? (root.calculation.tonnageError ? "#F87171" : "#FBBF24") : "#4ADE80"
                                }
                            }
                        }

                        // Compact Card Grid for ALL 5 Calculated Readouts (Matching HTML Proposal 1!)
                        GridLayout {
                            Layout.fillWidth: true
                            columns: 2
                            columnSpacing: 5
                            rowSpacing: 5

                            CalcMiniTile {
                                Layout.fillWidth: true
                                label: qsTr("Clamp Pos")
                                value: numberText(root.calculation.clampPosition, 3, "—") + "\""
                            }
                            CalcMiniTile {
                                Layout.fillWidth: true
                                label: qsTr("Safety Clear")
                                value: numberText(root.calculation.startSafetyClearance, 3, "—") + "\""
                            }
                            CalcMiniTile {
                                Layout.fillWidth: true
                                label: qsTr("Retract After")
                                value: numberText(root.calculation.retractAfterBend, 3, "—") + "\""
                            }
                            CalcMiniTile {
                                Layout.fillWidth: true
                                label: qsTr("Bend Stroke")
                                value: numberText(root.overrideEnabled ? root.calculation.overriddenTotalBendStroke : root.calculation.totalBendStroke, 4, "—") + "\""
                            }
                            CalcMiniTile {
                                Layout.columnSpan: 2
                                Layout.fillWidth: true
                                label: qsTr("Inside Bend Radius")
                                value: numberText(root.calculation.predictedInsideBendRadius, 4, "—") + " in"
                            }
                        }

                        Item { Layout.fillHeight: true }

                        // MANUAL RAM OVERRIDE
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 74
                            radius: 5
                            color: root.darkCard
                            border.color: root.overrideEnabled ? root.red : root.darkBorder
                            border.width: 1

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 7
                                spacing: 5

                                RowLayout {
                                    Layout.fillWidth: true
                                    Column {
                                        Text {
                                            renderType: Text.NativeRendering
                                            text: qsTr("MANUAL RAM OVERRIDE")
                                            font.family: root.uiFont
                                            font.weight: Font.DemiBold
                                            font.pixelSize: 11
                                            color: root.overrideEnabled ? "#FCA5A5" : "#FFFFFF"
                                        }
                                        Text {
                                            renderType: Text.NativeRendering
                                            text: root.overrideEnabled ? qsTr("Formula bypassed") : qsTr("Automatic formula active")
                                            font.family: root.uiFont
                                            font.pixelSize: 10
                                            color: "#94A3B8"
                                        }
                                    }
                                    Item { Layout.fillWidth: true }
                                    Rectangle {
                                        width: 42; height: 22; radius: 11
                                        color: root.overrideEnabled ? root.red : "#475569"
                                        Rectangle {
                                            width: 16; height: 16; radius: 8
                                            anchors.verticalCenter: parent.verticalCenter
                                            x: root.overrideEnabled ? (parent.width - 19) : 3
                                            color: "#FFFFFF"
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                var next = !root.overrideEnabled
                                                if (next) {
                                                    var calc = Number(root.calculation.calculatedFinalBendPosition)
                                                    if (!isFinite(calc)) return
                                                    root.setBendValue("overriddenFinalBendPosition", calc)
                                                }
                                                root.setBendValue("overrideFinalBendPositionEnabled", next)
                                            }
                                        }
                                    }
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 28
                                    radius: 4
                                    color: "#0F172A"
                                    border.color: root.overrideEnabled ? "#F87171" : "#475569"
                                    opacity: root.overrideEnabled ? 1.0 : 0.5

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 8
                                        anchors.rightMargin: 8
                                        Text {
                                            renderType: Text.NativeRendering
                                            text: qsTr("Forced Position")
                                            font.family: root.uiFont
                                            font.weight: Font.DemiBold
                                            font.pixelSize: 11
                                            color: "#94A3B8"
                                        }
                                        Item { Layout.fillWidth: true }
                                        Text {
                                            renderType: Text.NativeRendering
                                            text: numberText(root.machineRamPosition(root.currentBend.overriddenFinalBendPosition), 3, "—") + " in"
                                            font.bold: true
                                            font.pixelSize: 12
                                            font.family: root.monoFont
                                            color: "#FFFFFF"
                                        }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        enabled: root.overrideEnabled
                                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                        onClicked: {
                                            if (!root.appState) return
                                            var t = { text: numberText(root.machineRamPosition(root.currentBend.overriddenFinalBendPosition), 3, "0.000") }
                                            root.appState.openOnScreenKeyboard(t, true, qsTr("FORCED RAM POSITION"), function(v) {
                                                root.setNumericValue("overriddenFinalBendPosition", v)
                                            })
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
        // 3. BOTTOM ACTION BAR (height: 40)
        // =====================================================================
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 40
            spacing: 8

            ActionBtn {
                Layout.preferredWidth: 122
                label: root.editing ? qsTr("CANCEL") : qsTr("+ NEW BEND")
                bgColor: root.editing ? root.red : root.blue
                onTriggered: root.editing ? root.cancelEditing() : root.createNew()
            }

            ActionBtn {
                Layout.preferredWidth: 96
                label: qsTr("✓ SAVE")
                bgColor: root.green
                enabled: root.canSave
                onTriggered: root.saveEditing()
            }

            ActionBtn {
                Layout.preferredWidth: 108
                label: qsTr("DUPLICATE")
                bgColor: root.orange
                enabled: root.hasBends && !root.creatingNew
                onTriggered: root.duplicateCurrent()
            }

            ActionBtn {
                Layout.preferredWidth: 86
                label: qsTr("RESET")
                bgColor: root.slate
                enabled: root.editing && root.hasBends
                onTriggered: root.resetEditing()
            }

            Item { Layout.fillWidth: true }

            ActionBtn {
                Layout.preferredWidth: 230
                label: qsTr("↓ LOAD BEND INTO PROGRAM")
                bgColor: root.charcoal
                borderColor: "#475569"
                enabled: root.hasBends && !root.editing
                onTriggered: {
                    if (root.appState) {
                        root.appState.createBendAction("load",
                            root.currentBend.name || "Bend",
                            root.currentBend,
                            root.currentPunch,
                            root.currentDie,
                            root.currentMaterial,
                            Number(root.calculation.inUseFinalBendPosition),
                            Number(root.calculation.bendTonnage))
                    }
                }
            }
        }
    }

    // =========================================================================
    // REUSABLE COMPONENTS (Pixel-faithful to Proposal 1 HTML)
    // =========================================================================

    component ToolSelectorTile: Rectangle {
        id: tile
        property string category: "▼ PUNCH"
        property string toolName: ""
        property string specText: ""
        property color accent: root.red
        property var items: []
        property int currentIndex: 0
        readonly property bool menuOpen: tilePopup.visible
        signal selected(int index)

        radius: 5
        color: tileMouse.containsMouse || tilePopup.opened ? "#F0F9FF" : "#FFFFFF"
        border.color: tilePopup.opened || tileMouse.containsMouse ? accent : "#CBD5E1"
        border.width: 1

        ColumnLayout {
            anchors.fill: parent
            anchors.leftMargin: 9
            anchors.rightMargin: 8
            anchors.topMargin: 5
            anchors.bottomMargin: 5
            spacing: 2

            RowLayout {
                Layout.fillWidth: true
                spacing: 4
                Text {
                    renderType: Text.NativeRendering
                    text: tile.category
                    font.family: root.uiFont
                    font.bold: true
                    font.pixelSize: 11
                    color: tile.accent
                }
                Item { Layout.fillWidth: true }
                Text {
                    renderType: Text.NativeRendering
                    text: tile.specText
                    font.bold: true
                    font.pixelSize: 11
                    font.family: root.monoFont
                    color: root.textMuted
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 4
                Text {
                    renderType: Text.NativeRendering
                    Layout.fillWidth: true
                    text: tile.toolName
                    font.family: root.uiFont
                    font.bold: true
                    font.pixelSize: 12
                    color: root.textPrimary
                    elide: Text.ElideRight
                }
                Text {
                    renderType: Text.NativeRendering
                    text: tilePopup.opened ? "▲" : "▼"
                    font.pixelSize: 10
                    color: "#64748B"
                }
            }
        }

        MouseArea {
            id: tileMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: tilePopup.opened ? tilePopup.close() : tilePopup.open()
        }

        ToolPickerPopup {
            id: tilePopup
            y: tile.height + 2
            width: Math.max(tile.width, 280)
            category: tile.category
            accent: tile.accent
            items: tile.items
            currentIndex: tile.currentIndex
            onPicked: function(idx) { tile.selected(idx) }
        }
    }

    component ToolSelectorRow: Rectangle {
        id: rowSel
        property string category: "■ MATERIAL"
        property string toolName: ""
        property string specText: ""
        property color accent: root.green
        property var items: []
        property int currentIndex: 0
        readonly property bool menuOpen: rowPopup.visible
        signal selected(int index)

        radius: 5
        color: rowMouse.containsMouse || rowPopup.opened ? "#F0FDF4" : "#FFFFFF"
        border.color: rowPopup.opened || rowMouse.containsMouse ? accent : "#CBD5E1"
        border.width: 1

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 9
            anchors.rightMargin: 10
            spacing: 8

            Text {
                renderType: Text.NativeRendering
                text: rowSel.category
                font.family: root.uiFont
                font.bold: true
                font.pixelSize: 11
                color: rowSel.accent
            }
            Text {
                renderType: Text.NativeRendering
                Layout.fillWidth: true
                text: rowSel.toolName
                font.family: root.uiFont
                font.bold: true
                font.pixelSize: 12
                color: root.textPrimary
                elide: Text.ElideRight
            }
            Text {
                renderType: Text.NativeRendering
                text: rowSel.specText
                font.bold: true
                font.pixelSize: 11
                font.family: root.monoFont
                color: root.textMuted
            }
            Text {
                renderType: Text.NativeRendering
                text: rowPopup.opened ? "▲" : "▼"
                font.pixelSize: 10
                color: "#64748B"
            }
        }

        MouseArea {
            id: rowMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: rowPopup.opened ? rowPopup.close() : rowPopup.open()
        }

        ToolPickerPopup {
            id: rowPopup
            y: rowSel.height + 2
            width: rowSel.width
            category: rowSel.category
            accent: rowSel.accent
            items: rowSel.items
            currentIndex: rowSel.currentIndex
            onPicked: function(idx) { rowSel.selected(idx) }
        }
    }

    component ToolPickerPopup: Popup {
        id: picker
        property string category: "PUNCH"
        property color accent: root.blue
        property var items: []
        property int currentIndex: 0
        signal picked(int index)

        implicitHeight: Math.min(220, (pickerList.contentHeight > 0 ? pickerList.contentHeight : 160) + 8)
        padding: 4
        modal: false
        focus: true
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutsideParent

        background: Rectangle {
            radius: 6
            color: "#FFFFFF"
            border.color: picker.accent
            border.width: 2
        }

        contentItem: ListView {
            id: pickerList
            clip: true
            model: picker.items
            spacing: 2

            ScrollBar.vertical: ScrollBar {
                policy: ScrollBar.AsNeeded
                width: 6
                contentItem: Rectangle { radius: 3; color: "#94A3B8" }
            }

            delegate: Rectangle {
                width: ListView.view.width
                height: 44
                radius: 4
                color: index === picker.currentIndex ? Qt.alpha(picker.accent, 0.12) : (pItemMouse.containsMouse ? "#F1F5F9" : "transparent")
                border.color: index === picker.currentIndex ? picker.accent : "transparent"
                border.width: 1

                ColumnLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    anchors.topMargin: 4
                    anchors.bottomMargin: 4
                    spacing: 2

                    Text {
                        Layout.fillWidth: true
                        text: modelData.name || ("Tool " + (index + 1))
                        font.family: root.uiFont
                        font.bold: true
                        font.pixelSize: 12
                        color: index === picker.currentIndex ? picker.accent : root.textPrimary
                        elide: Text.ElideRight
                    }
                    Text {
                        Layout.fillWidth: true
                        text: {
                            if (picker.category.indexOf("PUNCH") >= 0)
                                return "H: " + Number(modelData.heightInch || 0).toFixed(3) + "\" · " + (modelData.punchAngleDegree ? modelData.punchAngleDegree + "°" : "") + " · " + (modelData.punchProfileType || "PUNCH")
                            if (picker.category.indexOf("DIE") >= 0)
                                return "V: " + Number(modelData.vdieOpeningInch || 0).toFixed(3) + "\" · H: " + Number(modelData.heightInch || 0).toFixed(3) + "\""
                            return "Tensile: " + (modelData.materialTensileStrengthPsi ? Math.round(modelData.materialTensileStrengthPsi / 1000) + "k PSI" : "60k PSI")
                        }
                        font.family: root.monoFont
                        font.pixelSize: 11
                        color: root.textSecondary
                        elide: Text.ElideRight
                    }
                }

                MouseArea {
                    id: pItemMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        picker.picked(index)
                        picker.close()
                    }
                }
            }
        }
    }

    component InputTile: Rectangle {
        id: inTile
        property string label: ""
        property string value: ""
        property string unit: ""
        property bool primary: false
        property bool editable: true
        signal triggered()

        radius: 5
        color: !editable ? "#F1F5F9" : (inMouse.containsMouse ? "#E0F2FE" : (primary ? root.primaryInputBg : root.inputBg))
        border.color: !editable ? "#E2E8F0" : (inMouse.containsMouse ? root.blue : (primary ? root.primaryInputBorder : root.inputBorderColor))
        border.width: 1
        opacity: editable ? 1.0 : 0.6

        ColumnLayout {
            anchors.fill: parent
            anchors.leftMargin: 8
            anchors.rightMargin: 8
            anchors.topMargin: 4
            anchors.bottomMargin: 4
            spacing: 1

            Text {
                renderType: Text.NativeRendering
                text: inTile.label
                font.family: root.uiFont
                font.bold: true
                font.pixelSize: 11
                color: inTile.primary ? "#0284C7" : "#64748B"
                elide: Text.ElideRight
                Layout.fillWidth: true
            }

            Row {
                spacing: 4
                Text {
                    renderType: Text.NativeRendering
                    text: inTile.value
                    font.bold: true
                    font.pixelSize: 13
                    font.family: root.monoFont
                    color: root.textPrimary
                    anchors.baseline: unitTxt.baseline
                }
                Text {
                    id: unitTxt
                    renderType: Text.NativeRendering
                    visible: inTile.unit.length > 0
                    text: inTile.unit
                    font.family: root.uiFont
                    font.bold: true
                    font.pixelSize: 11
                    color: "#64748B"
                }
            }
        }

        MouseArea {
            id: inMouse
            anchors.fill: parent
            hoverEnabled: true
            enabled: inTile.editable
            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: inTile.triggered()
        }
    }

    component LabeledInputBox: ColumnLayout {
        id: lBox
        property string label: ""
        property string value: ""
        property string unit: ""
        property bool primary: false
        property bool editable: true
        signal triggered()

        spacing: 3

        Text {
            renderType: Text.NativeRendering
            text: lBox.label
            font.family: root.uiFont
            font.bold: true
            font.pixelSize: 11
            color: lBox.primary ? "#0284C7" : root.textSecondary
            elide: Text.ElideRight
            Layout.fillWidth: true
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 36
            radius: 5
            color: !lBox.editable ? "#FFFFFF" : (lMouse.containsMouse ? "#E0F2FE" : (lBox.primary ? root.primaryInputBg : root.inputBg))
            border.color: !lBox.editable ? "#CBD5E1" : (lMouse.containsMouse ? root.blue : (lBox.primary ? root.primaryInputBorder : root.inputBorderColor))
            border.width: 1

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 8
                anchors.rightMargin: 7
                spacing: 3
                Text {
                    renderType: Text.NativeRendering
                    text: lBox.value
                    font.bold: true
                    font.pixelSize: 13
                    font.family: root.monoFont
                    color: root.textPrimary
                    Layout.fillWidth: true
                }
                Text {
                    renderType: Text.NativeRendering
                    text: lBox.unit
                    font.family: root.uiFont
                    font.bold: true
                    font.pixelSize: 11
                    color: "#64748B"
                }
            }

            MouseArea {
                id: lMouse
                anchors.fill: parent
                hoverEnabled: true
                enabled: lBox.editable
                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: lBox.triggered()
            }
        }
    }

    component CalcMiniTile: Rectangle {
        property string label: ""
        property string value: ""
        Layout.preferredHeight: 28
        radius: 4
        color: root.darkCard

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 8
            anchors.rightMargin: 8
            spacing: 4
            Text {
                renderType: Text.NativeRendering
                text: label
                font.family: root.uiFont
                font.pixelSize: 11
                color: "#94A3B8"
                elide: Text.ElideRight
                Layout.fillWidth: true
            }
            Text {
                renderType: Text.NativeRendering
                text: value
                font.bold: true
                font.pixelSize: 12
                font.family: root.monoFont
                color: "#F8FAFC"
            }
        }
    }

    component ActionBtn: Rectangle {
        id: aBtn
        property string label: ""
        property color bgColor: root.blue
        property color borderColor: "transparent"
        property bool enabled: true
        signal triggered()

        Layout.fillHeight: true
        radius: 5
        color: aBtn.enabled ? aBtn.bgColor : "#CBD5E1"
        border.color: aBtn.enabled ? aBtn.borderColor : "transparent"
        border.width: aBtn.borderColor !== "transparent" ? 1 : 0

        Text {
            anchors.centerIn: parent
            renderType: Text.NativeRendering
            text: aBtn.label
            font.family: root.uiFont
            font.bold: true
            font.pixelSize: 12
            color: aBtn.enabled ? "#FFFFFF" : "#64748B"
        }

        MouseArea {
            anchors.fill: parent
            enabled: aBtn.enabled
            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: aBtn.triggered()
        }
    }
}
