import QtQuick
import QtQuick.Layouts

// RUN angle correction: measured angle -> compensation for the next
// sequences. Target: material OVERRIDE (if active) or ALL program bends.
// Measurement side EXTERNAL/INTERNAL (internal = supplement).
Rectangle {
    id: angleCorrectionModal
    objectName: "run-angle-correction-modal"
    property var appState: null
    property var info: null
    property real measured: 90
    property string target: "program"
    // "external": reading equals the programmed angle convention.
    // "internal": reading is the supplement (180° - programmed convention).
    property string side: "external"
    readonly property real effectiveMeasured: side === "internal" ? 180 - measured : measured
    readonly property real currentSigned: !info ? 0
        : (target === "material" ? info.materialSignedCompensation : info.programSignedCompensation)
    readonly property real nextSigned: info
        ? Math.round((currentSigned - (effectiveMeasured - info.desired)) * 100) / 100 : 0
    function setSide(s) {
        if (s === side) return
        measured = Math.round((180 - measured) * 10) / 10
        side = s
    }
    // Same look as RunView SimButton.
    component SimButton: Rectangle {
        id: simButtonRoot
        signal clicked()
        property string label: ""
        property color base: "#374151"
        property bool enabledState: true
        height: 28
        radius: 4
        color: enabledState ? (simButtonMouse.containsMouse ? Qt.lighter(base, 1.15) : base) : "#21262D"
        border.color: enabledState ? Qt.lighter(color, 1.25) : "#374151"
        border.width: 1
        opacity: enabledState ? 1.0 : 0.45
        Text { anchors.centerIn: parent; text: simButtonRoot.label; color: "white"; font.bold: true; font.pixelSize: 11; horizontalAlignment: Text.AlignHCenter }
        MouseArea { id: simButtonMouse; anchors.fill: parent; hoverEnabled: true; enabled: simButtonRoot.enabledState; onClicked: simButtonRoot.clicked() }
    }
    // Designer preview: open with sample data, no program needed.
    function openPreview(sample) {
        info = sample
        measured = side === "internal" ? 180 - info.desired : info.desired
        target = info.materialOverride ? "material" : "program"
        visible = true
    }
    function open() {
        info = appState ? appState.angleCorrectionInfo() : null
        if (!info) return
        measured = side === "internal" ? 180 - info.desired : info.desired
        target = info.materialOverride ? "material" : "program"
        visible = true
    }
    function fmt(v) {
        return (v >= 0 ? "+" : "") + v.toFixed(2) + "° ("
            + (Math.abs(v) < 0.005 ? "0" : Math.abs(v).toFixed(2) + "° " + (v < 0 ? "UNDERBENT" : "OVERBENT")) + ")"
    }
    visible: false
    color: "#99000000"
    MouseArea { anchors.fill: parent; onClicked: angleCorrectionModal.visible = false }

    Rectangle {
        anchors.centerIn: parent
        width: 400
        height: 470
        radius: 8
        color: "#1C1917"
        border.color: "#7C3AED"
        border.width: 2
        MouseArea { anchors.fill: parent }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 14
            spacing: 8
            Text {
                text: "ANGLE CORRECTION · B" + (appState ? appState.selectedRunBend + 1 : "")
                color: "#C4B5FD"; font.bold: true; font.pixelSize: 14
            }
            Text {
                text: angleCorrectionModal.info
                    ? "Programmed " + angleCorrectionModal.info.desired.toFixed(1) + "° · measured angle:" : ""
                color: "#D6D3D1"; font.pixelSize: 12
            }
            Text { text: qsTr("MEASURED FROM"); color: "#A8A29E"; font.pixelSize: 11; font.bold: true; font.letterSpacing: 1 }
            // Measurement side: two selectable cards, each with its own profile
            // diagram highlighting the arc the protractor reads.
            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Repeater {
                    model: ["external", "internal"]
                    delegate: Rectangle {
                        id: sideCard
                        required property string modelData
                        readonly property bool selected: angleCorrectionModal.side === modelData
                        objectName: "run-angle-correction-side-" + modelData
                        Layout.fillWidth: true
                        Layout.preferredHeight: 92
                        radius: 6
                        color: selected ? "#083344" : "#292524"
                        border.color: selected ? "#22D3EE" : "#44403C"
                        border.width: selected ? 2 : 1
                        TapHandler { onTapped: angleCorrectionModal.setSide(sideCard.modelData) }
                        Canvas {
                            id: sideDiagram
                            anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom
                            anchors.margins: 6
                            width: 78
                            property bool active: sideCard.selected
                            property real included: angleCorrectionModal.effectiveMeasured
                            onActiveChanged: requestPaint()
                            onIncludedChanged: requestPaint()
                            onPaint: {
                                var ctx = getContext("2d")
                                ctx.reset()
                                var inc = Math.max(20, Math.min(160, included)) * Math.PI / 180
                                var cx = width * 0.42, cy = height - 10, L = 40
                                ctx.lineCap = "round"; ctx.lineWidth = 5
                                ctx.strokeStyle = active ? "#D6D3D1" : "#78716C"
                                ctx.beginPath(); ctx.moveTo(cx + L, cy); ctx.lineTo(cx, cy)
                                ctx.lineTo(cx + L * Math.cos(-inc), cy + L * Math.sin(-inc)); ctx.stroke()
                                ctx.lineWidth = 2.5; ctx.strokeStyle = active ? "#22D3EE" : "#57534E"
                                ctx.beginPath()
                                if (sideCard.modelData === "internal") {
                                    ctx.setLineDash([3, 3])
                                    ctx.moveTo(cx, cy); ctx.lineTo(cx - L * 0.8, cy); ctx.stroke()
                                    ctx.setLineDash([])
                                    ctx.beginPath(); ctx.arc(cx, cy, 20, -Math.PI, -inc, false)
                                } else {
                                    ctx.arc(cx, cy, 20, -inc, 0, false)
                                }
                                ctx.stroke()
                            }
                        }
                        Column {
                            anchors.left: sideDiagram.right; anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.leftMargin: 6; anchors.rightMargin: 8
                            spacing: 2
                            Text {
                                text: sideCard.modelData === "external" ? qsTr("EXTERNAL") : qsTr("INTERNAL")
                                color: sideCard.selected ? "#CFFAFE" : "#A8A29E"
                                font.bold: true; font.pixelSize: 13
                            }
                            Text {
                                readonly property real v: angleCorrectionModal.info
                                    ? (sideCard.modelData === "internal" ? 180 - angleCorrectionModal.info.desired
                                                                         : angleCorrectionModal.info.desired) : 0
                                text: qsTr("target ") + v.toFixed(1) + "°"
                                color: sideCard.selected ? "#67E8F9" : "#78716C"
                                font.pixelSize: 11
                            }
                        }
                    }
                }
            }
            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                SimButton {
                    objectName: "run-angle-correction-target-material"
                    Layout.fillWidth: true; height: 34
                    label: "MATERIAL OVERRIDE"
                    base: angleCorrectionModal.target === "material" ? "#7C3AED" : "#374151"
                    enabledState: !!angleCorrectionModal.info && angleCorrectionModal.info.materialOverride
                    onClicked: angleCorrectionModal.target = "material"
                }
                SimButton {
                    objectName: "run-angle-correction-target-program"
                    Layout.fillWidth: true; height: 34
                    label: "ALL PROGRAM BENDS"
                    base: angleCorrectionModal.target === "program" ? "#7C3AED" : "#374151"
                    onClicked: angleCorrectionModal.target = "program"
                }
            }
            Text {
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                text: !angleCorrectionModal.info ? ""
                    : (angleCorrectionModal.target === "material"
                       ? "Current override (" + angleCorrectionModal.info.materialName + "): "
                       : "Current B" + (appState.selectedRunBend + 1) + " compensation: ")
                      + angleCorrectionModal.fmt(angleCorrectionModal.currentSigned)
                      + (angleCorrectionModal.target === "program" && angleCorrectionModal.info.materialOverride
                         ? "\nWarning: material override is active and masks program compensation." : "")
                color: "#E9D5FF"; font.pixelSize: 12
            }
            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                SimButton { Layout.preferredWidth: 44; height: 40; label: "−1.0"; onClicked: angleCorrectionModal.measured -= 1 }
                SimButton { Layout.preferredWidth: 44; height: 40; label: "−0.1"; onClicked: angleCorrectionModal.measured = Math.round((angleCorrectionModal.measured - 0.1) * 10) / 10 }
                Rectangle {
                    Layout.fillWidth: true
                    height: 40
                    radius: 4
                    color: "white"
                    TextInput {
                        id: measuredAngleInput
                        objectName: "run-angle-correction-input"
                        anchors.fill: parent
                        horizontalAlignment: TextInput.AlignHCenter
                        verticalAlignment: TextInput.AlignVCenter
                        font.bold: true; font.pixelSize: 18
                        text: angleCorrectionModal.measured.toFixed(1)
                        inputMethodHints: Qt.ImhFormattedNumbersOnly
                        onEditingFinished: {
                            var v = Number(text)
                            if (isFinite(v) && v > 0 && v < 180) angleCorrectionModal.measured = v
                            else text = angleCorrectionModal.measured.toFixed(1)
                        }
                        TapHandler {
                            onTapped: if (appState) appState.openOnScreenKeyboard(
                                measuredAngleInput, true, qsTr("MEASURED ANGLE"),
                                function(value) {
                                    var v = Number(value)
                                    if (isFinite(v) && v > 0 && v < 180) angleCorrectionModal.measured = v
                                })
                        }
                    }
                }
                SimButton { Layout.preferredWidth: 44; height: 40; label: "+0.1"; onClicked: angleCorrectionModal.measured = Math.round((angleCorrectionModal.measured + 0.1) * 10) / 10 }
                SimButton { Layout.preferredWidth: 44; height: 40; label: "+1.0"; onClicked: angleCorrectionModal.measured += 1 }
            }
            Text {
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                readonly property real err: angleCorrectionModal.info
                    ? angleCorrectionModal.effectiveMeasured - angleCorrectionModal.info.desired : 0
                text: !angleCorrectionModal.info ? ""
                    : Math.abs(err) < 0.05 ? "On target: no change."
                    : (err > 0 ? "Under-bent (open) by " : "Over-bent (closed) by ") + Math.abs(err).toFixed(1)
                      + "° → bend " + (err > 0 ? "deeper" : "shallower") + ".\n"
                      + (angleCorrectionModal.target === "material" ? "Override "
                         : "All " + angleCorrectionModal.info.bendCount + " bends shift " + (-err).toFixed(2) + "°. B" + (appState.selectedRunBend + 1) + " ")
                      + angleCorrectionModal.fmt(angleCorrectionModal.currentSigned) + " → "
                      + angleCorrectionModal.fmt(angleCorrectionModal.nextSigned)
                color: "#FBBF24"; font.pixelSize: 12
            }
            Item { Layout.fillHeight: true }
            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                SimButton { Layout.fillWidth: true; height: 38; label: "CANCEL"; onClicked: angleCorrectionModal.visible = false }
                SimButton {
                    objectName: "run-angle-correction-apply"
                    Layout.fillWidth: true; height: 38; label: "APPLY"; base: "#16A34A"
                    enabledState: !!angleCorrectionModal.info && Math.abs(angleCorrectionModal.effectiveMeasured - angleCorrectionModal.info.desired) >= 0.05
                    onClicked: if (appState && appState.applyMeasuredAngleCorrection(angleCorrectionModal.effectiveMeasured, angleCorrectionModal.target)) angleCorrectionModal.visible = false
                }
            }
        }
    }
}
