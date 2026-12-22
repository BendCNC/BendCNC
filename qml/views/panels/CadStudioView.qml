import QtQuick
import QtQuick.Layouts
import "../.." as Production
import "../../core/Units.js" as Units
import "../../core/sheetmetal/CadPreviewGeometry.js" as Geometry

// Expanded CAD import screen. It edits the same CAD rows as CadImportView and
// only plays simulations: nothing here sends a command to the press.
Rectangle {
    id: studio
    objectName: "cad-studio"

    property var appState: null
    property int viewMode: 0          // 0 simulation, 1 flat pattern, 2 folded part
    property bool playing: false
    property bool atDepth: false
    property bool stackOpen: false
    property int dragFrom: -1
    property int dragTo: -1

    signal closeRequested()
    signal importRequested()
    signal toolingDetailsRequested()

    readonly property bool metric: appState ? appState.metricUnits === true : false
    readonly property var rows: appState && appState.cadBends ? appState.cadBends : []
    readonly property int step: appState ? Math.min(appState.cadSelectedBendIndex, rows.length - 1) : -1
    readonly property var bend: step >= 0 ? rows[step] : null
    readonly property bool planning: !!appState && appState.cadUnfoldState === "planning"
    readonly property bool canGenerate: !!appState && appState.cadImported && rows.length > 0
                                        && !appState.cadHasErrors && !planning
    readonly property bool canRerun: !!appState && appState.cadUnfoldPlannerAvailable
                                     && appState.cadUnfoldFileUrl.length > 0 && !planning
    readonly property var records: appState && rows.length > 0
        ? appState.cadProgramBendRecords([]) : ({ bends: [], failedBend: 0 })
    readonly property var record: step >= 0 && step < records.bends.length ? records.bends[step] : ({})
    readonly property string previewJson: appState && appState.cadLoadedJson
        ? JSON.stringify(appState.cadLoadedJson) : ""

    readonly property color ink: "#0F172A"
    readonly property color muted: "#475569"
    readonly property color line: "#CBD5E1"
    readonly property color blue: "#2D83B2"

    color: "#E5E7EB"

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

    function finishDrag() {
        var from = dragFrom, to = dragTo
        dragFrom = -1
        dragTo = -1
        moveRow(from, to)
    }

    function len(value, decimals) {
        return value === undefined || value === null || value === "" || !isFinite(Number(value))
            ? "-" : Units.len(Number(value), metric, decimals)
    }

    function messages(row) {
        return row ? (row.errors || []).concat(row.warnings || []) : []
    }

    function statusColor(row) {
        if (!row || row.status === undefined || row.status === "OK")
            return "#15803D"
        return row.status === "ERROR" ? "#B91C1C" : "#B45309"
    }

    // The scene does not redraw a still frame by itself when the step changes.
    onRecordChanged: syncTimer.restart()
    onAtDepthChanged: syncTimer.restart()
    Timer {
        id: syncTimer
        interval: 60
        onTriggered: if (sceneLoader.item) sceneLoader.item.syncFrame()
    }

    onViewModeChanged: if (viewMode !== 0) playing = false
    onPlanningChanged: if (planning) playing = false

    component Label: Text {
        renderType: Text.NativeRendering
        color: studio.ink
        font.pixelSize: 11
        font.bold: true
        elide: Text.ElideRight
        verticalAlignment: Text.AlignVCenter
    }

    component Mono: Label {
        font.family: "Consolas"
        font.pixelSize: 12
    }

    component StudioButton: Rectangle {
        id: button
        property string label: ""
        property color base: "#2A313C"
        property color textColor: "#FFFFFF"
        property color edge: Qt.lighter(base, 1.35)
        property bool active: true
        signal clicked()
        implicitWidth: caption.implicitWidth + 22
        implicitHeight: 34
        radius: 6
        color: touch.pressed ? Qt.darker(base, 1.15) : base
        border.color: edge
        opacity: active ? 1 : 0.5
        Label {
            id: caption
            anchors.centerIn: parent
            text: button.label
            color: button.textColor
        }
        MouseArea {
            id: touch
            anchors.fill: parent
            enabled: button.active
            cursorShape: Qt.PointingHandCursor
            onClicked: button.clicked()
        }
    }

    component Card: Rectangle {
        radius: 8
        color: "#FFFFFF"
        border.color: studio.line
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 52
            color: "#1E232A"

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                spacing: 8

                StudioButton {
                    objectName: "cad-studio-compact"
                    label: "\u2190  " + qsTr("COMPACT")
                    onClicked: studio.closeRequested()
                }
                StudioButton {
                    objectName: "cad-studio-import"
                    label: "\u2B07  " + qsTr("IMPORT")
                    base: "#1B7A5A"
                    onClicked: studio.importRequested()
                }
                Rectangle {
                    Layout.preferredWidth: 220
                    Layout.preferredHeight: 34
                    radius: 6
                    color: "#14181F"
                    border.color: nameInput.activeFocus ? "#38BDF8" : "#334155"
                    TextInput {
                        id: nameInput
                        objectName: "cad-studio-name-input"
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        verticalAlignment: TextInput.AlignVCenter
                        renderType: TextInput.NativeRendering
                        clip: true
                        selectByMouse: true
                        text: studio.appState ? studio.appState.cadProgramName : ""
                        color: "#F8FAFC"
                        font.family: "Consolas"
                        font.pixelSize: 12
                        font.bold: true
                        onEditingFinished: if (studio.appState) studio.appState.cadProgramName = text
                        TapHandler {
                            onTapped: if (studio.appState) studio.appState.openOnScreenKeyboard(
                                nameInput, false, qsTr("PROGRAM NAME"),
                                function(value) { studio.appState.cadProgramName = value })
                        }
                    }
                }
                Repeater {
                    model: [qsTr("1. BEND SIM"), qsTr("2. FLAT PATTERN"), qsTr("3. 3D FOLDED")]
                    StudioButton {
                        required property string modelData
                        required property int index
                        objectName: "cad-studio-mode-" + index
                        label: modelData
                        base: studio.viewMode === index ? studio.blue : "#2A313C"
                        onClicked: studio.viewMode = index
                    }
                }
                Item { Layout.fillWidth: true }
                Mono {
                    Layout.maximumWidth: 230
                    text: studio.appState ? qsTr("BLANK ") + studio.len(studio.appState.cadFlatWidth, 2)
                                            + " \u00D7 " + studio.len(studio.appState.cadFlatLength, 2) : ""
                    color: "#7DD3FC"
                }
                StudioButton {
                    objectName: "cad-studio-generate"
                    label: studio.planning ? qsTr("PLANNING...") : "\u2713  " + qsTr("GENERATE PROGRAM")
                    base: "#15803D"
                    active: studio.canGenerate
                    onClicked: {
                        studio.playing = false
                        studio.appState.cadAction("generate")
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.margins: 10
            spacing: 10

            // Left: tooling, stack and step details.
            ColumnLayout {
                Layout.preferredWidth: 272
                Layout.maximumWidth: 272
                Layout.fillHeight: true
                spacing: 8

                Card {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumHeight: 120
                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 9
                        spacing: 6
                        RowLayout {
                            Layout.fillWidth: true
                            Label {
                                Layout.fillWidth: true
                                text: qsTr("TOOLING OPTIONS (%1)").arg(toolingList.count)
                                color: "#334155"
                            }
                            StudioButton {
                                implicitHeight: 28
                                label: qsTr("DETAILS")
                                base: "#F0F9FF"
                                edge: "#7DD3FC"
                                textColor: "#0369A1"
                                active: toolingList.count > 0
                                onClicked: studio.toolingDetailsRequested()
                            }
                        }
                        ListView {
                            id: toolingList
                            objectName: "cad-studio-tooling-list"
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true
                            spacing: 5
                            model: studio.appState && studio.appState.cadToolingOptions
                                   ? studio.appState.cadToolingOptions : []
                            delegate: Rectangle {
                                id: option
                                required property var modelData
                                readonly property var meta: modelData.meta || ({})
                                width: toolingList.width
                                height: 62
                                radius: 6
                                opacity: modelData.active || modelData.available ? 1 : 0.5
                                color: modelData.active ? "#F0FDF4" : "#F8FAFC"
                                border.color: modelData.active ? "#15803D" : studio.line
                                border.width: modelData.active ? 2 : 1
                                Column {
                                    anchors.fill: parent
                                    anchors.margins: 7
                                    spacing: 2
                                    Label {
                                        width: parent.width
                                        text: (option.modelData.active ? "\u2713 " : "") + (option.meta.dieName || "-")
                                    }
                                    Label {
                                        width: parent.width
                                        text: option.meta.punchName || "-"
                                        color: studio.muted
                                    }
                                    Mono {
                                        width: parent.width
                                        font.pixelSize: 11
                                        color: option.meta.clear ? "#15803D" : "#B91C1C"
                                        text: option.meta.flangeGauge ? qsTr("Fingers on flange")
                                            : "Ri " + Number(option.meta.predictedInsideRadiusMm).toFixed(2) + " mm \u00B7 "
                                              + (option.meta.clear ? qsTr("clear") : String(option.meta.status || qsTr("not viable")))
                                    }
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    enabled: !option.modelData.active && option.modelData.available === true && !studio.planning
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: studio.appState.selectCadToolingAlternative(option.modelData.index)
                                }
                            }
                            Label {
                                anchors.fill: parent
                                visible: toolingList.count === 0
                                horizontalAlignment: Text.AlignHCenter
                                wrapMode: Text.WordWrap
                                text: studio.planning ? qsTr("Planning...") : qsTr("The planner has no tooling alternatives for this file.")
                                color: "#64748B"
                            }
                        }
                    }
                }

                Card {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 104
                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 9
                        spacing: 4
                        RowLayout {
                            Layout.fillWidth: true
                            Label {
                                Layout.fillWidth: true
                                text: qsTr("PUNCH STACK")
                                color: "#334155"
                            }
                            StudioButton {
                                objectName: "cad-studio-stack-toggle"
                                implicitHeight: 28
                                label: qsTr("FULL WIDTH")
                                base: "#F0F9FF"
                                edge: "#7DD3FC"
                                textColor: "#0369A1"
                                active: studio.bend !== null
                                onClicked: studio.stackOpen = true
                            }
                        }
                        CadToolStackBar {
                            Layout.fillWidth: true
                            bend: studio.bend
                            metric: studio.metric
                        }
                    }
                }

                Card {
                    Layout.fillWidth: true
                    Layout.preferredHeight: inspector.implicitHeight + 18
                    ColumnLayout {
                        id: inspector
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 9
                        spacing: 4
                        Label {
                            text: studio.bend ? qsTr("STEP %1 \u00B7 BEND %2").arg(studio.step + 1).arg(studio.bend.id) : qsTr("SELECT A STEP")
                            color: "#334155"
                        }
                        Repeater {
                            model: !studio.bend ? [] : [
                                [qsTr("Punch"), studio.bend.punchName || studio.bend.punch || "-"],
                                [qsTr("Die"), studio.bend.dieName || studio.bend.vdie || "-"],
                                [qsTr("Setup"), studio.bend.setupLabel || studio.bend.setup || "-"],
                                [qsTr("Tonnage"), (studio.bend.tonnage || "-") + " T"],
                                [qsTr("BG X"), studio.len(studio.bend.bg, 4)]
                            ]
                            RowLayout {
                                required property var modelData
                                Layout.fillWidth: true
                                spacing: 6
                                Label { Layout.preferredWidth: 58; text: modelData[0]; color: "#64748B" }
                                Label { Layout.fillWidth: true; text: modelData[1]; horizontalAlignment: Text.AlignRight }
                            }
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            visible: studio.bend !== null
                            Label { Layout.fillWidth: true; text: qsTr("BG R (in)"); color: "#64748B" }
                            Rectangle {
                                Layout.preferredWidth: 96
                                Layout.preferredHeight: 30
                                radius: 5
                                color: "#F0F9FF"
                                border.color: "#7DD3FC"
                                TextInput {
                                    id: bgrInput
                                    objectName: "cad-studio-bgr-input"
                                    anchors.fill: parent
                                    horizontalAlignment: TextInput.AlignHCenter
                                    verticalAlignment: TextInput.AlignVCenter
                                    renderType: TextInput.NativeRendering
                                    selectByMouse: true
                                    text: studio.bend && studio.bend.bgr !== undefined ? studio.bend.bgr : ""
                                    validator: DoubleValidator { notation: DoubleValidator.StandardNotation }
                                    color: "#0369A1"
                                    font.family: "Consolas"
                                    font.pixelSize: 13
                                    font.bold: true
                                    onEditingFinished: if (studio.bend && text !== studio.bend.bgr)
                                        studio.appState.updateCadBendR(studio.step, text)
                                    TapHandler {
                                        onTapped: if (studio.bend) studio.appState.openOnScreenKeyboard(
                                            bgrInput, true, qsTr("BACK GAUGE R"),
                                            function(value) { studio.appState.updateCadBendR(studio.step, value) })
                                    }
                                }
                            }
                        }
                        Label {
                            Layout.fillWidth: true
                            visible: text.length > 0
                            text: studio.messages(studio.bend).join(" \u00B7 ")
                            color: studio.statusColor(studio.bend)
                            wrapMode: Text.WordWrap
                            maximumLineCount: 3
                        }
                    }
                }
            }

            // Centre: simulation, flat pattern or folded part.
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: 8
                color: "#1E293B"
                border.color: "#334155"
                clip: true

                Item {
                    anchors.fill: parent
                    anchors.margins: 1
                    visible: studio.viewMode === 0

                    Item {
                        id: sceneHost
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.bottom: transport.top
                        clip: true
                        visible: studio.records.failedBend === 0 && studio.rows.length > 0

                        Production.RunExecutionCanvas {
                            id: simCanvas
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
                            selectedBendIndex: Math.max(0, studio.step)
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
                        Loader {
                            id: sceneLoader
                            objectName: "cad-studio-live-3d"
                            anchors.fill: parent
                            z: 3
                            active: studio.viewMode === 0 && sceneHost.visible
                                    && !(studio.appState && studio.appState.popupVisible)
                            source: "../../LiveScene3D.qml"
                            onLoaded: item.canvas = simCanvas
                            onStatusChanged: if (status === Loader.Error)
                                console.warn("[cad-studio] Qt Quick 3D view unavailable; using 2D side view")
                        }
                    }

                    Label {
                        anchors.centerIn: sceneHost
                        width: sceneHost.width - 60
                        visible: !sceneHost.visible
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        font.pixelSize: 14
                        color: "#FCA5A5"
                        text: studio.records.failedBend > 0
                            ? qsTr("Step %1 cannot be simulated or generated with the selected punch, die, material and thickness.").arg(studio.records.failedBend)
                            : qsTr("No bends to simulate")
                    }

                    Rectangle {
                        id: transport
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        height: 46
                        color: "#0F172A"
                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 8
                            spacing: 6
                            StudioButton {
                                label: qsTr("PREV")
                                active: studio.step > 0
                                onClicked: { studio.playing = false; studio.selectStep(studio.step - 1) }
                            }
                            StudioButton {
                                objectName: "cad-studio-play"
                                label: studio.playing ? qsTr("STOP SIM") : qsTr("PLAY SIM")
                                base: studio.playing ? "#B45309" : "#15803D"
                                active: sceneHost.visible && !studio.planning
                                onClicked: { studio.atDepth = false; studio.playing = !studio.playing }
                            }
                            StudioButton {
                                label: qsTr("NEXT")
                                active: studio.step + 1 < studio.rows.length
                                onClicked: { studio.playing = false; studio.selectStep(studio.step + 1) }
                            }
                            StudioButton {
                                label: qsTr("AT DEPTH")
                                base: studio.atDepth ? studio.blue : "#2A313C"
                                active: sceneHost.visible && !studio.playing
                                onClicked: studio.atDepth = !studio.atDepth
                            }
                            Mono {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignRight
                                color: "#CBD5E1"
                                text: studio.bend ? qsTr("SIMULATION \u00B7 STEP %1/%2 \u00B7 BEND %3 \u00B7 %4\u00B0")
                                    .arg(studio.step + 1).arg(studio.rows.length).arg(studio.bend.id).arg(studio.bend.angle || "-") : ""
                            }
                        }
                    }
                }

                Loader {
                    anchors.fill: parent
                    active: studio.viewMode === 1
                    sourceComponent: CadFlatPatternView {
                        id: flatView
                        cadJson: studio.appState ? studio.appState.cadLoadedJson : null
                        rows: studio.rows
                        activeId: Geometry.rowBendId(studio.bend)
                        metric: studio.metric
                        Row {
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: 10
                            spacing: 5
                            StudioButton { label: "\u2212"; onClicked: flatView.zoom = Math.max(0.6, flatView.zoom - 0.2) }
                            StudioButton { label: Math.round(flatView.zoom * 100) + "%"; onClicked: flatView.zoom = 1 }
                            StudioButton { label: "+"; onClicked: flatView.zoom = Math.min(3, flatView.zoom + 0.2) }
                        }
                    }
                }

                Loader {
                    anchors.fill: parent
                    active: studio.viewMode === 2
                    sourceComponent: CadFoldedPartView {
                        id: foldedView
                        cadJson: studio.appState ? studio.appState.cadLoadedJson : null
                        rows: studio.rows
                        step: studio.step
                        metric: studio.metric
                        Row {
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: 10
                            spacing: 5
                            StudioButton { label: qsTr("ISO"); onClicked: foldedView.setView(-35, 30) }
                            StudioButton { label: qsTr("SIDE"); onClicked: foldedView.setView(-90, 0) }
                            StudioButton { label: qsTr("TOP"); onClicked: foldedView.setView(0, 85) }
                            StudioButton { label: "\u2212"; onClicked: foldedView.zoom = Math.max(0.4, foldedView.zoom - 0.2) }
                            StudioButton { label: "+"; onClicked: foldedView.zoom = Math.min(4, foldedView.zoom + 0.2) }
                            StudioButton {
                                objectName: "cad-studio-fold-step"
                                label: foldedView.upToStep ? qsTr("FOLD: UP TO STEP") : qsTr("FOLD: FINISHED")
                                base: foldedView.upToStep ? studio.blue : "#2A313C"
                                onClicked: foldedView.upToStep = !foldedView.upToStep
                            }
                        }
                    }
                }

                // Punch and die stacks to scale over the full centre width.
                Rectangle {
                    objectName: "cad-studio-stack-overlay"
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.margins: 8
                    height: 216
                    z: 20
                    visible: studio.stackOpen && studio.bend !== null
                    radius: 8
                    color: "#FFFFFF"
                    border.color: studio.line
                    MouseArea { anchors.fill: parent }
                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 6
                        RowLayout {
                            Layout.fillWidth: true
                            Label {
                                Layout.fillWidth: true
                                font.pixelSize: 13
                                text: studio.bend ? qsTr("SEGMENT STACK \u00B7 STEP %1 \u00B7 BEND %2").arg(studio.step + 1).arg(studio.bend.id) : ""
                            }
                            StudioButton { label: qsTr("CLOSE"); onClicked: studio.stackOpen = false }
                        }
                        Repeater {
                            model: ["punch", "die"]
                            ColumnLayout {
                                id: stackRow
                                required property string modelData
                                readonly property bool isShort: !!studio.bend && (modelData === "die"
                                    ? studio.bend.dieInventoryShortage === true : studio.bend.punchInventoryShortage === true)
                                Layout.fillWidth: true
                                spacing: 2
                                Label {
                                    text: (stackRow.modelData === "die" ? qsTr("DIE") : qsTr("PUNCH"))
                                        + " \u00B7 " + studio.len(stackBar.stack.total, 2)
                                        + (stackRow.isShort ? " \u00B7 " + qsTr("INVENTORY SHORT") : "")
                                    color: stackRow.isShort ? "#B91C1C" : studio.muted
                                }
                                CadToolStackBar {
                                    id: stackBar
                                    Layout.fillWidth: true
                                    kind: stackRow.modelData
                                    bend: studio.bend
                                    metric: studio.metric
                                }
                            }
                        }
                    }
                }
            }

            // Right: sequence.
            Card {
                Layout.preferredWidth: 304
                Layout.maximumWidth: 304
                Layout.fillHeight: true
                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 9
                    spacing: 7
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        StudioButton {
                            objectName: "cad-studio-rerun"
                            Layout.fillWidth: true
                            label: studio.planning ? qsTr("PLANNING...") : qsTr("RE-RUN PLANNER")
                            base: studio.blue
                            active: studio.canRerun
                            onClicked: studio.appState.rerunCadUnfoldPlan()
                        }
                        StudioButton {
                            objectName: "cad-studio-restore"
                            label: qsTr("RESTORE")
                            base: "#F1F5F9"
                            edge: studio.line
                            textColor: studio.ink
                            active: !!studio.appState && studio.appState.cadManualSequenceOverride
                            onClicked: if (studio.appState.restoreCadSuggestedOrder()) studio.selectStep(0)
                        }
                    }
                    Label {
                        text: studio.dragFrom >= 0 ? qsTr("MOVE TO STEP %1").arg(studio.dragTo + 1)
                                                   : qsTr("BEND SEQUENCE (DRAG \u2261 TO REORDER)")
                        color: studio.dragFrom >= 0 ? "#0369A1" : "#334155"
                    }
                    Flickable {
                        id: sequenceFlick
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        contentWidth: width
                        contentHeight: sequenceColumn.height
                        interactive: studio.dragFrom < 0
                        boundsBehavior: Flickable.StopAtBounds
                        Column {
                            id: sequenceColumn
                            width: sequenceFlick.width
                            spacing: 6
                            Repeater {
                                model: studio.rows
                                Item {
                                    id: card
                                    required property int index
                                    required property var modelData
                                    readonly property bool selected: studio.step === index
                                    readonly property bool target: studio.dragFrom >= 0 && studio.dragTo === index && studio.dragFrom !== index
                                    readonly property var change: studio.appState ? studio.appState.toolChangeBeforeBend(studio.rows, index) : null
                                    objectName: "cad-studio-step-" + index
                                    width: sequenceColumn.width
                                    height: body.height + (change ? 28 : 0)
                                    opacity: studio.dragFrom === index ? 0.5 : 1

                                    Rectangle {
                                        visible: !!card.change
                                        width: parent.width
                                        height: 24
                                        radius: 4
                                        color: "#FFFBEB"
                                        border.color: "#F59E0B"
                                        Label {
                                            anchors.fill: parent
                                            anchors.leftMargin: 8
                                            anchors.rightMargin: 8
                                            text: card.change ? qsTr("TOOL CHANGE") + " \u00B7 " + card.change.summary : ""
                                            color: "#92400E"
                                        }
                                    }
                                    Rectangle {
                                        id: body
                                        anchors.bottom: parent.bottom
                                        width: parent.width
                                        height: 76
                                        radius: 7
                                        color: card.selected ? "#EBF5FF" : "#FFFFFF"
                                        border.color: card.target ? "#0284C7" : card.modelData.status === "ERROR" ? "#EF4444"
                                                      : card.selected ? studio.blue : studio.line
                                        border.width: card.selected || card.target ? 2 : 1
                                        MouseArea {
                                            anchors.fill: parent
                                            onClicked: studio.selectStep(card.index)
                                        }
                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.margins: 6
                                            spacing: 6
                                            Rectangle {
                                                Layout.preferredWidth: 34
                                                Layout.fillHeight: true
                                                radius: 5
                                                color: "#F1F5F9"
                                                Label {
                                                    anchors.centerIn: parent
                                                    horizontalAlignment: Text.AlignHCenter
                                                    text: "\u2261\n" + (card.index + 1)
                                                    color: studio.blue
                                                    font.pixelSize: 14
                                                }
                                                MouseArea {
                                                    anchors.fill: parent
                                                    preventStealing: true
                                                    cursorShape: Qt.SizeVerCursor
                                                    onPressed: {
                                                        studio.playing = false
                                                        studio.selectStep(card.index)
                                                        studio.dragFrom = card.index
                                                        studio.dragTo = card.index
                                                    }
                                                    onPositionChanged: function(mouse) {
                                                        var y = mapToItem(sequenceColumn, mouse.x, mouse.y).y
                                                        var hit = sequenceColumn.childAt(4, y)
                                                        if (hit && hit.index !== undefined)
                                                            studio.dragTo = hit.index
                                                        else if (y < 0)
                                                            studio.dragTo = 0
                                                        else if (y >= sequenceColumn.height)
                                                            studio.dragTo = studio.rows.length - 1
                                                    }
                                                    onReleased: studio.finishDrag()
                                                    onCanceled: { studio.dragFrom = -1; studio.dragTo = -1 }
                                                }
                                            }
                                            ColumnLayout {
                                                Layout.fillWidth: true
                                                spacing: 3
                                                RowLayout {
                                                    Layout.fillWidth: true
                                                    Mono {
                                                        Layout.fillWidth: true
                                                        font.pixelSize: 13
                                                        text: String(card.modelData.id) + " \u00B7 " + (card.modelData.angle || "-") + "\u00B0 "
                                                              + (card.modelData.dir === "DOWN" ? "\u2193" : "\u2191")
                                                    }
                                                    Label {
                                                        text: card.modelData.status || "OK"
                                                        color: studio.statusColor(card.modelData)
                                                    }
                                                }
                                                Mono {
                                                    Layout.fillWidth: true
                                                    font.pixelSize: 11
                                                    color: "#334155"
                                                    text: "W " + studio.len(card.modelData.width, 2) + " \u00B7 " + (card.modelData.tonnage || "-") + " T"
                                                }
                                                Mono {
                                                    Layout.fillWidth: true
                                                    font.pixelSize: 11
                                                    color: studio.muted
                                                    text: "X " + studio.len(card.modelData.bg, 3) + " \u00B7 R " + studio.len(card.modelData.bgr, 3)
                                                }
                                            }
                                            StudioButton {
                                                Layout.preferredWidth: 58
                                                Layout.fillHeight: true
                                                label: card.modelData.locked ? qsTr("LOCK") : qsTr("AUTO")
                                                base: card.modelData.locked ? "#FEF3C7" : "#F1F5F9"
                                                edge: card.modelData.locked ? "#F59E0B" : studio.line
                                                textColor: card.modelData.locked ? "#92400E" : studio.muted
                                                onClicked: { studio.selectStep(card.index); studio.appState.toggleCadBendLock(card.index) }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                    Label {
                        Layout.fillWidth: true
                        text: studio.appState ? studio.appState.cadStatusMessage : ""
                        color: studio.appState && studio.appState.cadHasErrors ? "#B91C1C" : studio.muted
                        wrapMode: Text.WordWrap
                        maximumLineCount: 3
                    }
                }
            }
        }
    }

    // The compact page (and its progress card) is underneath while loading.
    Rectangle {
        anchors.fill: parent
        z: 100
        visible: studio.appState ? studio.appState.cadLoadBusy : false
        color: "#B0000000"
        MouseArea { anchors.fill: parent; hoverEnabled: true; preventStealing: true }
        Label {
            anchors.centerIn: parent
            color: "#FFFFFF"
            font.pixelSize: 18
            text: studio.appState ? qsTr("Processing CAD file...") + " "
                                    + Math.round(studio.appState.cadLoadProgress * 100) + " %" : ""
        }
    }
}
