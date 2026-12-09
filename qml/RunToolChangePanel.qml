pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic

// RUN tool change operator panel (docs 42b), V11 light design.
// Zero animations, crisp Text.NativeRendering, operator pedal/hand action as primary headline.
Rectangle {
    id: panel
    objectName: "run-tool-change-panel"
    property var appState: null

    readonly property string tcState: appState ? String(appState.toolChangeState || "IDLE") : "IDLE"
    readonly property var info: appState ? appState.runToolChangeInfo : null
    readonly property bool metric: !!appState && !!appState.metricUnits
    readonly property real backoffVal: appState ? Number(appState.toolChangeBackoff || 0.01) : 0.01
    readonly property real seatTonVal: appState ? Number(appState.toolChangeSeatTonnage || 1.0) : 1.0
    readonly property bool isFailed: tcState === "FAILED"
    readonly property bool isPaused: tcState === "SEAT_PAUSED"

    readonly property int activeStep: {
        if (tcState === "AWAIT_TOUCH" || tcState === "TOUCH" || tcState === "BACKOFF")
            return 1
        if (tcState === "AWAIT_TOOLING_REMOVED" || tcState === "MOVE" || tcState === "AWAIT_SEAT")
            return 2
        if (tcState === "SEAT" || tcState === "SEAT_HOLD" || tcState === "SEAT_PAUSED" || tcState === "DONE")
            return 3
        return 1
    }

    readonly property bool singleTapJog: appState ? (appState.runPedalMode === 3 || appState.runPedalMode === 4) : true
    readonly property bool singleTapBend: appState && typeof appState.runBendSingleTap === "function" ? appState.runBendSingleTap() : true
    readonly property bool samePunchHeight: appState
        ? Math.abs(Number(appState.toolChangeOldPunchHeight || 0) - Number(appState.toolChangeNewPunchHeight || 0)) < 1e-6
        : false

    readonly property string jogGestureUpper: singleTapJog ? qsTr("TAP & HOLD PEDAL") : qsTr("DOUBLE-TAP & HOLD PEDAL")
    readonly property string bendGestureUpper: singleTapBend ? qsTr("TAP & HOLD PEDAL") : qsTr("DOUBLE-TAP & HOLD PEDAL")

    readonly property string headlineText: {
        switch (tcState) {
        case "AWAIT_TOUCH": return qsTr("%1 (or Hold Jog Down)").arg(jogGestureUpper)
        case "TOUCH": return qsTr("KEEP PEDAL HELD \u2014 LOWERING TO CONTACT")
        case "BACKOFF": return qsTr("RELEASE FOOT PEDAL")
        case "AWAIT_TOOLING_REMOVED": return qsTr("REMOVE OLD TOOLING, THEN PRESS CONFIRM")
        case "MOVE": return qsTr("KEEP HANDS CLEAR \u2014 MOVING RAM")
        case "AWAIT_SEAT": return samePunchHeight
            ? qsTr("SWAP TOOLING & SNUG CLAMPS \u2192 %1").arg(bendGestureUpper)
            : qsTr("INSTALL TOOLING & SNUG CLAMPS \u2192 %1").arg(bendGestureUpper)
        case "SEAT": return qsTr("KEEP PEDAL HELD UNTIL %1 T").arg(seatTonVal.toFixed(2))
        case "SEAT_HOLD": return qsTr("KEEP PEDAL HELD \u2014 TIGHTEN CLAMPS, THEN RELEASE")
        case "SEAT_PAUSED": return qsTr("%1 TO RESUME SEATING").arg(bendGestureUpper)
        case "DONE": return qsTr("TOOL CHANGE COMPLETE")
        case "FAILED": return qsTr("TOOL CHANGE FAILED")
        default: return qsTr("TOOL CHANGE")
        }
    }

    readonly property string detailText: {
        switch (tcState) {
        case "AWAIT_TOUCH":
            return qsTr("Lowers punch to die contact, then automatically backs off to clearance.")
        case "TOUCH":
            return qsTr("Hold the foot pedal continuously until punch-to-die contact is detected.")
        case "BACKOFF":
            return qsTr("Contact found. Ram is backing off to clearance height.")
        case "AWAIT_TOOLING_REMOVED":
            return qsTr("Ram is holding position safely while you remove the red segments.")
        case "MOVE":
            if (appState) {
                const oldH = formatHeight(appState.toolChangeOldPunchHeight)
                const newH = formatHeight(appState.toolChangeNewPunchHeight)
                return qsTr("Adjusting ram height from %1 to %2 for the new punch.").arg(oldH).arg(newH)
            }
            return qsTr("Adjusting ram for the new punch height.")
        case "AWAIT_SEAT":
            return qsTr("Lightly hand-tighten clamp screws first, then hold pedal to seat at %1 T.").arg(seatTonVal.toFixed(2))
        case "SEAT":
            return qsTr("Building seating tonnage. Do not release the pedal early.")
        case "SEAT_HOLD":
            return qsTr("%1 T seating force reached. Fully tighten clamp screws before releasing pedal.").arg(seatTonVal.toFixed(2))
        case "SEAT_PAUSED":
            return qsTr("Pedal released before reaching %1 T.").arg(seatTonVal.toFixed(2))
        case "FAILED":
            return (appState && appState.toolChangeFailure) ? String(appState.toolChangeFailure) : qsTr("Check tooling clearance and retry.")
        default:
            return ""
        }
    }

    readonly property string passiveStatusText: {
        switch (tcState) {
        case "BACKOFF": return qsTr("BACKING OFF")
        case "MOVE": return qsTr("MOVING RAM")
        case "AWAIT_SEAT": return qsTr("READY FOR STEP 3")
        case "SEAT": return qsTr("SEATING TO %1 T").arg(seatTonVal.toFixed(2))
        case "SEAT_HOLD": return qsTr("HOLDING %1 T").arg(seatTonVal.toFixed(2))
        case "SEAT_PAUSED": return qsTr("SEATING PAUSED")
        case "FAILED": return qsTr("FAULT")
        default: return ""
        }
    }

    readonly property color topAccentColor: isFailed ? "#A82011" : ((tcState === "SEAT_HOLD" || tcState === "BACKOFF") ? "#15803D" : "#F59E0B")
    readonly property color statusAccent: isFailed ? "#A82011" : (isPaused ? "#D97706" : ((tcState === "SEAT_HOLD" || tcState === "BACKOFF") ? "#15803D" : "#2D83B2"))
    readonly property color statusSoft: isFailed ? "#FEF2F2" : (isPaused ? "#FFFBEB" : ((tcState === "SEAT_HOLD" || tcState === "BACKOFF") ? "#F0FDF4" : "#F0F9FF"))
    readonly property color statusBorder: isFailed ? "#FECACA" : (isPaused ? "#FDE68A" : ((tcState === "SEAT_HOLD" || tcState === "BACKOFF") ? "#BBF7D0" : "#BAE6FD"))

    function formatHeight(val) {
        const n = Number(val || 0)
        if (n <= 0) return ""
        return metric ? (n * 25.4).toFixed(1) + " mm" : n.toFixed(3) + "\""
    }

    function toolLabel(side) {
        if (!info) return "\u2014"
        const b = side === "old" ? info.prevBend : info.nextBend
        if (b && (b.punch || b.die))
            return (b.punch || "\u2014") + "  \u00B7  " + (b.die || "\u2014")
        return side === "old"
            ? (info.fromPunch || "\u2014") + "  \u00B7  " + (info.fromDie || "\u2014")
            : (info.toPunch || "\u2014") + "  \u00B7  " + (info.toDie || "\u2014")
    }

    visible: !!appState && appState.runToolChangeActive && tcState !== "DONE"
    width: 780
    height: 384
    radius: 8
    color: "transparent"
    border.width: 0

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        // =====================================================================
        // 1. TOP ACCENT BAR (4px, rounded top corners)
        // =====================================================================
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 4
            color: panel.topAccentColor
            topLeftRadius: 8
            topRightRadius: 8
            bottomLeftRadius: 0
            bottomRightRadius: 0
        }

        // =====================================================================
        // 2. HEADER (Kicker + Hero Operator Instruction + 3-Step Pills)
        // =====================================================================
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: headerRow.implicitHeight + 20
            color: "#FFFFFF"

            RowLayout {
                id: headerRow
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.leftMargin: 18
                anchors.rightMargin: 18
                spacing: 14

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    Text {
                        renderType: Text.NativeRendering
                        text: panel.info && panel.info.beforeIndex !== undefined
                            ? qsTr("TOOL CHANGE  \u00B7  BEFORE BEND #%1").arg(Number(panel.info.beforeIndex) + 1)
                            : qsTr("TOOL CHANGE")
                        color: panel.isFailed ? "#A82011" : "#D97706"
                        font.family: "Segoe UI"
                        font.bold: true
                        font.pixelSize: 10
                        font.letterSpacing: 1.0
                    }

                    Text {
                        Layout.fillWidth: true
                        renderType: Text.NativeRendering
                        text: panel.headlineText
                        color: panel.isFailed ? "#991B1B" : "#0F172A"
                        font.family: "Segoe UI"
                        font.bold: true
                        font.pixelSize: 16
                        wrapMode: Text.WordWrap
                        maximumLineCount: 2
                    }
                }

                // 3-Step Progress Pills
                RowLayout {
                    Layout.alignment: Qt.AlignVCenter
                    spacing: 6
                    Repeater {
                        model: [
                            { num: 1, label: qsTr("Position") },
                            { num: 2, label: qsTr("Swap") },
                            { num: 3, label: qsTr("Seat") }
                        ]
                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool isCurrent: !panel.isFailed && panel.activeStep === modelData.num
                            readonly property bool isDone: !panel.isFailed && panel.activeStep > modelData.num
                            Layout.preferredHeight: 28
                            implicitWidth: stepText.implicitWidth + 18
                            radius: 6
                            color: isCurrent ? "#0F172A" : (isDone ? "#ECFDF5" : "#F1F5F9")
                            border.color: isCurrent ? "#0F172A" : (isDone ? "#BBF7D0" : "#E2E8F0")
                            border.width: 1

                            Text {
                                id: stepText
                                anchors.centerIn: parent
                                renderType: Text.NativeRendering
                                text: (parent.isDone ? "\u2713 " : (parent.modelData.num + ". ")) + parent.modelData.label
                                color: parent.isCurrent ? "#FFFFFF" : (parent.isDone ? "#15803D" : "#64748B")
                                font.family: "Segoe UI"
                                font.bold: true
                                font.pixelSize: 11
                            }
                        }
                    }
                }
            }
        }

        // Header Bottom Hairline
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: "#E2E8F0"
        }

        // =====================================================================
        // 3. BODY (Concise Detail + Dual Light Tooling Cards)
        // =====================================================================
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            color: "#FFFFFF"

            ColumnLayout {
                anchors.fill: parent
                anchors.leftMargin: 18
                anchors.rightMargin: 18
                anchors.topMargin: 10
                anchors.bottomMargin: 10
                spacing: 10

                // Secondary context line
                Text {
                    Layout.fillWidth: true
                    renderType: Text.NativeRendering
                    text: panel.detailText
                    color: panel.isFailed ? "#B91C1C" : "#475569"
                    font.family: "Segoe UI"
                    font.weight: panel.isFailed ? Font.DemiBold : Font.Normal
                    font.pixelSize: 13
                    elide: Text.ElideRight
                }

                // Two Side-by-Side Tooling Cards
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 12

                    // LEFT CARD: ON MACHINE NOW
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        Layout.fillHeight: true
                        radius: 8
                        color: "#F8FAFC"
                        border.color: "#E2E8F0"
                        border.width: 1

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 5

                            RowLayout {
                                Layout.fillWidth: true
                                Text {
                                    renderType: Text.NativeRendering
                                    text: qsTr("ON MACHINE NOW")
                                    color: "#B91C1C"
                                    font.family: "Segoe UI"
                                    font.bold: true
                                    font.pixelSize: 11
                                    font.letterSpacing: 0.4
                                }
                                Item { Layout.fillWidth: true }
                                Text {
                                    visible: panel.appState && Number(panel.appState.toolChangeOldPunchHeight || 0) > 0
                                    renderType: Text.NativeRendering
                                    text: qsTr("H %1").arg(panel.formatHeight(panel.appState ? panel.appState.toolChangeOldPunchHeight : 0))
                                    color: "#64748B"
                                    font.family: "Consolas"
                                    font.bold: true
                                    font.pixelSize: 10
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                renderType: Text.NativeRendering
                                text: panel.toolLabel("old")
                                color: "#1E293B"
                                font.family: "Consolas"
                                font.bold: true
                                font.pixelSize: 11
                                elide: Text.ElideRight
                            }

                            ToolDiagramCanvas {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                side: "old"
                                appState: panel.appState
                                info: panel.info
                                metric: panel.metric
                            }
                        }
                    }

                    // RIGHT CARD: INSTALL NEW
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        Layout.fillHeight: true
                        radius: 8
                        color: "#F8FAFC"
                        border.color: "#CBD5E1"
                        border.width: 1

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 5

                            RowLayout {
                                Layout.fillWidth: true
                                Text {
                                    renderType: Text.NativeRendering
                                    text: qsTr("INSTALL NEW")
                                    color: "#15803D"
                                    font.family: "Segoe UI"
                                    font.bold: true
                                    font.pixelSize: 11
                                    font.letterSpacing: 0.4
                                }
                                Item { Layout.fillWidth: true }
                                Text {
                                    visible: panel.appState && Number(panel.appState.toolChangeNewPunchHeight || 0) > 0
                                    renderType: Text.NativeRendering
                                    text: qsTr("H %1").arg(panel.formatHeight(panel.appState ? panel.appState.toolChangeNewPunchHeight : 0))
                                    color: "#15803D"
                                    font.family: "Consolas"
                                    font.bold: true
                                    font.pixelSize: 10
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                renderType: Text.NativeRendering
                                text: panel.toolLabel("new")
                                color: "#0F172A"
                                font.family: "Consolas"
                                font.bold: true
                                font.pixelSize: 11
                                elide: Text.ElideRight
                            }

                            ToolDiagramCanvas {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                side: "new"
                                appState: panel.appState
                                info: panel.info
                                metric: panel.metric
                            }
                        }
                    }
                }
            }
        }

        // Footer Top Hairline
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: "#E2E8F0"
        }

        // =====================================================================
        // 4. FOOTER ACTION BAR (Primary Button / Status + Legend + Backoff)
        // =====================================================================
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 54
            color: "#F8FAFC"
            topLeftRadius: 0
            topRightRadius: 0
            bottomLeftRadius: 8
            bottomRightRadius: 8

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 18
                anchors.rightMargin: 18
                spacing: 12

                // Step 1 Action: Hold Jog Down
                Rectangle {
                    objectName: "run-tool-change-jog-down"
                    visible: panel.tcState === "AWAIT_TOUCH" || panel.tcState === "TOUCH"
                    Layout.preferredWidth: 168
                    Layout.preferredHeight: 36
                    radius: 6
                    color: jogDownMouse.pressed ? "#7B140B" : "#A82011"
                    Text {
                        anchors.centerIn: parent
                        renderType: Text.NativeRendering
                        text: "\u2193  " + qsTr("HOLD JOG DOWN")
                        color: "#FFFFFF"
                        font.family: "Segoe UI"
                        font.bold: true
                        font.pixelSize: 12
                        font.letterSpacing: 0.3
                    }
                    MouseArea {
                        id: jogDownMouse
                        anchors.fill: parent
                        onPressed: if (panel.appState) panel.appState.runToolChangeJogDown(true)
                        onReleased: if (panel.appState) panel.appState.runToolChangeJogDown(false)
                        onCanceled: if (panel.appState) panel.appState.runToolChangeJogDown(false)
                    }
                }

                // Step 2 Action: Tooling Removed
                Rectangle {
                    objectName: "run-tool-change-removed"
                    visible: panel.tcState === "AWAIT_TOOLING_REMOVED"
                    Layout.preferredWidth: 182
                    Layout.preferredHeight: 36
                    radius: 6
                    color: removedMouse.pressed ? "#14532D" : "#15803D"
                    Text {
                        anchors.centerIn: parent
                        renderType: Text.NativeRendering
                        text: "\u2713  " + qsTr("TOOLING REMOVED")
                        color: "#FFFFFF"
                        font.family: "Segoe UI"
                        font.bold: true
                        font.pixelSize: 12
                        font.letterSpacing: 0.3
                    }
                    MouseArea {
                        id: removedMouse
                        anchors.fill: parent
                        onClicked: if (panel.appState) panel.appState.runToolChangeToolingRemoved()
                    }
                }

                // Seat Again Action
                Rectangle {
                    objectName: "run-tool-change-seat-again"
                    visible: !!panel.appState && panel.appState.toolChangeSeatAgainAvailable && !panel.appState.runToolChangeActive
                    Layout.preferredWidth: 144
                    Layout.preferredHeight: 36
                    radius: 6
                    color: seatAgainMouse.pressed ? "#1E40AF" : "#2D83B2"
                    Text {
                        anchors.centerIn: parent
                        renderType: Text.NativeRendering
                        text: qsTr("SEAT AGAIN")
                        color: "#FFFFFF"
                        font.family: "Segoe UI"
                        font.bold: true
                        font.pixelSize: 12
                    }
                    MouseArea {
                        id: seatAgainMouse
                        anchors.fill: parent
                        onClicked: if (panel.appState) panel.appState.runToolChangeSeatAgain()
                    }
                }

                // Passive status pill when no screen button is active
                Rectangle {
                    visible: panel.passiveStatusText.length > 0
                        && panel.tcState !== "AWAIT_TOUCH"
                        && panel.tcState !== "TOUCH"
                        && panel.tcState !== "AWAIT_TOOLING_REMOVED"
                    Layout.preferredHeight: 28
                    implicitWidth: passiveRow.implicitWidth + 18
                    radius: 6
                    color: panel.statusSoft
                    border.color: panel.statusBorder
                    border.width: 1

                    RowLayout {
                        id: passiveRow
                        anchors.centerIn: parent
                        spacing: 6
                        Rectangle {
                            Layout.preferredWidth: 7
                            Layout.preferredHeight: 7
                            radius: 4
                            color: panel.statusAccent
                        }
                        Text {
                            renderType: Text.NativeRendering
                            text: panel.passiveStatusText
                            color: panel.statusAccent
                            font.family: "Consolas"
                            font.bold: true
                            font.pixelSize: 11
                        }
                    }
                }

                // Compact inline legend
                RowLayout {
                    spacing: 10
                    RowLayout {
                        spacing: 4
                        Rectangle { Layout.preferredWidth: 7; Layout.preferredHeight: 7; radius: 2; color: "#EF4444" }
                        Text { renderType: Text.NativeRendering; text: qsTr("Remove"); color: "#64748B"; font.family: "Segoe UI"; font.pixelSize: 11 }
                    }
                    RowLayout {
                        spacing: 4
                        Rectangle { Layout.preferredWidth: 7; Layout.preferredHeight: 7; radius: 2; color: "#22C55E" }
                        Text { renderType: Text.NativeRendering; text: qsTr("Install"); color: "#64748B"; font.family: "Segoe UI"; font.pixelSize: 11 }
                    }
                    RowLayout {
                        spacing: 4
                        Rectangle { Layout.preferredWidth: 7; Layout.preferredHeight: 7; radius: 2; color: "#64748B" }
                        Text { renderType: Text.NativeRendering; text: qsTr("Keep"); color: "#64748B"; font.family: "Segoe UI"; font.pixelSize: 11 }
                    }
                    Text {
                        renderType: Text.NativeRendering
                        text: "\u2104 " + (panel.metric ? "mm" : "in")
                        color: "#94A3B8"
                        font.family: "Consolas"
                        font.bold: true
                        font.pixelSize: 10
                    }
                }

                Item { Layout.fillWidth: true }

                // Backoff Segmented Control
                RowLayout {
                    spacing: 8
                    readonly property bool editable: panel.tcState === "AWAIT_TOUCH" || panel.tcState === "IDLE"
                    opacity: editable ? 1.0 : 0.5

                    Text {
                        renderType: Text.NativeRendering
                        text: qsTr("BACKOFF")
                        color: "#475569"
                        font.family: "Segoe UI"
                        font.bold: true
                        font.pixelSize: 11
                        font.letterSpacing: 0.5
                    }

                    Rectangle {
                        Layout.preferredHeight: 32
                        implicitWidth: segRow.implicitWidth + 6
                        radius: 6
                        color: "#E2E8F0"
                        border.color: "#CBD5E1"
                        border.width: 1

                        RowLayout {
                            id: segRow
                            anchors.centerIn: parent
                            spacing: 3

                            Repeater {
                                model: [0.01, 0.1]
                                delegate: Rectangle {
                                    required property var modelData
                                    readonly property bool chosen: Math.abs(panel.backoffVal - Number(modelData)) < 1e-9
                                    readonly property bool editable: panel.tcState === "AWAIT_TOUCH" || panel.tcState === "IDLE"
                                    Layout.preferredWidth: 72
                                    Layout.preferredHeight: 26
                                    radius: 4
                                    color: chosen ? "#1E232A" : "transparent"

                                    Text {
                                        anchors.centerIn: parent
                                        renderType: Text.NativeRendering
                                        text: panel.metric
                                            ? (Number(modelData) * 25.4).toFixed(2) + " mm"
                                            : Number(modelData).toFixed(3) + " in"
                                        color: parent.chosen ? "#FFFFFF" : "#334155"
                                        font.family: "Consolas"
                                        font.bold: true
                                        font.pixelSize: 11
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        enabled: parent.editable
                                        onClicked: if (panel.appState) panel.appState.setToolChangeBackoff(parent.modelData)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // Reusable Light-Theme Tooling Bed Diagram Canvas
    // =========================================================================
    component ToolDiagramCanvas: Canvas {
        id: diag
        property string side: "old"
        property var appState: null
        property var info: null
        property bool metric: false

        readonly property var rows: appState && info ? appState.toolChangeLayout(info) : null
        onRowsChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onMetricChanged: requestPaint()

        function fmt(v) {
            return metric ? (v * 25.4).toFixed(0) : String(Number(Number(v).toFixed(3)))
        }
        function same(a, list) {
            for (var i = 0; i < list.length; ++i)
                if (Math.abs(list[i].x - a.x) < 1e-3 && Math.abs(list[i].w - a.w) < 1e-3)
                    return true
            return false
        }

        onPaint: {
            var ctx = getContext("2d")
            ctx.reset()
            if (!rows) return

            var w = width
            var h = height
            var span = Math.max(1, rows.maxX - rows.minX)
            var margin = 0.08 * span
            var minX = rows.minX - margin
            var padX = 10
            var scale = (w - padX * 2) / (span + 2 * margin)
            var X = function(x) { return padX + (x - minX) * scale }

            var punchList = side === "old" ? rows.oldPunch : rows.newPunch
            var dieList = side === "old" ? rows.oldDie : rows.newDie
            var otherP = side === "old" ? rows.newPunch : rows.oldPunch
            var otherD = side === "old" ? rows.newDie : rows.oldDie
            var hot = side === "old" ? "#EF4444" : "#22C55E"

            // Crisp light blueprint surface
            ctx.fillStyle = "#FFFFFF"
            ctx.strokeStyle = "#E2E8F0"
            ctx.lineWidth = 1
            ctx.beginPath()
            ctx.roundedRect(0.5, 0.5, w - 1, h - 1, 6, 6)
            ctx.fill()
            ctx.stroke()

            var ramY = 20
            var ramH = 7
            var punchTop = ramY + ramH
            var punchMid = punchTop + 20
            var punchTip = punchMid + 17
            var bedY = h - 14
            var dieH = 30
            var dieTop = bedY - dieH

            ctx.font = "bold 10px Consolas"
            ctx.textBaseline = "middle"

            // Extents readout in top-right of diagram
            var ext = function(list) {
                if (!list.length) return "\u2014"
                var a = list[0].x, b = list[list.length - 1].x + list[list.length - 1].w
                return fmt(a) + " \u2026 " + fmt(b)
            }
            ctx.fillStyle = "#64748B"
            ctx.textAlign = "right"
            ctx.fillText("P " + ext(punchList) + "   D " + ext(dieList), w - 8, 10)
            ctx.textAlign = "center"

            // Ram beam & Bed bar
            ctx.fillStyle = "#CBD5E1"
            ctx.fillRect(padX, ramY, w - padX * 2, ramH)
            ctx.fillRect(padX, bedY, w - padX * 2, 7)

            // Punches
            for (var i = 0; i < punchList.length; ++i) {
                var s = punchList[i], x0 = X(s.x) + 0.5, x1 = X(s.x + s.w) - 0.5
                var keep = same(s, otherP)
                ctx.fillStyle = keep ? "#94A3B8" : hot
                ctx.beginPath()
                ctx.moveTo(x0, punchTop)
                ctx.lineTo(x1, punchTop)
                ctx.lineTo(x1, punchMid)
                ctx.lineTo(x1 - Math.min(6, (x1 - x0) / 3), punchTip)
                ctx.lineTo(x0 + Math.min(6, (x1 - x0) / 3), punchTip)
                ctx.lineTo(x0, punchMid)
                ctx.closePath()
                ctx.fill()
                ctx.strokeStyle = "#334155"
                ctx.lineWidth = 1
                ctx.stroke()
                if (x1 - x0 > 18) {
                    ctx.fillStyle = "#FFFFFF"
                    ctx.fillText(fmt(s.w), (x0 + x1) / 2, punchTop + 13)
                }
            }

            // Dies
            for (var j = 0; j < dieList.length; ++j) {
                var d = dieList[j], d0 = X(d.x) + 0.5, d1 = X(d.x + d.w) - 0.5
                var keepD = same(d, otherD)
                ctx.fillStyle = keepD ? "#94A3B8" : hot
                ctx.fillRect(d0, dieTop, d1 - d0, dieH)
                ctx.strokeStyle = "#334155"
                ctx.strokeRect(d0, dieTop, d1 - d0, dieH)
                ctx.beginPath()
                ctx.moveTo(d0, dieTop + 4)
                ctx.lineTo(d1, dieTop + 4)
                ctx.stroke()
                if (d1 - d0 > 18) {
                    ctx.fillStyle = "#FFFFFF"
                    ctx.fillText(fmt(d.w), (d0 + d1) / 2, dieTop + dieH / 2 + 2)
                }
            }

            // Machine centerline
            if (0 >= minX && 0 <= minX + span + 2 * margin) {
                ctx.strokeStyle = "#D97706"
                ctx.setLineDash([3, 3])
                ctx.beginPath()
                ctx.moveTo(X(0), ramY)
                ctx.lineTo(X(0), bedY + 7)
                ctx.stroke()
                ctx.setLineDash([])
                ctx.fillStyle = "#D97706"
                ctx.fillText("\u2104", X(0), (punchTip + dieTop) / 2)
            }
        }
    }
}
