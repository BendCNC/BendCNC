pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import "core/Units.js" as Units

// Bend list shown in RUN for programs without a 3D design.
// Master-detail Split Dashboard (S4): compact drag-reorderable sequence rail
// on the left paired with a wide CNC step inspector on the right.
Rectangle {
    id: root
    property var bends: []
    property int selectedIndex: -1
    property bool metric: false
    property bool locked: false
    signal bendSelected(int index)
    signal editRequested(int index)
    signal deleteRequested(int index)
    signal moveRequested(int from, int to)

    readonly property int safeIdx: (bends && bends.length > 0 && selectedIndex >= 0 && selectedIndex < bends.length)
        ? selectedIndex : 0
    readonly property var selBend: (bends && bends.length > 0) ? (bends[safeIdx] || ({})) : ({})
    readonly property real selCompNum: numericValue(selBend.compensation, 0.0)
    readonly property real selTonsNum: numericValue(selBend.tonnage, 0.0)

    // Same limits as the CAD checks in AppState: one ram, whole machine.
    readonly property real ramTons: 12.5
    readonly property real machineTons: 25.0
    readonly property int maxStepDots: 8
    readonly property int firstStepDot: Math.max(0, Math.min(safeIdx - 4, (bends ? bends.length : 0) - maxStepDots))

    readonly property int rowHeight: 66
    readonly property int rowSpacing: 6
    readonly property int rowPitch: rowHeight + rowSpacing

    color: "#E5E7EB"

    function textValue(value, fallback) {
        return value === undefined || value === null || String(value).length === 0 ? fallback : String(value)
    }

    function numericValue(value, fallback) {
        var n = Number(value)
        return isFinite(n) ? n : fallback
    }

    function tonnageLevel(value) {
        var tons = numericValue(value, 0)
        return tons > machineTons ? 2 : (tons > ramTons ? 1 : 0)
    }

    function tonnageColor(value) {
        return ["#15803D", "#B45309", "#DC2626"][tonnageLevel(value)]
    }

    function lenNum(value) {
        if (metric) {
            return Units.lenText(textValue(value, "0"), true, false)
        }
        return textValue(value, "0.0000")
    }

    // Units switches from mm to cm at 100 mm, so the unit depends on the value.
    function lenUnit(value) {
        return Units.lenUnit(textValue(value, "0"), metric)
    }

    function thickText(value) {
        if (metric)
            return Units.lenText(textValue(value, "0"), true)
        return textValue(value, "0.0000") + "\""
    }

    function speedNum(value) {
        var raw = Units.speedText(textValue(value, "100.0"), metric)
        var n = Number(raw)
        if (!isFinite(n))
            return raw
        return n >= 100 ? n.toFixed(0) : n.toFixed(1)
    }

    function speedUnit() {
        return Units.speedLabel(metric)
    }

    function showSelected() {
        if (selectedIndex >= 0 && selectedIndex < seqLv.count)
            seqLv.positionViewAtIndex(selectedIndex, ListView.Contain)
    }
    onSelectedIndexChanged: Qt.callLater(showSelected)

    // Splits "Name [part]" or "Name (e.g. grade)" into a title and a detail line.
    function nameParts(value, fallback) {
        var full = textValue(value, fallback)
        var match = /^(.*\S)\s*(?:\[([^\]]+)\]|\((e\.g\.[^)]*)\))\s*$/.exec(full)
        return match ? { title: match[1], detail: match[2] || match[3] } : { title: full, detail: "" }
    }

    component InfoTile: Rectangle {
        id: tile
        property string caption: ""
        property string title: ""
        property string detail: ""
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        Layout.preferredHeight: 46
        radius: 6

        ColumnLayout {
            anchors.fill: parent
            anchors.leftMargin: 9
            anchors.rightMargin: 9
            anchors.topMargin: 5
            anchors.bottomMargin: 5
            spacing: 0
            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                Text {
                    renderType: Text.NativeRendering
                    text: tile.caption
                    color: "#FFFFFF"
                    font.family: "Segoe UI"
                    font.bold: true
                    font.pixelSize: 9
                }
                Text {
                    Layout.fillWidth: true
                    renderType: Text.NativeRendering
                    text: tile.detail
                    color: "#FFFFFF"
                    font.family: "Consolas"
                    font.bold: true
                    font.pixelSize: 10
                    horizontalAlignment: Text.AlignRight
                    elide: Text.ElideRight
                }
            }
            Text {
                Layout.fillWidth: true
                renderType: Text.NativeRendering
                text: tile.title
                color: "#FFFFFF"
                font.family: "Segoe UI"
                font.bold: true
                font.pixelSize: 15
                fontSizeMode: Text.HorizontalFit
                minimumPixelSize: 10
                elide: Text.ElideRight
            }
        }
    }

    component MiniIconBtn: Rectangle {
        id: mb
        property string iconSource: ""
        property color base: "#2D83B2"
        property color hot: "#0369A1"
        signal clicked()
        radius: 5
        color: root.locked ? "#94A3B8"
             : (mbMa.pressed ? Qt.darker(hot, 1.1) : (mbMa.containsMouse ? hot : base))
        opacity: root.locked ? 0.45 : 1.0
        Image {
            anchors.centerIn: parent
            width: 12
            height: 12
            source: mb.iconSource
            fillMode: Image.PreserveAspectFit
        }
        MouseArea {
            id: mbMa
            anchors.fill: parent
            enabled: !root.locked
            hoverEnabled: true
            cursorShape: root.locked ? Qt.ArrowCursor : Qt.PointingHandCursor
            onClicked: mb.clicked()
        }
    }

    // Empty State Overlay (covers workspace cleanly while keeping ListView alive for tests)
    Rectangle {
        visible: seqLv.count === 0
        anchors.fill: parent
        anchors.margins: 10
        radius: 8
        color: "#FFFFFF"
        border.color: "#CBD5E1"
        border.width: 1
        z: 10

        ColumnLayout {
            anchors.centerIn: parent
            spacing: 10
            Rectangle {
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: 52
                Layout.preferredHeight: 52
                radius: 26
                color: "#F0F9FF"
                border.color: "#BAE6FD"
                border.width: 2
                Text {
                    anchors.centerIn: parent
                    renderType: Text.NativeRendering
                    text: "\u2630"
                    color: "#2D83B2"
                    font.bold: true
                    font.pixelSize: 22
                }
            }
            Text {
                Layout.alignment: Qt.AlignHCenter
                renderType: Text.NativeRendering
                text: qsTr("NO BEND MOVES AVAILABLE")
                color: "#0F172A"
                font.family: "Segoe UI"
                font.bold: true
                font.pixelSize: 16
            }
            Text {
                Layout.alignment: Qt.AlignHCenter
                renderType: Text.NativeRendering
                text: qsTr("Add bends in Create Bend or load a saved program to begin.")
                color: "#64748B"
                font.family: "Segoe UI"
                font.pixelSize: 12
            }
        }
    }

    // =========================================================================
    // MASTER-DETAIL SPLIT LAYOUT (Compact Left Rail + Wide Right Dashboard)
    // =========================================================================
    RowLayout {
        anchors.fill: parent
        anchors.margins: 8
        spacing: 8
        visible: seqLv.count > 0

        // ---------------------------------------------------------------------
        // LEFT PANE: COMPACT BEND SEQUENCE RAIL
        // ---------------------------------------------------------------------
        Rectangle {
            Layout.preferredWidth: Math.min(354, Math.max(268, Math.round((root.width - 24) * 0.425)))
            Layout.fillHeight: true
            radius: 8
            color: "#FFFFFF"
            border.color: "#CBD5E1"
            border.width: 1
            clip: true

            ColumnLayout {
                anchors.fill: parent
                spacing: 0

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 34
                    color: "#1E232A"
                    topLeftRadius: 8
                    topRightRadius: 8
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 6
                        Text {
                            renderType: Text.NativeRendering
                            text: qsTr("BEND SEQUENCE")
                            color: "#FFFFFF"
                            font.family: "Segoe UI"
                            font.bold: true
                            font.pixelSize: 11
                            font.letterSpacing: 0.4
                        }
                        Rectangle {
                            Layout.preferredHeight: 18
                            implicitWidth: cntT.implicitWidth + 10
                            radius: 4
                            color: "#2D83B2"
                            Text {
                                id: cntT
                                anchors.centerIn: parent
                                renderType: Text.NativeRendering
                                text: (root.safeIdx + 1) + "/" + seqLv.count
                                color: "#FFFFFF"
                                font.family: "Consolas"
                                font.bold: true
                                font.pixelSize: 10
                            }
                        }
                        Item { Layout.fillWidth: true }
                        Text {
                            renderType: Text.NativeRendering
                            text: root.locked ? qsTr("\uD83D\uDD12 LOCKED") : qsTr("\u22EE\u22EE DRAG")
                            color: root.locked ? "#FBBF24" : "#94A3B8"
                            font.family: "Segoe UI"
                            font.bold: true
                            font.pixelSize: 10
                        }
                    }
                }

                ListView {
                    id: seqLv
                    objectName: "program-bend-list-view"
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    topMargin: 7
                    bottomMargin: 7
                    leftMargin: 7
                    rightMargin: 7
                    spacing: root.rowSpacing
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    property int dragFrom: -1
                    property int dragTo: -1
                    interactive: dragFrom < 0
                    model: root.bends ? root.bends.length : 0

                    ScrollBar.vertical: ScrollBar {
                        visible: seqLv.contentHeight > seqLv.height
                        width: 7
                        background: Item {}
                        contentItem: Rectangle {
                            radius: 4
                            color: "#94A3B8"
                        }
                    }

                    delegate: Item {
                        id: sr
                        required property int index
                        readonly property var bend: root.bends[index] || ({})
                        readonly property bool sel: root.selectedIndex === index
                        readonly property bool isDrop: seqLv.dragFrom >= 0
                            && seqLv.dragTo === index
                            && seqLv.dragFrom !== index
                        width: seqLv.width - 14 - (seqLv.contentHeight > seqLv.height ? 9 : 0)
                        height: root.rowHeight
                        z: sh.pressed ? 20 : 1

                        // Drop insertion indicator bar
                        Rectangle {
                            visible: sr.isDrop
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: seqLv.dragFrom > sr.index ? parent.top : undefined
                            anchors.bottom: seqLv.dragFrom < sr.index ? parent.bottom : undefined
                            anchors.topMargin: -4
                            anchors.bottomMargin: -4
                            height: 3
                            radius: 2
                            color: "#2D83B2"
                            z: 30
                        }

                        Rectangle {
                            objectName: "program-bend-card-" + sr.index
                            y: sh.pressed ? sh.offset : 0
                            width: parent.width
                            height: parent.height
                            radius: 7
                            clip: true
                            color: sr.sel ? "#EBF5FF" : (srHover.containsMouse ? "#F8FAFC" : "#FFFFFF")
                            border.color: sr.sel ? "#2D83B2" : "#CBD5E1"
                            border.width: sr.sel ? 2 : 1

                            Rectangle {
                                visible: sr.sel
                                anchors.left: parent.left
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                anchors.topMargin: parent.radius
                                anchors.bottomMargin: parent.radius
                                width: 4
                                color: "#2D83B2"
                            }

                            MouseArea {
                                id: srHover
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.bendSelected(sr.index)
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 8
                                anchors.rightMargin: 7
                                spacing: 6

                                // Drag Grip + Step Badge
                                Item {
                                    Layout.preferredWidth: 44
                                    Layout.fillHeight: true
                                    RowLayout {
                                        anchors.centerIn: parent
                                        spacing: 4
                                        Grid {
                                            columns: 2
                                            spacing: 2
                                            opacity: root.locked ? 0.22 : 0.85
                                            Repeater {
                                                model: 6
                                                Rectangle { width: 4; height: 4; radius: 2; color: "#94A3B8" }
                                            }
                                        }
                                        Rectangle {
                                            Layout.preferredWidth: 26
                                            Layout.preferredHeight: 26
                                            radius: 13
                                            color: sr.sel ? "#2D83B2" : "#1E293B"
                                            Text {
                                                anchors.centerIn: parent
                                                renderType: Text.NativeRendering
                                                text: "#" + (sr.index + 1)
                                                color: "#FFFFFF"
                                                font.family: "Consolas"
                                                font.bold: true
                                                font.pixelSize: sr.index >= 9 ? 9 : 10
                                            }
                                        }
                                    }
                                    MouseArea {
                                        id: sh
                                        objectName: "program-bend-handle-" + sr.index
                                        property real startY: 0
                                        property real offset: 0
                                        anchors.fill: parent
                                        enabled: !root.locked
                                        preventStealing: true
                                        cursorShape: root.locked ? Qt.ArrowCursor : Qt.SizeVerCursor
                                        onPressed: function(m) {
                                            offset = 0
                                            startY = mapToItem(seqLv, m.x, m.y).y
                                            seqLv.dragFrom = sr.index
                                            seqLv.dragTo = sr.index
                                        }
                                        onPositionChanged: function(m) {
                                            if (!pressed)
                                                return
                                            offset = mapToItem(seqLv, m.x, m.y).y - startY
                                            seqLv.dragTo = Math.max(0, Math.min(seqLv.count - 1,
                                                sr.index + Math.round(offset / root.rowPitch)))
                                        }
                                        onReleased: {
                                            var tgt = Math.max(0, Math.min(seqLv.count - 1,
                                                sr.index + Math.round(offset / root.rowPitch)))
                                            offset = 0
                                            seqLv.dragFrom = -1
                                            seqLv.dragTo = -1
                                            if (tgt !== sr.index)
                                                root.moveRequested(sr.index, tgt)
                                            else
                                                root.bendSelected(sr.index)
                                        }
                                        onCanceled: {
                                            offset = 0
                                            seqLv.dragFrom = -1
                                            seqLv.dragTo = -1
                                        }
                                    }
                                }

                                // Angle
                                Text {
                                    Layout.preferredWidth: 54
                                    renderType: Text.NativeRendering
                                    text: root.textValue(sr.bend.angle, "90.0") + "\u00B0"
                                    color: sr.sel ? "#0369A1" : "#0F172A"
                                    font.family: "Consolas"
                                    font.bold: true
                                    font.pixelSize: 16
                                }

                                // Name + Compact X & Tonnage
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2
                                    Text {
                                        Layout.fillWidth: true
                                        renderType: Text.NativeRendering
                                        text: root.textValue(sr.bend.name, "Bend")
                                        color: "#0F172A"
                                        font.family: "Segoe UI"
                                        font.bold: true
                                        font.pixelSize: 12
                                        elide: Text.ElideRight
                                    }
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 5
                                        Text {
                                            renderType: Text.NativeRendering
                                            text: "X " + root.lenNum(sr.bend.x) + (root.metric ? " " + root.lenUnit(sr.bend.x) : "")
                                            color: "#334155"
                                            font.family: "Consolas"
                                            font.bold: true
                                            font.pixelSize: 10
                                        }
                                        Text {
                                            renderType: Text.NativeRendering
                                            text: "\u00B7"
                                            color: "#94A3B8"
                                            font.pixelSize: 10
                                        }
                                        Text {
                                            renderType: Text.NativeRendering
                                            text: root.textValue(sr.bend.tonnage, "0.0") + " T"
                                            color: root.tonnageColor(sr.bend.tonnage)
                                            font.family: "Consolas"
                                            font.bold: true
                                            font.pixelSize: 10
                                        }
                                    }
                                }

                                // Compact Row Edit & Delete Buttons
                                RowLayout {
                                    spacing: 4
                                    MiniIconBtn {
                                        objectName: "program-bend-edit-" + sr.index
                                        Layout.preferredWidth: 24
                                        Layout.preferredHeight: 26
                                        base: "#2D83B2"
                                        hot: "#0369A1"
                                        iconSource: "icons/fa-pen-white.svg"
                                        onClicked: root.editRequested(sr.index)
                                    }
                                    MiniIconBtn {
                                        objectName: "program-bend-delete-" + sr.index
                                        Layout.preferredWidth: 24
                                        Layout.preferredHeight: 26
                                        base: "#DC2626"
                                        hot: "#B91C1C"
                                        iconSource: "icons/fa-trash.svg"
                                        onClicked: root.deleteRequested(sr.index)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // ---------------------------------------------------------------------
        // RIGHT PANE: WIDE CNC STEP INSPECTOR DASHBOARD
        // ---------------------------------------------------------------------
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

                // Dark Precision Header with Step Progress Dots
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 44
                    color: "#1E232A"
                    topLeftRadius: 8
                    topRightRadius: 8
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 14
                        anchors.rightMargin: 12
                        spacing: 8
                        Rectangle {
                            Layout.preferredHeight: 24
                            implicitWidth: stepPillTxt.implicitWidth + 14
                            radius: 5
                            color: "#2D83B2"
                            Text {
                                id: stepPillTxt
                                anchors.centerIn: parent
                                renderType: Text.NativeRendering
                                text: qsTr("STEP #%1").arg(root.safeIdx + 1)
                                color: "#FFFFFF"
                                font.family: "Consolas"
                                font.bold: true
                                font.pixelSize: 11
                            }
                        }
                        Text {
                            Layout.fillWidth: true
                            renderType: Text.NativeRendering
                            text: root.textValue(root.selBend.name, "Bend")
                            color: "#FFFFFF"
                            font.family: "Segoe UI"
                            font.bold: true
                            font.pixelSize: 14
                            elide: Text.ElideRight
                        }
                        Row {
                            spacing: 4
                            Repeater {
                                model: Math.min(root.maxStepDots, seqLv.count)
                                Rectangle {
                                    required property int index
                                    readonly property bool current: root.firstStepDot + index === root.safeIdx
                                    width: current ? 16 : 7
                                    height: 7
                                    radius: 4
                                    color: current ? "#38BDF8" : "#475569"
                                }
                            }
                        }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.margins: 12
                    spacing: 10

                    // 3-Column Wide Top KPI Band (Angle | Ram Load | BG Speed)
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1.25
                            Layout.preferredHeight: 74
                            radius: 7
                            color: "#F0F9FF"
                            border.color: "#7DD3FC"
                            border.width: 1
                            ColumnLayout {
                                anchors.centerIn: parent
                                spacing: 1
                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    renderType: Text.NativeRendering
                                    text: qsTr("TARGET ANGLE")
                                    color: "#0369A1"
                                    font.family: "Segoe UI"
                                    font.bold: true
                                    font.pixelSize: 9
                                }
                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    renderType: Text.NativeRendering
                                    text: root.textValue(root.selBend.angle, "90.0") + "\u00B0"
                                    color: "#0F172A"
                                    font.family: "Consolas"
                                    font.bold: true
                                    font.pixelSize: 25
                                }
                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    renderType: Text.NativeRendering
                                    text: "(" + root.textValue(root.selBend.compensation, "0.0") + "\u00B0) "
                                        + root.textValue(root.selBend.state, "")
                                    color: Math.abs(root.selCompNum) > 0.01 ? "#B45309" : "#475569"
                                    font.family: "Consolas"
                                    font.bold: true
                                    font.pixelSize: 10
                                }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1.15
                            Layout.preferredHeight: 74
                            radius: 7
                            color: ["#F8FAFC", "#FFFBEB", "#FEF2F2"][root.tonnageLevel(root.selTonsNum)]
                            border.color: ["#CBD5E1", "#FCD34D", "#FCA5A5"][root.tonnageLevel(root.selTonsNum)]
                            border.width: 1
                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 8
                                spacing: 3
                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    renderType: Text.NativeRendering
                                    text: qsTr("RAM LOAD")
                                    color: "#475569"
                                    font.family: "Segoe UI"
                                    font.bold: true
                                    font.pixelSize: 9
                                }
                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    renderType: Text.NativeRendering
                                    text: root.textValue(root.selBend.tonnage, "0.000") + " T"
                                    color: root.tonnageColor(root.selTonsNum)
                                    font.family: "Consolas"
                                    font.bold: true
                                    font.pixelSize: 20
                                }
                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 6
                                    radius: 3
                                    color: "#E2E8F0"
                                    Rectangle {
                                        width: Math.max(6, parent.width * Math.min(1, root.selTonsNum / root.machineTons))
                                        height: parent.height
                                        radius: 3
                                        color: root.tonnageColor(root.selTonsNum)
                                    }
                                }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredWidth: 0.9
                            Layout.preferredHeight: 74
                            radius: 7
                            color: "#F8FAFC"
                            border.color: "#CBD5E1"
                            border.width: 1
                            ColumnLayout {
                                anchors.centerIn: parent
                                spacing: 1
                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    renderType: Text.NativeRendering
                                    text: qsTr("BG SPEED")
                                    color: "#475569"
                                    font.family: "Segoe UI"
                                    font.bold: true
                                    font.pixelSize: 9
                                }
                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    renderType: Text.NativeRendering
                                    text: root.speedNum(root.selBend.speed)
                                    color: "#0F172A"
                                    font.family: "Consolas"
                                    font.bold: true
                                    font.pixelSize: 22
                                }
                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    renderType: Text.NativeRendering
                                    text: root.speedUnit()
                                    color: "#64748B"
                                    font.family: "Segoe UI"
                                    font.bold: true
                                    font.pixelSize: 10
                                }
                            }
                        }
                    }

                    // Tooling and material, two solid tiles per row
                    ColumnLayout {
                        id: setupGrid
                        readonly property var punch: root.nameParts(root.selBend.punch, "Punch")
                        readonly property var die: root.nameParts(root.selBend.die, "Die")
                        readonly property var material: root.nameParts(root.selBend.material, "Material")
                        Layout.fillWidth: true
                        spacing: 5
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 5
                            InfoTile { caption: qsTr("PUNCH"); title: setupGrid.punch.title; detail: setupGrid.punch.detail; color: "#B91C1C" }
                            InfoTile { caption: qsTr("DIE"); title: setupGrid.die.title; detail: setupGrid.die.detail; color: "#2D83B2" }
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 5
                            InfoTile { caption: qsTr("MATERIAL"); title: setupGrid.material.title; detail: setupGrid.material.detail; color: "#15803D" }
                            InfoTile {
                                Layout.fillWidth: false
                                Layout.preferredWidth: 104
                                caption: qsTr("THICKNESS")
                                title: root.thickText(root.selBend.thickness)
                                color: "#1E293B"
                            }
                        }
                    }

                    // Large Backgauge Finger Lower Edge X & R DRO
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 76
                        radius: 7
                        color: "#F8FAFC"
                        border.color: "#CBD5E1"
                        border.width: 1
                        clip: true

                        ColumnLayout {
                            anchors.fill: parent
                            spacing: 0
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 20
                                color: "#1E293B"
                                topLeftRadius: 7
                                topRightRadius: 7
                                Text {
                                    anchors.centerIn: parent
                                    renderType: Text.NativeRendering
                                    text: qsTr("BACKGAUGE FINGER LOWER EDGE")
                                    color: "#F8FAFC"
                                    font.family: "Segoe UI"
                                    font.bold: true
                                    font.pixelSize: 10
                                    font.letterSpacing: 0.4
                                }
                            }
                            RowLayout {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                spacing: 0

                                RowLayout {
                                    Layout.fillWidth: true
                                    Layout.preferredWidth: 1
                                    Layout.leftMargin: 8
                                    Layout.rightMargin: 8
                                    spacing: 8
                                    Item { Layout.fillWidth: true }
                                    Rectangle {
                                        Layout.preferredWidth: 26
                                        Layout.preferredHeight: 26
                                        radius: 5
                                        color: "#1E293B"
                                        Text {
                                            anchors.centerIn: parent
                                            renderType: Text.NativeRendering
                                            text: "X"
                                            color: "#FFFFFF"
                                            font.bold: true
                                            font.pixelSize: 13
                                        }
                                    }
                                    Text {
                                        renderType: Text.NativeRendering
                                        text: root.lenNum(root.selBend.x) + " " + root.lenUnit(root.selBend.x)
                                        color: "#0F172A"
                                        font.family: "Consolas"
                                        font.bold: true
                                        font.pixelSize: 18
                                    }
                                    Item { Layout.fillWidth: true }
                                }

                                Rectangle {
                                    Layout.preferredWidth: 1
                                    Layout.fillHeight: true
                                    Layout.topMargin: 8
                                    Layout.bottomMargin: 8
                                    color: "#CBD5E1"
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    Layout.preferredWidth: 1
                                    Layout.leftMargin: 8
                                    Layout.rightMargin: 8
                                    spacing: 8
                                    Item { Layout.fillWidth: true }
                                    Rectangle {
                                        Layout.preferredWidth: 26
                                        Layout.preferredHeight: 26
                                        radius: 5
                                        color: "#2D83B2"
                                        Text {
                                            anchors.centerIn: parent
                                            renderType: Text.NativeRendering
                                            text: "R"
                                            color: "#FFFFFF"
                                            font.bold: true
                                            font.pixelSize: 13
                                        }
                                    }
                                    Text {
                                        renderType: Text.NativeRendering
                                        text: root.lenNum(root.selBend.r) + " " + root.lenUnit(root.selBend.r)
                                        color: "#0369A1"
                                        font.family: "Consolas"
                                        font.bold: true
                                        font.pixelSize: 18
                                    }
                                    Item { Layout.fillWidth: true }
                                }
                            }
                        }
                    }

                    Item { Layout.fillHeight: true }

                    // Touch-Friendly Action Footer
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 36
                            radius: 6
                            color: root.locked ? "#94A3B8" : (dashEditMa.pressed ? "#075985" : (dashEditMa.containsMouse ? "#0369A1" : "#2D83B2"))
                            opacity: root.locked ? 0.5 : 1.0
                            Row {
                                anchors.centerIn: parent
                                spacing: 7
                                Image {
                                    width: 13
                                    height: 13
                                    anchors.verticalCenter: parent.verticalCenter
                                    source: "icons/fa-pen-white.svg"
                                    fillMode: Image.PreserveAspectFit
                                }
                                Text {
                                    renderType: Text.NativeRendering
                                    text: qsTr("EDIT STEP #%1").arg(root.safeIdx + 1)
                                    color: "#FFFFFF"
                                    font.family: "Segoe UI"
                                    font.bold: true
                                    font.pixelSize: 12
                                }
                            }
                            MouseArea {
                                id: dashEditMa
                                anchors.fill: parent
                                enabled: !root.locked
                                hoverEnabled: true
                                cursorShape: root.locked ? Qt.ArrowCursor : Qt.PointingHandCursor
                                onClicked: root.editRequested(root.safeIdx)
                            }
                        }

                        Rectangle {
                            Layout.preferredWidth: 128
                            Layout.preferredHeight: 36
                            radius: 6
                            color: root.locked ? "#94A3B8" : (dashDelMa.pressed ? "#991B1B" : (dashDelMa.containsMouse ? "#B91C1C" : "#DC2626"))
                            opacity: root.locked ? 0.5 : 1.0
                            Row {
                                anchors.centerIn: parent
                                spacing: 7
                                Image {
                                    width: 13
                                    height: 13
                                    anchors.verticalCenter: parent.verticalCenter
                                    source: "icons/fa-trash.svg"
                                    fillMode: Image.PreserveAspectFit
                                }
                                Text {
                                    renderType: Text.NativeRendering
                                    text: qsTr("DELETE BEND")
                                    color: "#FFFFFF"
                                    font.family: "Segoe UI"
                                    font.bold: true
                                    font.pixelSize: 12
                                }
                            }
                            MouseArea {
                                id: dashDelMa
                                anchors.fill: parent
                                enabled: !root.locked
                                hoverEnabled: true
                                cursorShape: root.locked ? Qt.ArrowCursor : Qt.PointingHandCursor
                                onClicked: root.deleteRequested(root.safeIdx)
                            }
                        }
                    }
                }
            }
        }
    }
}
