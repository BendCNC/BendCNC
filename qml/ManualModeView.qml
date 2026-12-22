pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic
import "core/Units.js" as Units

Item {
    id: root
    objectName: "manual-mode-view"
    property var appState: null
    property bool liveTuningOpen: false
    readonly property var liveTuningCaptureItem: liveTuningLoader.status === Loader.Ready
        && liveTuningLoader.item ? liveTuningLoader.item.contentItem : null

    onVisibleChanged: if (!visible) liveTuningOpen = false

    Loader {
        id: liveTuningLoader
        objectName: "manual-thc-live-loader"
        active: root.liveTuningOpen && root.visible
        sourceComponent: Component {
            ThcLiveTuningPanel {
                backend: root.appState ? root.appState.machineControl : null
                offline: !root.appState || root.appState.offlineSimulationEnabled
                approachSpeed: root.appState ? root.appState.bendRamSpeed : 0
                intendedVisible: root.visible && root.liveTuningOpen
                onClosed: root.liveTuningOpen = false
                Component.onCompleted: open()
            }
        }
    }

    readonly property bool metric: appState ? appState.metricUnits === true : false
    readonly property string lenUnit: metric ? "mm" : "in"

    function lenFmt(inches) {
        var n = Number(inches)
        if (!isFinite(n)) n = 0
        return metric ? (n * 25.4).toFixed(2) : n.toFixed(4)
    }

    function isLengthSetting(key) {
        return key === "manualModeSafetyPlaneClearance" || key === "manualModeStartRamPosition"
            || key === "manualModeEndRamPosition" || key === "manualModeMoveToPosition" || key === "jogStep"
    }

    function settingInput(key, value) {
        if (metric && isLengthSetting(key)) {
            var n = Number(value)
            return isFinite(n) ? String(n / 25.4) : value
        }
        return value
    }

    readonly property bool telemetryLive: appState ? appState.independentRamTelemetryAvailable === true : false
    readonly property bool manualEnabled: appState ? appState.manualModeEnabled === true : false
    readonly property bool controlsEnabled: appState ? appState.pressCanOperate : false
    readonly property bool settingsEnabled: appState && !appState.manualActivationPending
        && !appState.manualLeavePending && !appState.tonnageHoldActive
        && appState.manualModeState !== "DISABLE REQUIRED"

    // Hydraulic ceiling per ram; setManualSetting clamps to the same value.
    readonly property real maxTonnagePerRam: 12.5
    readonly property real currentTonnageLimit: appState ? appState.manualModeMaxTonnagePerRam : maxTonnagePerRam
    readonly property real currentJogStep: appState ? appState.manualJogStep : 0
    readonly property bool currentRepeatStroke: appState ? appState.manualRepeatStroke === true : false
    readonly property bool currentRepeatJog: appState ? appState.manualRepeatJog === true : false
    readonly property real currentHoldTarget: appState ? appState.tonnageHoldTarget : 1.0

    readonly property real valClearance: appState && isFinite(Number(appState.manualSafetyPlaneClearance))
        ? Number(appState.manualSafetyPlaneClearance) : 0.0500
    readonly property real valStartPos: appState && isFinite(Number(appState.manualStartRamPosition))
        ? Number(appState.manualStartRamPosition) : -1.0000
    readonly property real valEndPos: appState && isFinite(Number(appState.manualEndRamPosition))
        ? Number(appState.manualEndRamPosition) : -1.0001
    readonly property real valStrokeDist: appState && isFinite(Number(appState.manualStrokeDistance))
        ? Number(appState.manualStrokeDistance) : Math.abs(valEndPos - valStartPos)
    readonly property string manualStateText: appState ? appState.manualModeState : "DISABLED"

    // V11 Precision Palette Tokens
    readonly property color bgCanvas: "#E5E7EB"
    readonly property color headerDark: "#1E232A"
    readonly property color viewportDark: "#14181F"
    readonly property color cardBg: "#FFFFFF"
    readonly property color surfaceSoft: "#F8FAFC"
    readonly property color surfaceMuted: "#F1F5F9"
    readonly property color borderColor: "#CBD5E1"
    readonly property color hairlineColor: "#E2E8F0"
    readonly property color ink: "#0F172A"
    readonly property color inkSecondary: "#334155"
    readonly property color inkMuted: "#64748B"

    readonly property color blue: "#2D83B2"
    readonly property color blueDark: "#0369A1"
    readonly property color teal: "#1B7A5A"
    readonly property color green: "#15803D"
    readonly property color red: "#B91C1C"
    readonly property color amber: "#F59E0B"
    readonly property color amberDark: "#D97706"

    function openNumeric(field, title, settingKey) {
        if (!appState) return
        appState.openOnScreenKeyboard(field, true, title, function(value) {
            if (!appState.setManualSetting(settingKey, root.settingInput(settingKey, value)))
                field.text = root.settingText(settingKey)
        }, function() { field.text = root.settingText(settingKey) })
    }

    function settingText(key) {
        if (!appState) return "0.0000"
        if (key === "manualModeSafetyPlaneClearance") return lenFmt(appState.manualSafetyPlaneClearance)
        if (key === "manualModeStartRamPosition") return lenFmt(appState.manualStartRamPosition)
        if (key === "manualModeEndRamPosition") return lenFmt(appState.manualEndRamPosition)
        if (key === "manualModeMaxTonnagePerRam") return Number(appState.manualModeMaxTonnagePerRam).toFixed(1)
        if (key === "manualModeMoveToPosition") return lenFmt(appState.manualMoveToPosition)
        if (key === "jogStep") return lenFmt(appState.manualJogStep)
        return "0.0000"
    }

    function toggleNativeManualMode() {
        if (!appState)
            return
        if (appState.manualModeEnabled || appState.manualActivationPending) {
            appState.deactivateManualMode()
            return
        }
        if (appState.safetyPopupsEnabled) {
            appState.showConfirmation(
                qsTr("WARNING: MANUAL MODE ACTIVATION"),
                qsTr("Manual mode permits direct ram movement. Verify the temporary tonnage limit, safety clearance, tooling, workpiece, and machine area. Only trained operators may proceed."),
                function() { appState.activateManualMode() },
                function() {})
            appState.popupButtonText = qsTr("I UNDERSTAND & AGREE")
            return
        }
        appState.activateManualMode()
    }

    // Main Industrial Canvas
    Rectangle {
        anchors.fill: parent
        radius: 7
        color: root.bgCanvas
        clip: true

        ColumnLayout {
            anchors.fill: parent
            spacing: 0

            // =================================================================
            // 1. DARK PRECISION COMMAND HEADER (52 px) with semantic state bar
            // =================================================================
            Rectangle {
                objectName: "manual-mode-state-view ManualModeStateView"
                Layout.fillWidth: true
                Layout.preferredHeight: 52
                Layout.minimumHeight: 52
                Layout.maximumHeight: 52
                color: root.headerDark

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    anchors.bottomMargin: 2
                    spacing: 10

                    Rectangle {
                        Layout.preferredWidth: 30; Layout.preferredHeight: 30; radius: 6
                        color: root.blue
                        Text {
                            anchors.centerIn: parent
                            renderType: Text.NativeRendering
                            text: "\u21C5"
                            color: "#FFFFFF"
                            font.bold: true
                            font.pixelSize: 16
                        }
                    }

                    ColumnLayout {
                        spacing: 0
                        Text {
                            renderType: Text.NativeRendering
                            text: qsTr("MANUAL CONTROL")
                            color: "#FFFFFF"
                            font.family: "Segoe UI"
                            font.bold: true
                            font.pixelSize: 14
                            font.letterSpacing: 0.4
                        }
                        Text {
                            renderType: Text.NativeRendering
                            text: qsTr("Direct Hydraulic Ram Control & Machine Service")
                            color: "#94A3B8"
                            font.family: "Segoe UI"
                            font.pixelSize: 10
                        }
                    }

                    Item { Layout.fillWidth: true }

                    // Live Machine / Manual State Pill
                    Rectangle {
                        Layout.preferredWidth: 200
                        Layout.minimumWidth: 200
                        Layout.maximumWidth: 200
                        Layout.preferredHeight: 38
                        radius: 6
                        color: root.viewportDark
                        border.color: root.manualStateText === "ENABLED" ? "#22C55E"
                            : (root.manualStateText === "DISABLED" ? "#475569" : "#F59E0B")
                        border.width: 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 8
                            spacing: 7
                            Rectangle {
                                Layout.preferredWidth: 8; Layout.preferredHeight: 8; radius: 4
                                color: root.manualStateText === "ENABLED" ? "#4ADE80"
                                    : (root.manualStateText === "DISABLED" ? "#64748B" : "#FBBF24")
                            }
                            Text {
                                objectName: "manual-mode-state"
                                renderType: Text.NativeRendering
                                text: root.manualStateText
                                color: root.manualStateText === "ENABLED" ? "#86EFAC"
                                    : (root.manualStateText === "DISABLED" ? "#CBD5E1" : "#FDE68A")
                                font.family: "Consolas"
                                font.bold: true
                                font.pixelSize: 12
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                wrapMode: Text.WordWrap
                                fontSizeMode: Text.Fit
                                minimumPixelSize: 9
                            }
                        }
                    }

                    // Primary Enable / Disable Manual Safety Toggle
                    SolidBtn {
                        objectName: "button-enable-manual-machine"
                        Layout.preferredWidth: 156
                        Layout.minimumWidth: 156
                        Layout.maximumWidth: 156
                        Layout.preferredHeight: 38
                        label: root.appState && (root.appState.manualModeEnabled || root.appState.manualActivationPending)
                            ? qsTr("DISABLE MANUAL") : qsTr("ENABLE MANUAL")
                        fillColor: root.manualEnabled ? root.red : root.green
                        enabled: root.appState ? !root.appState.manualLeavePending
                            && !root.appState.tonnageHoldActive
                            && !root.appState.contactProfileActive : false
                        onClicked: root.toggleNativeManualMode()
                    }
                }

                // Subtle semantic armed-state accent line at bottom of header
                Rectangle {
                    anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                    height: 2
                    color: root.manualStateText === "ENABLED" ? "#22C55E"
                        : (root.manualStateText === "DISABLED" ? "#334155" : "#F59E0B")
                }
            }

            // =================================================================
            // 2. TWO-COLUMN PRECISION CARD GRID (570 px usable height)
            // =================================================================
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.margins: 8
                spacing: 8

                // -------------------------------------------------------------
                // LEFT COLUMN: Tonnage Limit (92) + Pedal Stroke Cockpit (324) + Service Row (138) = 554 + 16 = 570 px
                // -------------------------------------------------------------
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredWidth: 1
                    spacing: 8

                    // CARD L1: TEMPORARY TONNAGE LIMIT (92 px)
                    PrecisionCard {
                        objectName: "panel-set-temp-tonnage-limit"
                        Layout.preferredHeight: 92
                        Layout.minimumHeight: 92
                        Layout.maximumHeight: 92
                        title: qsTr("TEMPORARY TONNAGE LIMIT")
                        accentDot: root.blue
                        headerRightText: root.currentTonnageLimit.toFixed(1) + " / " + root.maxTonnagePerRam.toFixed(1) + " T"
                        headerRightColor: root.blueDark

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 10
                            anchors.topMargin: 7
                            anchors.bottomMargin: 7
                            spacing: 12

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 4
                                Text {
                                    renderType: Text.NativeRendering
                                    text: qsTr("Max tonnage / ram")
                                    color: root.ink
                                    font.family: "Segoe UI"
                                    font.bold: true
                                    font.pixelSize: 13
                                }
                                // Sleek Tonnage Ceiling Gauge with Scale Ticks
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2
                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 7
                                        radius: 4
                                        color: "#E2E8F0"
                                        Rectangle {
                                            anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom
                                            width: Math.max(8, Math.min(parent.width, parent.width * (root.currentTonnageLimit / root.maxTonnagePerRam)))
                                            radius: 4
                                            color: root.currentTonnageLimit > 0.8 * root.maxTonnagePerRam ? root.amberDark : root.blue
                                        }
                                        // Mid-scale hairline notch
                                        Rectangle {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            anchors.top: parent.top; anchors.bottom: parent.bottom
                                            width: 1; color: "#FFFFFF"; opacity: 0.7
                                        }
                                    }
                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text { renderType: Text.NativeRendering; text: "0 T"; color: root.inkMuted; font.family: "Consolas"; font.pixelSize: 9 }
                                        Item { Layout.fillWidth: true }
                                        Text { renderType: Text.NativeRendering; text: (root.maxTonnagePerRam / 2).toFixed(2) + " T"; color: root.inkMuted; font.family: "Consolas"; font.pixelSize: 9 }
                                        Item { Layout.fillWidth: true }
                                        Text { renderType: Text.NativeRendering; text: root.maxTonnagePerRam.toFixed(1) + " T"; color: root.inkMuted; font.family: "Consolas"; font.pixelSize: 9 }
                                    }
                                }
                            }

                            PrecisionNumericInput {
                                objectName: "manual-setting-manualModeMaxTonnagePerRam"
                                Layout.preferredWidth: 112
                                Layout.preferredHeight: 40
                                formattedValue: root.settingText("manualModeMaxTonnagePerRam")
                                settingKey: "manualModeMaxTonnagePerRam"
                                unit: qsTr("T")
                            }
                        }
                    }

                    // CARD L2: GRAPHICAL PEDAL STROKE OPERATION COCKPIT (324 px)
                    PrecisionCard {
                        objectName: "panel-manual-stroke-operation"
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.minimumHeight: 300
                        title: qsTr("PEDAL STROKE OPERATION")
                        accentDot: root.green
                        headerRightText: qsTr("\u0394 ") + root.lenFmt(root.valStrokeDist) + " " + root.lenUnit
                        headerRightColor: root.blueDark

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 9
                            spacing: 8

                            // Top Split: Left Dark Vertical Ram Visualizer + Right Precision Parameter Stack
                            RowLayout {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                spacing: 8

                                // LEFT (106 px): LIVE VERTICAL RAM STROKE SCHEMATIC (harmonized with Create Bend dark preview!)
                                Rectangle {
                                    Layout.preferredWidth: 106
                                    Layout.minimumWidth: 106
                                    Layout.maximumWidth: 106
                                    Layout.fillHeight: true
                                    radius: 7
                                    color: root.viewportDark
                                    border.color: "#334155"
                                    border.width: 1
                                    clip: true

                                    Canvas {
                                        id: strokeDiagramCanvas
                                        anchors.fill: parent
                                        readonly property real yClr: 64
                                        readonly property real yStart: 114
                                        readonly property real yEnd: Math.max(yStart + 42,
                                            Math.min(height - 46, yStart + 46 + Math.min(28, strokeVal * 18)))
                                        component MapLabel: Text {
                                            anchors.right: parent.right
                                            anchors.rightMargin: 8
                                            renderType: Text.NativeRendering
                                            font.family: "Consolas"
                                            font.bold: true
                                            font.pixelSize: 9
                                        }
                                        MapLabel { anchors.right: undefined; anchors.horizontalCenter: parent.horizontalCenter; y: 7; text: qsTr("RAM TRAVEL"); color: "#64748B" }
                                        MapLabel { y: Math.round(strokeDiagramCanvas.yClr - 2 - height); text: "CLR"; color: "#4ADE80" }
                                        MapLabel { y: Math.round(strokeDiagramCanvas.yStart - 2 - height); text: qsTr("START"); color: "#38BDF8" }
                                        MapLabel { y: Math.round(strokeDiagramCanvas.yEnd - 2 - height); text: qsTr("END"); color: "#FBBF24" }
                                        MapLabel {
                                            anchors.right: undefined
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            y: Math.round(strokeDiagramCanvas.height - 10 - height / 2)
                                            text: "\u0394 " + root.lenFmt(strokeDiagramCanvas.strokeVal) + (root.metric ? "mm" : "\"")
                                            color: "#38BDF8"
                                            font.pixelSize: 10
                                        }
                                        property real strokeVal: root.valStrokeDist
                                        onStrokeValChanged: requestPaint()
                                        onWidthChanged: requestPaint()
                                        onHeightChanged: requestPaint()

                                        onPaint: {
                                            var ctx = getContext("2d")
                                            ctx.reset()
                                            var w = width, h = height

                                            // Subtle engineering grid
                                            ctx.strokeStyle = "rgba(148, 163, 184, 0.08)"
                                            ctx.lineWidth = 1
                                            for (var gx = 16; gx < w; gx += 16) { ctx.beginPath(); ctx.moveTo(gx, 0); ctx.lineTo(gx, h); ctx.stroke() }
                                            for (var gy = 16; gy < h; gy += 16) { ctx.beginPath(); ctx.moveTo(0, gy); ctx.lineTo(w, gy); ctx.stroke() }

                                            var yTopRam = 26

                                            // Punch / Ram Silhouette coming down to Clearance Plane
                                            var cx = w * 0.44
                                            ctx.fillStyle = "#476282"
                                            ctx.strokeStyle = "#7BA0C7"
                                            ctx.lineWidth = 1.2
                                            ctx.beginPath()
                                            ctx.moveTo(cx - 14, yTopRam)
                                            ctx.lineTo(cx + 14, yTopRam)
                                            ctx.lineTo(cx + 14, yClr - 16)
                                            ctx.lineTo(cx + 3, yClr - 2)
                                            ctx.lineTo(cx - 3, yClr - 2)
                                            ctx.lineTo(cx - 14, yClr - 16)
                                            ctx.closePath()
                                            ctx.fill(); ctx.stroke()

                                            // Shaded Approach Zone (CLR -> START)
                                            ctx.fillStyle = "rgba(56, 189, 248, 0.08)"
                                            ctx.fillRect(10, yClr, w - 20, yStart - yClr)

                                            // Shaded Active Bend Stroke Zone (START -> END)
                                            ctx.fillStyle = "rgba(245, 158, 11, 0.16)"
                                            ctx.fillRect(10, yStart, w - 20, yEnd - yStart)

                                            // 1. CLEARANCE PLANE (Green dashed)
                                            ctx.save()
                                            ctx.setLineDash([4, 3])
                                            ctx.strokeStyle = "#4ADE80"
                                            ctx.lineWidth = 1.6
                                            ctx.beginPath(); ctx.moveTo(8, yClr); ctx.lineTo(w - 8, yClr); ctx.stroke()
                                            ctx.restore()

                                            // 2. START POSITION (Precision Cyan/Blue)
                                            ctx.strokeStyle = "#38BDF8"
                                            ctx.lineWidth = 1.8
                                            ctx.beginPath(); ctx.moveTo(8, yStart); ctx.lineTo(w - 8, yStart); ctx.stroke()

                                            // 3. END POSITION (Amber/Red solid)
                                            ctx.strokeStyle = "#F59E0B"
                                            ctx.lineWidth = 2.2
                                            ctx.beginPath(); ctx.moveTo(8, yEnd); ctx.lineTo(w - 8, yEnd); ctx.stroke()

                                            // Center vertical travel arrow (CLR -> START -> END)
                                            ctx.strokeStyle = "#94A3B8"; ctx.lineWidth = 1.4
                                            ctx.beginPath(); ctx.moveTo(cx, yClr + 2); ctx.lineTo(cx, yEnd - 4); ctx.stroke()
                                            // Arrowhead at END
                                            ctx.fillStyle = "#F59E0B"
                                            ctx.beginPath()
                                            ctx.moveTo(cx, yEnd - 1)
                                            ctx.lineTo(cx - 5, yEnd - 9)
                                            ctx.lineTo(cx + 5, yEnd - 9)
                                            ctx.closePath(); ctx.fill()

                                            // V-Die Schematic Silhouette below END
                                            var dieTop = yEnd + 4
                                            var dieBot = h - 22
                                            if (dieBot > dieTop + 8) {
                                                ctx.fillStyle = "#8C7D6B"
                                                ctx.strokeStyle = "#B4A38A"
                                                ctx.lineWidth = 1
                                                ctx.beginPath()
                                                ctx.moveTo(cx - 24, dieTop)
                                                ctx.lineTo(cx - 9, dieTop)
                                                ctx.lineTo(cx, dieTop + 12)
                                                ctx.lineTo(cx + 9, dieTop)
                                                ctx.lineTo(cx + 24, dieTop)
                                                ctx.lineTo(cx + 24, dieBot)
                                                ctx.lineTo(cx - 24, dieBot)
                                                ctx.closePath()
                                                ctx.fill(); ctx.stroke()
                                            }

                                            // Bottom delta pill
                                            ctx.fillStyle = "#0F172A"
                                            ctx.fillRect(0, h - 20, w, 20)
                                            ctx.strokeStyle = "#334155"; ctx.lineWidth = 1
                                            ctx.beginPath(); ctx.moveTo(0, h - 20); ctx.lineTo(w, h - 20); ctx.stroke()
                                        }
                                    }
                                }

                                // RIGHT (~290 px): 3 Color-Coded Precision Rows + Computed Stroke Strip
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    spacing: 6

                                    StrokeParamRow {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        accentColor: "#22C55E"
                                        tagText: "CLR"
                                        title: qsTr("Safety clearance")
                                        caption: qsTr("Above start plane")
                                        settingKey: "manualModeSafetyPlaneClearance"
                                        formattedValue: root.settingText("manualModeSafetyPlaneClearance")
                                        unit: root.lenUnit
                                        fieldObjectName: "manual-setting-safety-clearance"
                                    }

                                    StrokeParamRow {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        accentColor: "#2D83B2"
                                        tagText: "STR"
                                        title: qsTr("Start ram pos")
                                        caption: qsTr("Machine coord")
                                        settingKey: "manualModeStartRamPosition"
                                        formattedValue: root.settingText("manualModeStartRamPosition")
                                        unit: root.lenUnit
                                        fieldObjectName: "manual-setting-start-position"
                                    }

                                    StrokeParamRow {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        accentColor: "#D97706"
                                        tagText: "END"
                                        title: qsTr("End ram pos")
                                        caption: qsTr("Bottom target")
                                        settingKey: "manualModeEndRamPosition"
                                        formattedValue: root.settingText("manualModeEndRamPosition")
                                        unit: root.lenUnit
                                        fieldObjectName: "manual-setting-end-position"
                                    }

                                    // Computed Read-Only Stroke Distance Row
                                    Rectangle {
                                        objectName: "measurement-text-field disabled"
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 38
                                        Layout.minimumHeight: 38
                                        Layout.maximumHeight: 38
                                        radius: 6
                                        color: "#F0F9FF"
                                        border.color: "#BAE6FD"
                                        border.width: 1

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 10
                                            anchors.rightMargin: 10
                                            spacing: 6
                                            ColumnLayout {
                                                Layout.fillWidth: true
                                                spacing: 0
                                                Text { renderType: Text.NativeRendering; text: qsTr("Stroke distance"); color: root.blueDark; font.family: "Segoe UI"; font.bold: true; font.pixelSize: 11 }
                                                Text { renderType: Text.NativeRendering; text: qsTr("Auto Start \u2192 End"); color: "#0284C7"; font.pixelSize: 9 }
                                            }
                                            Text {
                                                renderType: Text.NativeRendering
                                                text: root.lenFmt(root.valStrokeDist) + " " + root.lenUnit
                                                color: root.blueDark
                                                font.family: "Consolas"
                                                font.bold: true
                                                font.pixelSize: 14
                                            }
                                        }
                                    }
                                }
                            }

                            // Bottom Action Bar: Repeat Toggle + Primary Run Pedal Stroke CTA
                            RowLayout {
                                Layout.fillWidth: true
                                Layout.minimumHeight: 46
                                Layout.preferredHeight: 46
                                Layout.maximumHeight: 46
                                spacing: 8

                                PillToggleButton {
                                    objectName: "manual-repeat-stroke"
                                    Layout.preferredWidth: 122
                                    Layout.minimumWidth: 122
                                    Layout.maximumWidth: 122
                                    Layout.fillHeight: true
                                    label: qsTr("REPEAT")
                                    checked: root.currentRepeatStroke
                                    onClicked: if (root.appState) root.appState.manualAction("toggle-repeat-stroke")
                                }

                                SolidBtn {
                                    objectName: "button-run-manual-stroke"
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    label: qsTr("\u25B6  RUN PEDAL STROKE")
                                    detail: qsTr("Foot pedal controlled cycle")
                                    fillColor: root.green
                                    enabled: root.controlsEnabled
                                    onClicked: if (root.appState) root.appState.manualAction("stroke")
                                }
                            }
                        }
                    }

                    // ROW L3: CALIBRATION & MEASURE + BLEED HYDRAULICS (138 px)
                    RowLayout {
                        objectName: "manual-measurement-menu manual-service-menu"
                        Layout.fillWidth: true
                        Layout.preferredHeight: 138
                        Layout.minimumHeight: 138
                        Layout.maximumHeight: 138
                        spacing: 8

                        // L3a: Calibration & Measure
                        PrecisionCard {
                            objectName: "manual-calibration-card"
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Layout.preferredWidth: 11
                            title: qsTr("CALIBRATION & MEASURE")
                            accentDot: root.blue

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 8
                                spacing: 7

                                readonly property bool calibrated: root.appState && root.appState.manualDieTopCalibrationValid

                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 30
                                    radius: 5
                                    color: parent.calibrated ? "#ECFDF5" : root.surfaceSoft
                                    border.color: parent.calibrated ? "#86EFAC" : root.hairlineColor
                                    border.width: 1
                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 8; anchors.rightMargin: 8
                                        spacing: 6
                                        Rectangle {
                                            Layout.preferredWidth: 7; Layout.preferredHeight: 7; radius: 4
                                            color: parent.parent.parent.calibrated ? "#16A34A" : "#64748B"
                                        }
                                        Text {
                                            Layout.fillWidth: true
                                            renderType: Text.NativeRendering
                                            text: parent.parent.parent.calibrated
                                                ? qsTr("Die top: %1 \u00B7 Calibrated").arg(Units.len(root.appState.manualDieTopCalibration, root.metric, 4))
                                                : qsTr("Datum: Not set \u00B7 Ready")
                                            color: parent.parent.parent.calibrated ? "#15803D" : root.inkSecondary
                                            font.bold: true
                                            font.pixelSize: 11
                                            elide: Text.ElideRight
                                        }
                                    }
                                }

                                Text {
                                    id: calDetailTxt
                                    objectName: "manual-calibration-card-detail"
                                    visible: text.length > 0
                                    Layout.fillWidth: true
                                    renderType: Text.NativeRendering
                                    text: {
                                        if (!root.appState) return ""
                                        var parts = []
                                        if (root.appState.manualDieTopCalibrationValid && root.appState.manualCalibrationReferenceThickness > 0)
                                            parts.push(qsTr("Ref %1").arg(Units.len(root.appState.manualCalibrationReferenceThickness, root.metric, 4)))
                                        if (root.appState.measuredMaterialThicknessValid)
                                            parts.push(qsTr("Prog t %1").arg(Units.len(root.appState.measuredMaterialThickness, root.metric, 4)))
                                        if (root.appState.measuredThicknessOverrideActive)
                                            parts.push(qsTr("OVERRIDE ON"))
                                        return parts.join(" \u00B7 ")
                                    }
                                    color: root.inkMuted
                                    font.pixelSize: 10
                                    elide: Text.ElideRight
                                }

                                Item { Layout.fillHeight: true }

                                RowLayout {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 40
                                    spacing: 6
                                    SolidBtn {
                                        objectName: "button-die-top-calibration"
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        label: qsTr("CALIBRATE")
                                        fillColor: root.blue
                                        fontSize: 11
                                        onClicked: if (root.appState) root.appState.openManualMeasurement("CALIBRATION")
                                    }
                                    SolidBtn {
                                        objectName: "button-piece-measurement"
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        label: qsTr("MEASURE")
                                        fillColor: root.teal
                                        fontSize: 11
                                        onClicked: if (root.appState) root.appState.openManualMeasurement("MEASUREMENT")
                                    }
                                }
                            }
                        }

                        // L3b: Bleed Hydraulics
                        PrecisionCard {
                            objectName: "manual-bleed-card"
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Layout.preferredWidth: 9
                            title: qsTr("BLEED HYDRAULICS")
                            accentDot: root.amberDark

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 8
                                spacing: 7

                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 30
                                    radius: 5
                                    color: "#FFFBEB"
                                    border.color: "#FDE68A"
                                    border.width: 1
                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 8; anchors.rightMargin: 8
                                        spacing: 6
                                        Rectangle { Layout.preferredWidth: 7; Layout.preferredHeight: 7; radius: 4; color: root.amberDark }
                                        Text {
                                            Layout.fillWidth: true
                                            renderType: Text.NativeRendering
                                            text: qsTr("Dual cylinder purge")
                                            color: "#92400E"
                                            font.bold: true
                                            font.pixelSize: 11
                                            elide: Text.ElideRight
                                        }
                                    }
                                }

                                Item { Layout.fillHeight: true }

                                SolidBtn {
                                    objectName: "button-open-bleed-hydraulics"
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 40
                                    label: qsTr("OPEN WIZARD")
                                    fillColor: root.amberDark
                                    fontSize: 11
                                    onClicked: if (root.appState) root.appState.toolbarAction("bleed")
                                }
                            }
                        }
                    }
                }

                // -------------------------------------------------------------
                // RIGHT COLUMN: Tonnage Hold (92) + Jog Step (212) + Move To (96) + PID (64) + Continuous (74) = 538 + 32 = 570 px
                // -------------------------------------------------------------
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredWidth: 1
                    spacing: 8

                    // CARD R1: CONSTANT TONNAGE HOLD (92 px — aligned with Temporary Tonnage Limit!)
                    PrecisionCard {
                        objectName: "panel-tonnage-hold panel-tonnage-hold-compact"
                        Layout.preferredHeight: 92
                        Layout.minimumHeight: 92
                        Layout.maximumHeight: 92
                        title: qsTr("CONSTANT TONNAGE HOLD")
                        accentDot: root.teal
                        showLiveTonnage: true

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            anchors.topMargin: 8
                            anchors.bottomMargin: 8
                            spacing: 6

                            // Target Input (locked 112px)
                            RowLayout {
                                Layout.fillWidth: false
                                Layout.minimumWidth: 112
                                Layout.preferredWidth: 112
                                Layout.maximumWidth: 112
                                spacing: 5
                                Text {
                                    renderType: Text.NativeRendering
                                    text: qsTr("Target")
                                    color: root.inkSecondary
                                    font.bold: true
                                    font.pixelSize: 12
                                }
                                TextField {
                                    id: holdTarget
                                    objectName: "tonnage-hold-target"
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 64
                                    Layout.preferredHeight: 40
                                    font.family: "Consolas"
                                    font.pixelSize: 14
                                    font.bold: true
                                    color: root.ink
                                    property string formattedValue: root.currentHoldTarget.toFixed(1)
                                    Binding {
                                        target: holdTarget
                                        property: "text"
                                        value: holdTarget.formattedValue
                                        when: !holdTarget.activeFocus
                                        restoreMode: Binding.RestoreBindingOrValue
                                    }
                                    readOnly: !root.settingsEnabled
                                    horizontalAlignment: TextInput.AlignRight
                                    verticalAlignment: TextInput.AlignVCenter
                                    rightPadding: 20
                                    background: Rectangle {
                                        radius: 6
                                        color: holdTarget.readOnly ? root.surfaceMuted : "#FFFFFF"
                                        border.color: holdTarget.activeFocus ? root.blue : root.borderColor
                                        border.width: holdTarget.activeFocus ? 2 : 1
                                        Text {
                                            anchors.right: parent.right
                                            anchors.rightMargin: 6
                                            anchors.verticalCenter: parent.verticalCenter
                                            renderType: Text.NativeRendering
                                            text: qsTr("T")
                                            color: root.inkMuted
                                            font.family: "Consolas"
                                            font.pixelSize: 12
                                            font.bold: true
                                        }
                                    }
                                    TapHandler {
                                        acceptedButtons: Qt.LeftButton
                                        onTapped: if (!holdTarget.readOnly && root.appState) {
                                            holdTarget.focus = true
                                            root.appState.openOnScreenKeyboard(holdTarget, true,
                                                qsTr("ENTER TARGET TONNAGE"), function(value) {
                                                    var t = Number(value)
                                                    if (isFinite(t)) root.appState.tonnageHoldTarget = Math.max(0.5, Math.min(24.0, t))
                                                    holdTarget.focus = false
                                                }, function() {
                                                    holdTarget.focus = false
                                                    holdTarget.text = holdTarget.formattedValue
                                                })
                                        }
                                    }
                                }
                            }

                            // PEDAL / AUTO / SEAT Buttons
                            SolidBtn {
                                objectName: "button-tonnage-hold button-tonnage-hold-active"
                                Layout.fillWidth: true
                                Layout.minimumWidth: 74
                                Layout.preferredWidth: 88
                                Layout.preferredHeight: 40
                                readonly property bool active: root.appState ? root.appState.tonnageHoldActive === true : false
                                label: active ? qsTr("STOP") : qsTr("PEDAL")
                                fillColor: active ? root.red : root.teal
                                fontSize: 12
                                enabled: root.controlsEnabled || active
                                onClicked: if (root.appState) root.appState.manualAction("tonnage-hold")
                            }

                            SolidBtn {
                                objectName: "button-automatic-tonnage-hold"
                                Layout.fillWidth: true
                                Layout.minimumWidth: 74
                                Layout.preferredWidth: 88
                                Layout.preferredHeight: 40
                                readonly property bool active: root.appState ? root.appState.contactProfileActive === true : false
                                label: active ? qsTr("CANCEL") : qsTr("AUTO")
                                fillColor: active ? root.red : root.green
                                fontSize: 12
                                enabled: root.appState ? (root.appState.contactProfileCanOperate || active) : false
                                onClicked: if (root.appState) root.appState.manualAction("automatic-tonnage-hold")
                            }

                            SolidBtn {
                                objectName: "button-standalone-seat"
                                Layout.fillWidth: true
                                Layout.minimumWidth: 74
                                Layout.preferredWidth: 88
                                Layout.preferredHeight: 40
                                readonly property bool active: root.appState ? root.appState.standaloneSeatActive === true : false
                                label: active ? qsTr("STOP")
                                    : (root.appState && root.appState.toolChangeEqualForceSeat ? qsTr("SEAT EQ") : qsTr("SEAT"))
                                fillColor: active ? root.red : root.amberDark
                                fontSize: 12
                                enabled: root.appState ? (active || root.appState.standaloneSeatAvailable) : false
                                onClicked: if (root.appState) {
                                    if (active) root.appState.stopStandaloneSeat()
                                    else root.appState.startStandaloneSeat()
                                }
                            }
                        }
                    }

                    // CARD R2: MANUAL JOG STEP (212 px)
                    PrecisionCard {
                        objectName: "manual-jog-step-view ManualModeJogStepView"
                        Layout.fillWidth: true
                        Layout.preferredHeight: 212
                        Layout.minimumHeight: 212
                        Layout.maximumHeight: 212
                        title: qsTr("MANUAL JOG STEP")
                        accentDot: root.blue

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 9

                            // Row 1: Step Size + Repeat Toggle + Custom Value Field
                            RowLayout {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 38
                                spacing: 8

                                Text {
                                    Layout.fillWidth: true
                                    renderType: Text.NativeRendering
                                    text: qsTr("Step size")
                                    color: root.ink
                                    font.family: "Segoe UI"
                                    font.bold: true
                                    font.pixelSize: 13
                                }

                                PillToggleButton {
                                    objectName: "manual-repeat-jog"
                                    Layout.preferredWidth: 112
                                    Layout.fillHeight: true
                                    label: qsTr("REPEAT")
                                    checked: root.currentRepeatJog
                                    onClicked: if (root.appState) root.appState.manualAction("toggle-repeat-jog")
                                }

                                PrecisionNumericInput {
                                    objectName: "manual-setting-jog-step"
                                    Layout.preferredWidth: 132
                                    Layout.fillHeight: true
                                    formattedValue: root.settingText("jogStep")
                                    settingKey: "jogStep"
                                    unit: root.lenUnit
                                }
                            }

                            // Row 2: Precision Segmented Step Presets
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 42
                                radius: 7
                                color: root.surfaceMuted
                                border.color: root.borderColor
                                border.width: 1

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.margins: 3
                                    spacing: 4

                                    Repeater {
                                        model: [0.0005, 0.001, 0.01, 0.1]
                                        delegate: Rectangle {
                                            id: jogPreset
                                            required property real modelData
                                            readonly property bool selected: Math.abs(modelData - root.currentJogStep) < 0.000001
                                            objectName: "manual-jog-preset-" + modelData.toFixed(4)
                                            Layout.fillWidth: true
                                            Layout.fillHeight: true
                                            Layout.preferredWidth: 1
                                            radius: 5
                                            color: presetMa.pressed
                                                ? (selected ? Qt.darker(root.blue, 1.1) : "#E2E8F0")
                                                : (selected ? root.blue : "#FFFFFF")
                                            border.color: selected ? root.blueDark : root.hairlineColor
                                            border.width: 1

                                            Text {
                                                anchors.centerIn: parent
                                                renderType: Text.NativeRendering
                                                text: root.lenFmt(jogPreset.modelData)
                                                color: jogPreset.selected ? "#FFFFFF" : root.ink
                                                font.family: "Consolas"
                                                font.bold: true
                                                font.pixelSize: 13
                                            }
                                            MouseArea {
                                                id: presetMa
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: if (root.appState) root.appState.manualAction("jog-step", jogPreset.modelData)
                                            }
                                        }
                                    }
                                }
                            }

                            Item { Layout.fillHeight: true }

                            // Row 3: Ergonomically Distinct UP (Retract = Slate/Blue) vs DOWN (Safety = Amber)
                            RowLayout {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 54
                                spacing: 8

                                SolidBtn {
                                    objectName: "manual-jog-up"
                                    Layout.fillWidth: true
                                    Layout.preferredWidth: 1
                                    Layout.fillHeight: true
                                    label: qsTr("\u2191  +Y \u00B7 RAM UP")
                                    detail: qsTr("Retract")
                                    fillColor: "#1E293B"
                                    darkInk: false
                                    enabled: root.controlsEnabled
                                    onClicked: if (root.appState) root.appState.manualAction("jog-up")
                                }

                                SolidBtn {
                                    objectName: "manual-jog-down"
                                    Layout.fillWidth: true
                                    Layout.preferredWidth: 1
                                    Layout.fillHeight: true
                                    label: qsTr("\u2193  -Y \u00B7 RAM DOWN")
                                    detail: qsTr("Safety button operated")
                                    fillColor: root.amber
                                    darkInk: true
                                    enabled: root.controlsEnabled
                                    onClicked: if (root.appState) root.appState.manualAction("jog-down")
                                }
                            }
                        }
                    }

                    // CARD R3: MOVE TO POSITION (96 px)
                    PrecisionCard {
                        objectName: "manual-mode-move-to-view ManualModeMoveToView"
                        Layout.fillWidth: true
                        Layout.preferredHeight: 96
                        Layout.minimumHeight: 96
                        Layout.maximumHeight: 96
                        title: qsTr("MOVE TO POSITION")
                        accentDot: root.amberDark
                        headerRightText: qsTr("Safety button operated")
                        headerRightColor: root.inkMuted

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 10
                            anchors.topMargin: 8
                            anchors.bottomMargin: 8
                            spacing: 10

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 0
                                Text {
                                    renderType: Text.NativeRendering
                                    text: qsTr("Y position")
                                    color: root.ink
                                    font.family: "Segoe UI"
                                    font.bold: true
                                    font.pixelSize: 13
                                }
                                Text {
                                    renderType: Text.NativeRendering
                                    text: qsTr("Machine coordinate")
                                    color: root.inkMuted
                                    font.pixelSize: 11
                                }
                            }

                            PrecisionNumericInput {
                                objectName: "manual-setting-move-to-position"
                                Layout.preferredWidth: 132
                                Layout.preferredHeight: 40
                                formattedValue: root.settingText("manualModeMoveToPosition")
                                settingKey: "manualModeMoveToPosition"
                                unit: root.lenUnit
                            }

                            SolidBtn {
                                objectName: "button-run"
                                Layout.preferredWidth: 82
                                Layout.preferredHeight: 40
                                label: qsTr("\u25B6 RUN")
                                fillColor: root.amber
                                darkInk: true
                                enabled: root.controlsEnabled
                                onClicked: if (root.appState) root.appState.manualAction("move-to", root.appState.manualMoveToPosition)
                            }
                        }
                    }

                    // CARD-BUTTON R4: PID CALIBRATION (64 px)
                    AbstractButton {
                        objectName: "button-thc-live-fine-tune"
                        Layout.fillWidth: true
                        Layout.preferredHeight: 64
                        Layout.minimumHeight: 64
                        Layout.maximumHeight: 64
                        background: Rectangle {
                            radius: 8
                            color: parent.down ? Qt.darker(root.teal, 1.12) : root.teal
                            border.color: "#156348"
                            border.width: 1
                        }

                        leftPadding: 12
                        rightPadding: 14
                        contentItem: RowLayout {
                            spacing: 12

                            Rectangle {
                                Layout.preferredWidth: 36; Layout.preferredHeight: 36; radius: 7
                                color: "#22FFFFFF"
                                Text {
                                    anchors.centerIn: parent
                                    renderType: Text.NativeRendering
                                    text: "\u26A1"
                                    color: "#FFFFFF"
                                    font.bold: true
                                    font.pixelSize: 18
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 1
                                Text {
                                    renderType: Text.NativeRendering
                                    text: qsTr("PID CALIBRATION")
                                    color: "#FFFFFF"
                                    font.family: "Segoe UI"
                                    font.bold: true
                                    font.pixelSize: 13
                                    font.letterSpacing: 0.3
                                }
                                Text {
                                    renderType: Text.NativeRendering
                                    text: qsTr("Dynamic Dual-Ram & Tonnage Balance")
                                    color: "#D1FAE5"
                                    font.family: "Segoe UI"
                                    font.pixelSize: 11
                                }
                            }

                            Rectangle {
                                Layout.preferredHeight: 24
                                implicitWidth: pidOpenTxt.implicitWidth + 14
                                radius: 4
                                color: "#22FFFFFF"
                                Text {
                                    id: pidOpenTxt
                                    anchors.centerIn: parent
                                    renderType: Text.NativeRendering
                                    text: qsTr("OPEN \u25B8")
                                    color: "#FFFFFF"
                                    font.bold: true
                                    font.pixelSize: 10
                                }
                            }
                        }

                        Accessible.name: qsTr("PID CALIBRATION")
                        onClicked: root.liveTuningOpen = true
                    }

                    // CARD-BUTTON R5: MANUAL CONTINUOUS JOG (74 px — high-visibility safety control)
                    AbstractButton {
                        objectName: "button-manual-continuous-jog"
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.minimumHeight: 68
                        background: Rectangle {
                            radius: 8
                            color: !root.controlsEnabled ? "#CBD5E1"
                                : (parent.down ? Qt.darker(root.red, 1.15) : root.red)
                            border.color: !root.controlsEnabled ? "#94A3B8" : "#991B1B"
                            border.width: 1
                        }

                        leftPadding: 12
                        rightPadding: 14
                        contentItem: RowLayout {
                            spacing: 12

                            Rectangle {
                                Layout.preferredWidth: 38; Layout.preferredHeight: 38; radius: 7
                                color: "#28FFFFFF"
                                Text {
                                    anchors.centerIn: parent
                                    renderType: Text.NativeRendering
                                    text: "\u25BC"
                                    color: "#FFFFFF"
                                    font.bold: true
                                    font.pixelSize: 16
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 1
                                Text {
                                    renderType: Text.NativeRendering
                                    text: qsTr("MANUAL CONTINUOUS JOG")
                                    color: root.controlsEnabled ? "#FFFFFF" : root.inkSecondary
                                    font.family: "Segoe UI"
                                    font.bold: true
                                    font.pixelSize: 14
                                    font.letterSpacing: 0.3
                                }
                                Text {
                                    renderType: Text.NativeRendering
                                    text: qsTr("-Y Down \u00B7 Safety button operated")
                                    color: root.controlsEnabled ? "#FECACA" : root.inkMuted
                                    font.family: "Segoe UI"
                                    font.bold: true
                                    font.pixelSize: 11
                                }
                            }

                            Rectangle {
                                Layout.preferredHeight: 24
                                implicitWidth: holdBadgeTxt.implicitWidth + 12
                                radius: 4
                                color: "#33000000"
                                border.color: "#55FFFFFF"
                                border.width: 1
                                Text {
                                    id: holdBadgeTxt
                                    anchors.centerIn: parent
                                    renderType: Text.NativeRendering
                                    text: qsTr("HOLD -Y")
                                    color: "#FFFFFF"
                                    font.family: "Consolas"
                                    font.bold: true
                                    font.pixelSize: 10
                                }
                            }
                        }

                        enabled: root.controlsEnabled
                        Accessible.name: qsTr("MANUAL CONTINUOUS JOG")
                        onClicked: if (root.appState) root.appState.manualAction("continuous-down")
                    }
                }
            }
        }
    }

    // =========================================================================
    // REUSABLE V11 PRECISION COMPONENTS
    // =========================================================================
    component PrecisionCard: Rectangle {
        id: cardRoot
        property string title: ""
        property color accentDot: root.blue
        property string headerRightText: ""
        property color headerRightColor: root.inkMuted
        property bool showLiveTonnage: false
        default property alias bodyContent: cardBody.data

        Layout.fillWidth: true
        radius: 8
        color: root.cardBg
        border.color: root.borderColor
        border.width: 1
        clip: true

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 1
            spacing: 0

            // Clean Precision Card Header Strip (28 px)
            Item {
                objectName: "header label-title"
                Layout.fillWidth: true
                Layout.preferredHeight: 27

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    spacing: 6

                    Rectangle {
                        Layout.preferredWidth: 7; Layout.preferredHeight: 7; radius: 4
                        color: cardRoot.accentDot
                    }

                    Text {
                        Layout.fillWidth: true
                        renderType: Text.NativeRendering
                        text: cardRoot.title
                        color: root.inkSecondary
                        font.family: "Segoe UI"
                        font.bold: true
                        font.pixelSize: 11
                        font.letterSpacing: 0.4
                        elide: Text.ElideRight
                    }

                    Text {
                        visible: cardRoot.headerRightText.length > 0 && !cardRoot.showLiveTonnage
                        renderType: Text.NativeRendering
                        text: cardRoot.headerRightText
                        color: cardRoot.headerRightColor
                        font.family: "Consolas"
                        font.bold: true
                        font.pixelSize: 10
                    }

                    // Live Tonnage Telemetry Pill (for Constant Tonnage Hold)
                    Rectangle {
                        visible: cardRoot.showLiveTonnage
                        objectName: "tonnage-hold-live-pill"
                        Layout.preferredHeight: 20
                        implicitWidth: liveTonRow.implicitWidth + 12
                        radius: 4
                        color: root.headerDark
                        RowLayout {
                            id: liveTonRow
                            anchors.centerIn: parent
                            spacing: 5
                            Rectangle { Layout.preferredWidth: 6; Layout.preferredHeight: 6; radius: 3; color: root.telemetryLive ? "#4ADE80" : "#64748B" }
                            Text { renderType: Text.NativeRendering; text: "LIVE"; color: "#94A3B8"; font.bold: true; font.pixelSize: 9 }
                            Text {
                                renderType: Text.NativeRendering
                                text: root.telemetryLive ? root.appState.liveTonnage.toFixed(2) + " T" : "\u2014 T"
                                color: root.telemetryLive ? "#4ADE80" : "#94A3B8"
                                font.family: "Consolas"
                                font.bold: true
                                font.pixelSize: 10
                            }
                        }
                    }
                }

                Rectangle {
                    anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                    height: 1; color: root.hairlineColor
                }
            }

            Rectangle {
                id: cardBody
                objectName: "manual-subcard-body"
                color: root.cardBg
                bottomLeftRadius: 7
                bottomRightRadius: 7
                Layout.fillWidth: true
                Layout.fillHeight: true
            }
        }
    }

    // Color-coded tactile parameter row synchronized with the vertical Ram Stroke diagram
    component StrokeParamRow: Rectangle {
        id: spRow
        property color accentColor: root.blue
        property string tagText: "POS"
        property string title: ""
        property string caption: ""
        property string settingKey: ""
        property string formattedValue: ""
        property string unit: ""
        property string fieldObjectName: ""

        Layout.minimumHeight: 46
        radius: 6
        color: spField.activeFocus ? "#F0F9FF" : "#FFFFFF"
        border.color: spField.activeFocus ? root.blue : root.borderColor
        border.width: spField.activeFocus ? 2 : 1

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 8
            anchors.rightMargin: 8
            spacing: 8

            // Semantic datum badge matching diagram color
            Rectangle {
                Layout.preferredWidth: 32
                Layout.preferredHeight: 22
                radius: 4
                color: Qt.rgba(spRow.accentColor.r, spRow.accentColor.g, spRow.accentColor.b, 0.14)
                border.color: spRow.accentColor
                border.width: 1
                Text {
                    anchors.centerIn: parent
                    renderType: Text.NativeRendering
                    text: spRow.tagText
                    color: Qt.darker(spRow.accentColor, 1.35)
                    font.family: "Consolas"
                    font.bold: true
                    font.pixelSize: 9
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                Text {
                    Layout.fillWidth: true
                    renderType: Text.NativeRendering
                    text: spRow.title
                    color: root.ink
                    font.family: "Segoe UI"
                    font.bold: true
                    font.pixelSize: 12
                    elide: Text.ElideRight
                }
                Text {
                    Layout.fillWidth: true
                    renderType: Text.NativeRendering
                    text: spRow.caption
                    color: root.inkMuted
                    font.pixelSize: 10
                    elide: Text.ElideRight
                }
            }

            // Crisp right-aligned editable value box
            TextField {
                id: spField
                objectName: spRow.fieldObjectName
                Layout.preferredWidth: 112
                Layout.minimumWidth: 112
                Layout.maximumWidth: 112
                Layout.preferredHeight: 32
                readOnly: !root.settingsEnabled
                selectByMouse: true
                horizontalAlignment: TextInput.AlignRight
                verticalAlignment: TextInput.AlignVCenter
                font.family: "Consolas"
                font.pixelSize: 14
                font.bold: true
                color: root.ink
                rightPadding: 26
                leftPadding: 6

                Binding {
                    target: spField
                    property: "text"
                    value: spRow.formattedValue
                    when: !spField.activeFocus
                    restoreMode: Binding.RestoreBindingOrValue
                }

                background: Rectangle {
                    radius: 5
                    color: spField.readOnly ? root.surfaceMuted : root.surfaceSoft
                    border.color: spField.activeFocus ? root.blue : root.borderColor
                    border.width: spField.activeFocus ? 2 : 1
                    Text {
                        anchors.right: parent.right
                        anchors.rightMargin: 6
                        anchors.verticalCenter: parent.verticalCenter
                        renderType: Text.NativeRendering
                        text: spRow.unit
                        color: root.inkMuted
                        font.family: "Consolas"
                        font.bold: true
                        font.pixelSize: 11
                    }
                }

                onEditingFinished: {
                    if (!readOnly && activeFocus && root.appState
                            && !root.appState.setManualSetting(spRow.settingKey, root.settingInput(spRow.settingKey, text)))
                        text = root.settingText(spRow.settingKey)
                }

                TapHandler {
                    acceptedButtons: Qt.LeftButton
                    onTapped: if (!spField.readOnly)
                        root.openNumeric(spField,
                            qsTr("ENTER %1").arg(spRow.title.toUpperCase()),
                            spRow.settingKey)
                }
            }
        }
    }

    component PrecisionNumericInput: TextField {
        id: numField
        property string unit: ""
        property string settingKey: ""
        property string formattedValue: ""

        readOnly: !root.settingsEnabled
        selectByMouse: true
        horizontalAlignment: TextInput.AlignRight
        verticalAlignment: TextInput.AlignVCenter
        font.family: "Consolas"
        font.pixelSize: 15
        font.bold: true
        color: root.ink
        rightPadding: unit.length > 0 ? 32 : 10
        leftPadding: 8

        Binding {
            target: numField
            property: "text"
            value: numField.formattedValue
            when: !numField.activeFocus
            restoreMode: Binding.RestoreBindingOrValue
        }

        background: Rectangle {
            radius: 6
            color: numField.readOnly ? root.surfaceMuted : "#FFFFFF"
            border.color: numField.activeFocus ? root.blue : root.borderColor
            border.width: numField.activeFocus ? 2 : 1
            Text {
                anchors.right: parent.right
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                renderType: Text.NativeRendering
                text: numField.unit
                color: root.inkMuted
                font.family: "Consolas"
                font.pixelSize: 12
                font.bold: true
            }
        }

        onEditingFinished: {
            if (!readOnly && activeFocus && root.appState
                    && !root.appState.setManualSetting(settingKey, root.settingInput(settingKey, text)))
                text = root.settingText(settingKey)
        }

        TapHandler {
            acceptedButtons: Qt.LeftButton
            onTapped: if (!numField.readOnly)
                root.openNumeric(numField,
                    qsTr("ENTER %1").arg(numField.settingKey.replace(/([A-Z])/g, " $1").toUpperCase()),
                    numField.settingKey)
        }
    }

    component PillToggleButton: Rectangle {
        id: togBtn
        property string label: ""
        property bool checked: false
        signal clicked()

        radius: 6
        color: checked ? root.blue : root.surfaceMuted
        border.color: checked ? root.blueDark : root.borderColor
        border.width: 1

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 8
            spacing: 6
            Text {
                Layout.fillWidth: true
                renderType: Text.NativeRendering
                text: togBtn.label
                color: togBtn.checked ? "#FFFFFF" : root.inkSecondary
                font.family: "Segoe UI"
                font.bold: true
                font.pixelSize: 11
            }
            Rectangle {
                Layout.preferredWidth: 32
                Layout.preferredHeight: 18
                radius: 9
                color: togBtn.checked ? "#FFFFFF" : "#CBD5E1"
                Rectangle {
                    width: 14; height: 14; radius: 7
                    anchors.verticalCenter: parent.verticalCenter
                    x: togBtn.checked ? (parent.width - width - 2) : 2
                    color: togBtn.checked ? root.blue : "#FFFFFF"
                    Behavior on x { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                }
            }
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: togBtn.clicked()
        }
    }

    component SolidBtn: AbstractButton {
        id: sBtn
        property string label: ""
        property string detail: ""
        property color fillColor: root.blue
        property bool darkInk: false
        property int fontSize: 13

        padding: 5
        topPadding: 2
        bottomPadding: 2
        Accessible.name: label
        background: Rectangle {
            radius: 6
            color: !sBtn.enabled ? "#E2E8F0"
                : (sBtn.down ? Qt.darker(sBtn.fillColor, 1.12) : sBtn.fillColor)
            border.color: !sBtn.enabled ? "#CBD5E1" : Qt.darker(sBtn.fillColor, 1.15)
            border.width: 1
        }
        contentItem: Item {
            implicitWidth: sBtnColumn.implicitWidth
            implicitHeight: sBtnColumn.implicitHeight
            ColumnLayout {
                id: sBtnColumn
                anchors.centerIn: parent
                width: parent.width
                spacing: 1
                Text {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    renderType: Text.NativeRendering
                    text: sBtn.label
                    color: !sBtn.enabled ? root.inkMuted : (sBtn.darkInk ? root.ink : "#FFFFFF")
                    font.family: "Segoe UI"
                    font.bold: true
                    font.pixelSize: sBtn.fontSize
                    elide: Text.ElideRight
                }
                Text {
                    visible: sBtn.detail.length > 0
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    renderType: Text.NativeRendering
                    text: sBtn.detail
                    color: !sBtn.enabled ? root.inkMuted : (sBtn.darkInk ? "#334155" : "#CBD5E1")
                    font.family: "Segoe UI"
                    font.bold: true
                    font.pixelSize: 10
                    elide: Text.ElideRight
                }
            }
        }
    }
}
