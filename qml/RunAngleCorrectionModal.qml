pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

// RUN angle correction modal (V11 two-column design): measured angle -> compensation for
// the material OVERRIDE (if active) or ALL program bends; EXTERNAL/INTERNAL measurement side.
// Zero animations, crisp Text.NativeRendering, corrected EXTERNAL (outside) / INTERNAL (inside) arcs,
// full-bleed tactile footer with per-corner radii (zero bottom hairline bleed).
Rectangle {
    id: angleCorrectionModal
    objectName: "run-angle-correction-modal"
    property var appState: null
    property var info: null
    property real measured: 90.0
    property string target: "program"
    // "external": reading measured outside the bend.
    // "internal": reading measured inside the bend (supplement = 180° - external).
    property string side: "external"

    readonly property real effectiveMeasured: side === "internal"
        ? Math.round((180 - measured) * 10) / 10
        : measured
    readonly property real desiredAngle: info ? Number(info.desired) : 90.0
    readonly property real errDeg: info ? Math.round((effectiveMeasured - desiredAngle) * 10) / 10 : 0
    readonly property bool hasChange: !!info && Math.abs(errDeg) >= 0.05
    readonly property bool isUnderBent: hasChange && errDeg > 0
    readonly property bool isOverBent: hasChange && errDeg < 0

    readonly property real currentSigned: !info ? 0
        : (target === "material" ? Number(info.materialSignedCompensation) : Number(info.programSignedCompensation))
    readonly property real nextSigned: info
        ? Math.round((currentSigned - (effectiveMeasured - desiredAngle)) * 100) / 100
        : 0

    readonly property color statusAccent: !hasChange ? "#2D83B2" : (isUnderBent ? "#D97706" : "#A82011")
    readonly property color statusBg: !hasChange ? "#F8FAFC" : (isUnderBent ? "#FFFBEB" : "#FEF2F2")
    readonly property color statusBorder: !hasChange ? "#E2E8F0" : (isUnderBent ? "#FDE68A" : "#FECACA")
    readonly property color statusText: !hasChange ? "#334155" : (isUnderBent ? "#92400E" : "#991B1B")

    readonly property string statusHeadline: !hasChange
        ? qsTr("On target \u2014 no change needed")
        : (isUnderBent
            ? qsTr("Under-bent by %1\u00B0 \u2192 bend deeper").arg(Math.abs(errDeg).toFixed(1))
            : qsTr("Over-bent by %1\u00B0 \u2192 bend shallower").arg(Math.abs(errDeg).toFixed(1)))

    readonly property string statusSub: !info ? ""
        : (!hasChange
            ? qsTr("Matches %1\u00B0 target").arg(sideTarget(side).toFixed(1))
            : (target === "material"
                ? qsTr("Updates %1 override").arg(String(info.materialName || "material"))
                : qsTr("Shifts all %1 program bends by %2%3\u00B0")
                    .arg(Number(info.bendCount || 1))
                    .arg((-errDeg) >= 0 ? "+" : "")
                    .arg((-errDeg).toFixed(1))))

    function sideTarget(s) {
        return s === "internal" ? 180 - desiredAngle : desiredAngle
    }

    function setSide(s) {
        if (s === side) return
        measured = Math.round((180 - measured) * 10) / 10
        side = s
    }

    function stepMeasured(delta) {
        const v = Math.round((measured + delta) * 10) / 10
        if (v >= 20 && v <= 160)
            measured = v
    }

    function fmtSigned(v) {
        return (v >= 0 ? "+" : "") + Number(v).toFixed(2) + "\u00B0"
    }

    function openPreview(sample) {
        info = sample
        side = "external"
        measured = sample ? Number(sample.desired) : 90.0
        target = sample && sample.materialOverride ? "material" : "program"
        visible = true
    }

    function open() {
        info = appState ? appState.angleCorrectionInfo() : null
        if (!info) return
        measured = side === "internal" ? 180 - info.desired : info.desired
        target = info.materialOverride ? "material" : "program"
        visible = true
    }

    visible: false
    color: "#99000000"
    MouseArea {
        anchors.fill: parent
        onClicked: angleCorrectionModal.visible = false
    }

    // Main Modal Card (transparent outer shell + per-corner radii = zero bottom hairline bleed)
    Rectangle {
        id: card
        anchors.centerIn: parent
        width: 656
        implicitHeight: cardCol.implicitHeight
        radius: 8
        color: "transparent"
        border.width: 0

        MouseArea { anchors.fill: parent }

        ColumnLayout {
            id: cardCol
            anchors.left: parent.left
            anchors.right: parent.right
            spacing: 0

            // 1. Dynamic 4px Top Accent Bar
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 4
                color: angleCorrectionModal.statusAccent
                topLeftRadius: 8
                topRightRadius: 8
                bottomLeftRadius: 0
                bottomRightRadius: 0
            }

            // 2. Two-Column Body (Left: Dark CAD Blueprint | Right: Crisp Light Controls)
            RowLayout {
                Layout.fillWidth: true
                spacing: 0

                // LEFT COLUMN: Dark CAD Blueprint (236px)
                Rectangle {
                    Layout.preferredWidth: 236
                    Layout.fillHeight: true
                    implicitHeight: leftCol.implicitHeight + 28
                    color: "#1E242B"

                    ColumnLayout {
                        id: leftCol
                        anchors.fill: parent
                        anchors.margins: 14
                        spacing: 10

                        // Header inside Dark Column
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            Text {
                                renderType: Text.NativeRendering
                                text: qsTr("BEND #%1  \u00B7  TARGET %2\u00B0")
                                    .arg(angleCorrectionModal.appState ? (angleCorrectionModal.appState.selectedRunBend + 1) : 1)
                                    .arg(angleCorrectionModal.desiredAngle.toFixed(1))
                                color: "#38BDF8"
                                font.family: "Consolas"
                                font.bold: true
                                font.pixelSize: 10
                            }

                            Text {
                                renderType: Text.NativeRendering
                                text: qsTr("ANGLE CORRECTION")
                                color: "#FFFFFF"
                                font.family: "Segoe UI"
                                font.bold: true
                                font.pixelSize: 16
                                font.letterSpacing: 0.3
                            }
                        }

                        // Dark Blueprint Canvas Card
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Layout.minimumHeight: 132
                            radius: 8
                            color: "#14181F"
                            border.color: "#334155"
                            border.width: 1

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 8
                                spacing: 4

                                Canvas {
                                    id: blueprintCanvas
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    property string sideKind: angleCorrectionModal.side
                                    property real includedDeg: angleCorrectionModal.effectiveMeasured
                                    property real targetDeg: angleCorrectionModal.desiredAngle
                                    onSideKindChanged: requestPaint()
                                    onIncludedDegChanged: requestPaint()
                                    onTargetDegChanged: requestPaint()
                                    onWidthChanged: requestPaint()
                                    onHeightChanged: requestPaint()

                                    onPaint: {
                                        var ctx = getContext("2d")
                                        ctx.reset()
                                        var w = width, h = height
                                        var inc = Math.max(25, Math.min(155, includedDeg)) * Math.PI / 180
                                        var des = Math.max(25, Math.min(155, targetDeg)) * Math.PI / 180
                                        var cx = w * 0.46
                                        var cy = h - 12
                                        var L = Math.min(w * 0.40, h - 22)
                                        var r = L * 0.54

                                        // Ghost target line when measured != programmed
                                        if (Math.abs(includedDeg - targetDeg) >= 0.05) {
                                            ctx.save()
                                            ctx.strokeStyle = "#F59E0B"
                                            ctx.lineWidth = 1.6
                                            ctx.setLineDash([4, 3])
                                            ctx.beginPath()
                                            ctx.moveTo(cx, cy)
                                            ctx.lineTo(cx + L * Math.cos(-des), cy + L * Math.sin(-des))
                                            ctx.stroke()
                                            ctx.restore()
                                        }

                                        // Corrected arcs:
                                        // EXTERNAL = outside the bend (from dashed flat extension -PI to -inc)
                                        // INTERNAL = inside the bend (between both inner flanges -inc to 0)
                                        ctx.strokeStyle = "#38BDF8"
                                        ctx.lineWidth = 2.4
                                        ctx.lineCap = "round"
                                        if (sideKind === "external") {
                                            ctx.save()
                                            ctx.lineWidth = 1.5
                                            ctx.setLineDash([3, 3])
                                            ctx.beginPath()
                                            ctx.moveTo(cx, cy)
                                            ctx.lineTo(cx - L * 0.85, cy)
                                            ctx.stroke()
                                            ctx.restore()

                                            ctx.beginPath()
                                            ctx.arc(cx, cy, r, -Math.PI, -inc, false)
                                            ctx.stroke()
                                        } else {
                                            ctx.beginPath()
                                            ctx.arc(cx, cy, r, -inc, 0, false)
                                            ctx.stroke()
                                        }

                                        // Bent Sheet Profile
                                        ctx.strokeStyle = "#F1F5F9"
                                        ctx.lineWidth = 4.5
                                        ctx.lineCap = "round"
                                        ctx.lineJoin = "round"
                                        ctx.beginPath()
                                        ctx.moveTo(cx + L, cy)
                                        ctx.lineTo(cx, cy)
                                        ctx.lineTo(cx + L * Math.cos(-inc), cy + L * Math.sin(-inc))
                                        ctx.stroke()
                                    }
                                }

                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    renderType: Text.NativeRendering
                                    text: angleCorrectionModal.side.toUpperCase() + "  \u00B7  " + angleCorrectionModal.measured.toFixed(1) + "\u00B0"
                                    color: "#38BDF8"
                                    font.family: "Consolas"
                                    font.bold: true
                                    font.pixelSize: 11
                                }
                            }
                        }

                        // External / Internal Toggle Buttons
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            Repeater {
                                model: ["external", "internal"]
                                delegate: Rectangle {
                                    id: sideBtn
                                    required property string modelData
                                    readonly property bool selected: angleCorrectionModal.side === modelData
                                    objectName: "run-angle-correction-side-" + modelData
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 34
                                    radius: 5
                                    color: selected ? "#2D83B2" : "#2A303A"
                                    border.color: selected ? "#38BDF8" : "#3E4652"
                                    border.width: 1

                                    Text {
                                        anchors.centerIn: parent
                                        renderType: Text.NativeRendering
                                        text: sideBtn.modelData.toUpperCase()
                                        color: sideBtn.selected ? "#FFFFFF" : "#94A3B8"
                                        font.family: "Segoe UI"
                                        font.bold: true
                                        font.pixelSize: 11
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        onClicked: angleCorrectionModal.setSide(sideBtn.modelData)
                                    }
                                }
                            }
                        }
                    }
                }

                // RIGHT COLUMN: Crisp Light Controls (fillWidth)
                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    implicitHeight: rightCol.implicitHeight + 32
                    color: "#FFFFFF"

                    ColumnLayout {
                        id: rightCol
                        anchors.fill: parent
                        anchors.leftMargin: 18
                        anchors.rightMargin: 18
                        anchors.topMargin: 16
                        anchors.bottomMargin: 16
                        spacing: 12

                        // Measured Angle Stepper Block
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            RowLayout {
                                Layout.fillWidth: true
                                Text {
                                    renderType: Text.NativeRendering
                                    text: qsTr("MEASURED ANGLE (%1)").arg(angleCorrectionModal.side.toUpperCase())
                                    color: "#64748B"
                                    font.family: "Segoe UI"
                                    font.bold: true
                                    font.pixelSize: 10
                                    font.letterSpacing: 0.8
                                }
                                Item { Layout.fillWidth: true }
                                Text {
                                    renderType: Text.NativeRendering
                                    text: qsTr("TARGET %1\u00B0").arg(angleCorrectionModal.sideTarget(angleCorrectionModal.side).toFixed(1))
                                    color: "#2D83B2"
                                    font.family: "Consolas"
                                    font.bold: true
                                    font.pixelSize: 10
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6

                                StepBtn { text: "\u22121.0"; onClicked: angleCorrectionModal.stepMeasured(-1.0) }
                                StepBtn { text: "\u22120.1"; onClicked: angleCorrectionModal.stepMeasured(-0.1) }

                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 44
                                    radius: 6
                                    color: "#FFFFFF"
                                    border.color: "#2D83B2"
                                    border.width: 2

                                    TextInput {
                                        id: measuredAngleInput
                                        objectName: "run-angle-correction-input"
                                        anchors.fill: parent
                                        horizontalAlignment: TextInput.AlignHCenter
                                        verticalAlignment: TextInput.AlignVCenter
                                        renderType: Text.NativeRendering
                                        color: "#0F172A"
                                        font.family: "Consolas"
                                        font.bold: true
                                        font.pixelSize: 22
                                        text: angleCorrectionModal.measured.toFixed(1)
                                        inputMethodHints: Qt.ImhFormattedNumbersOnly
                                        onEditingFinished: {
                                            var v = Number(text)
                                            if (isFinite(v) && v > 0 && v < 180)
                                                angleCorrectionModal.measured = Math.round(v * 10) / 10
                                            else
                                                text = angleCorrectionModal.measured.toFixed(1)
                                        }
                                        TapHandler {
                                            onTapped: if (angleCorrectionModal.appState && typeof angleCorrectionModal.appState.openOnScreenKeyboard === "function") {
                                                angleCorrectionModal.appState.openOnScreenKeyboard(
                                                    measuredAngleInput, true, qsTr("MEASURED ANGLE"),
                                                    function(value) {
                                                        var v = Number(value)
                                                        if (isFinite(v) && v > 0 && v < 180)
                                                            angleCorrectionModal.measured = Math.round(v * 10) / 10
                                                    })
                                            }
                                        }
                                    }
                                }

                                StepBtn { text: "+0.1"; onClicked: angleCorrectionModal.stepMeasured(0.1) }
                                StepBtn { text: "+1.0"; onClicked: angleCorrectionModal.stepMeasured(1.0) }
                            }
                        }

                        // Apply Scope Segmented Control
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            Text {
                                renderType: Text.NativeRendering
                                text: qsTr("APPLY TO")
                                color: "#64748B"
                                font.family: "Segoe UI"
                                font.bold: true
                                font.pixelSize: 10
                                font.letterSpacing: 0.8
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 38
                                radius: 6
                                color: "#F1F5F9"
                                border.color: "#CBD5E1"
                                border.width: 1

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.margins: 3
                                    spacing: 3

                                    Rectangle {
                                        objectName: "run-angle-correction-target-material"
                                        readonly property bool enabledState: !!angleCorrectionModal.info && !!angleCorrectionModal.info.materialOverride
                                        readonly property bool selected: angleCorrectionModal.target === "material"
                                        Layout.fillWidth: true
                                        Layout.preferredWidth: 1
                                        Layout.fillHeight: true
                                        radius: 4
                                        opacity: enabledState ? 1.0 : 0.45
                                        color: selected ? "#1E232A" : "transparent"

                                        Text {
                                            anchors.centerIn: parent
                                            width: parent.width - 10
                                            horizontalAlignment: Text.AlignHCenter
                                            elide: Text.ElideRight
                                            renderType: Text.NativeRendering
                                            text: angleCorrectionModal.info && angleCorrectionModal.info.materialName
                                                ? qsTr("MATERIAL (%1)").arg(angleCorrectionModal.info.materialName)
                                                : qsTr("MATERIAL OVERRIDE")
                                            color: parent.selected ? "#FFFFFF" : "#475569"
                                            font.family: "Segoe UI"
                                            font.bold: true
                                            font.pixelSize: 11
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            enabled: parent.enabledState
                                            onClicked: angleCorrectionModal.target = "material"
                                        }
                                    }

                                    Rectangle {
                                        objectName: "run-angle-correction-target-program"
                                        readonly property bool selected: angleCorrectionModal.target === "program"
                                        Layout.fillWidth: true
                                        Layout.preferredWidth: 1
                                        Layout.fillHeight: true
                                        radius: 4
                                        color: selected ? "#1E232A" : "transparent"

                                        Text {
                                            anchors.centerIn: parent
                                            width: parent.width - 10
                                            horizontalAlignment: Text.AlignHCenter
                                            elide: Text.ElideRight
                                            renderType: Text.NativeRendering
                                            text: angleCorrectionModal.info && angleCorrectionModal.info.bendCount
                                                ? qsTr("ALL BENDS (%1)").arg(angleCorrectionModal.info.bendCount)
                                                : qsTr("ALL PROGRAM BENDS")
                                            color: parent.selected ? "#FFFFFF" : "#475569"
                                            font.family: "Segoe UI"
                                            font.bold: true
                                            font.pixelSize: 11
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            onClicked: angleCorrectionModal.target = "program"
                                        }
                                    }
                                }
                            }
                        }

                        // Warning when Program target is selected while Material Override is active
                        Rectangle {
                            visible: !!angleCorrectionModal.info
                                && angleCorrectionModal.target === "program"
                                && !!angleCorrectionModal.info.materialOverride
                            Layout.fillWidth: true
                            implicitHeight: warnTxt.implicitHeight + 12
                            radius: 5
                            color: "#FFFBEB"
                            border.color: "#FDE68A"
                            border.width: 1

                            Text {
                                id: warnTxt
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                wrapMode: Text.WordWrap
                                renderType: Text.NativeRendering
                                text: qsTr("Material override (%1) is active and masks program compensation.")
                                    .arg(angleCorrectionModal.info ? String(angleCorrectionModal.info.materialName || "") : "")
                                color: "#92400E"
                                font.family: "Segoe UI"
                                font.weight: Font.DemiBold
                                font.pixelSize: 11
                            }
                        }

                        // Live Diagnosis & Before -> After Compensation Card
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: diagRow.implicitHeight + 18
                            radius: 6
                            color: angleCorrectionModal.statusBg
                            border.color: angleCorrectionModal.statusBorder
                            border.width: 1

                            RowLayout {
                                id: diagRow
                                anchors.fill: parent
                                anchors.rightMargin: 12
                                spacing: 10

                                Rectangle {
                                    Layout.preferredWidth: 4
                                    Layout.fillHeight: true
                                    topLeftRadius: 6
                                    bottomLeftRadius: 6
                                    color: angleCorrectionModal.statusAccent
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Layout.topMargin: 8
                                    Layout.bottomMargin: 8
                                    spacing: 2

                                    Text {
                                        Layout.fillWidth: true
                                        renderType: Text.NativeRendering
                                        text: angleCorrectionModal.statusHeadline
                                        color: angleCorrectionModal.statusText
                                        font.family: "Segoe UI"
                                        font.bold: true
                                        font.pixelSize: 12
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        renderType: Text.NativeRendering
                                        text: angleCorrectionModal.statusSub
                                        color: "#64748B"
                                        font.family: "Segoe UI"
                                        font.pixelSize: 11
                                        elide: Text.ElideRight
                                    }
                                }

                                RowLayout {
                                    spacing: 5
                                    Text {
                                        renderType: Text.NativeRendering
                                        text: angleCorrectionModal.fmtSigned(angleCorrectionModal.currentSigned)
                                        color: "#64748B"
                                        font.family: "Consolas"
                                        font.bold: true
                                        font.pixelSize: 12
                                    }
                                    Text {
                                        renderType: Text.NativeRendering
                                        text: "\u2192"
                                        color: "#94A3B8"
                                        font.family: "Segoe UI"
                                        font.bold: true
                                        font.pixelSize: 13
                                    }
                                    Text {
                                        renderType: Text.NativeRendering
                                        text: angleCorrectionModal.fmtSigned(angleCorrectionModal.nextSigned)
                                        color: angleCorrectionModal.hasChange ? angleCorrectionModal.statusAccent : "#0F172A"
                                        font.family: "Consolas"
                                        font.bold: true
                                        font.pixelSize: 13
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // 3. Full-Bleed Top Divider
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 1
                color: "#CBD5E1"
            }

            // 4. Full-Bleed Tactile Footer (48px, crisp rounded bottom corners)
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.preferredHeight: 48
                Layout.minimumHeight: 48
                Layout.maximumHeight: 48
                spacing: 0

                Rectangle {
                    Layout.preferredWidth: 236
                    Layout.fillHeight: true
                    topLeftRadius: 0
                    topRightRadius: 0
                    bottomLeftRadius: 8
                    bottomRightRadius: 0
                    color: cancelMouse.pressed ? "#E2E8F0" : "#F8FAFC"

                    Text {
                        anchors.centerIn: parent
                        renderType: Text.NativeRendering
                        text: qsTr("CANCEL")
                        color: "#334155"
                        font.family: "Segoe UI"
                        font.bold: true
                        font.pixelSize: 12
                        font.letterSpacing: 0.5
                    }

                    MouseArea {
                        id: cancelMouse
                        anchors.fill: parent
                        onClicked: angleCorrectionModal.visible = false
                    }
                }

                Rectangle {
                    Layout.preferredWidth: 1
                    Layout.fillHeight: true
                    color: "#CBD5E1"
                }

                Rectangle {
                    objectName: "run-angle-correction-apply"
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    topLeftRadius: 0
                    topRightRadius: 0
                    bottomLeftRadius: 0
                    bottomRightRadius: 8
                    color: angleCorrectionModal.hasChange
                        ? (applyMouse.pressed ? "#14532D" : "#15803D")
                        : "#E2E8F0"

                    Text {
                        anchors.centerIn: parent
                        renderType: Text.NativeRendering
                        text: qsTr("APPLY CORRECTION")
                        color: angleCorrectionModal.hasChange ? "#FFFFFF" : "#64748B"
                        font.family: "Segoe UI"
                        font.bold: true
                        font.pixelSize: 12
                        font.letterSpacing: 0.5
                    }

                    MouseArea {
                        id: applyMouse
                        anchors.fill: parent
                        enabled: angleCorrectionModal.hasChange
                        onClicked: {
                            if (angleCorrectionModal.appState
                                    && typeof angleCorrectionModal.appState.applyMeasuredAngleCorrection === "function"
                                    && angleCorrectionModal.appState.applyMeasuredAngleCorrection(
                                        angleCorrectionModal.effectiveMeasured,
                                        angleCorrectionModal.target)) {
                                angleCorrectionModal.visible = false
                            }
                        }
                    }
                }
            }
        }
    }

    component StepBtn: Rectangle {
        id: sbtn
        property string text: ""
        signal clicked()
        Layout.preferredWidth: 48
        Layout.preferredHeight: 44
        radius: 6
        color: sbtnMouse.pressed ? "#E2E8F0" : "#F1F5F9"
        border.color: "#CBD5E1"
        border.width: 1

        Text {
            anchors.centerIn: parent
            renderType: Text.NativeRendering
            text: sbtn.text
            color: "#1E293B"
            font.family: "Consolas"
            font.bold: true
            font.pixelSize: 12
        }

        MouseArea {
            id: sbtnMouse
            anchors.fill: parent
            onClicked: sbtn.clicked()
        }
    }
}

