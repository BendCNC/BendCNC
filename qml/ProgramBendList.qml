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
    property string programName: ""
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
    readonly property string selWidthText: bendWidthText(selBend)
    readonly property real maxProgramTons: {
        var list = bends || []
        var peak = 0
        for (var i = 0; i < list.length; ++i)
            peak = Math.max(peak, numericValue(list[i] && list[i].tonnage, 0))
        return peak
    }

    // Same limits as the CAD checks in AppState: one ram, whole machine.
    readonly property real ramTons: 12.5
    readonly property real machineTons: 25.0
    readonly property int maxStepDots: 8
    readonly property int firstStepDot: Math.max(0, Math.min(safeIdx - 4, (bends ? bends.length : 0) - maxStepDots))

    readonly property int headerHeight: 38
    readonly property int rowHeight: 64
    readonly property int rowSpacing: 5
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

    // Common redundant prefix shared across all bends in a program (e.g. "ProgName-#1".."ProgName-#4").
    readonly property string sharedBendPrefix: {
        var list = bends || []
        if (list.length < 2)
            return ""
        var first = textValue(list[0] && list[0].name, "").trim()
        if (first.length === 0)
            return ""
        var prefix = first
        for (var i = 1; i < list.length; ++i) {
            var cur = textValue(list[i] && list[i].name, "").trim()
            var k = 0
            var limit = Math.min(prefix.length, cur.length)
            while (k < limit && prefix.charAt(k).toLowerCase() === cur.charAt(k).toLowerCase())
                ++k
            prefix = prefix.substring(0, k)
            if (prefix.length === 0)
                return ""
        }
        // Trim trailing digits/hash so "#1" vs "#10" still strips cleanly before the separator.
        var cut = prefix.replace(/#?\d*$/, "")
        var m = /^(.*?)[\s\-–—:_/]+$/.exec(cut)
        return m ? m[1].trim() : (prefix.length === first.length ? first : "")
    }

    // Returns only a genuinely distinctive bend label; strips the program name / repeated
    // prefix and hides purely generic step markers ("#1", "Bend 1", "B1") already shown in badges.
    function bendLabel(bend) {
        var raw = textValue(bend && bend.name, "").trim()
        if (raw.length === 0)
            return ""
        var out = raw
        var prog = String(programName || "").trim()
        if (prog.length > 0 && out.toLowerCase().indexOf(prog.toLowerCase()) === 0) {
            var afterProg = out.substring(prog.length)
            if (afterProg.length === 0 || /^[\s\-–—:_/]/.test(afterProg))
                out = afterProg.replace(/^[\s\-–—:_/]+/, "").trim()
        }
        if (out === raw && sharedBendPrefix.length > 0
                && out.toLowerCase().indexOf(sharedBendPrefix.toLowerCase()) === 0) {
            // Only a step marker may follow; "Left Flange"/"Left Lip" keep their full names.
            var afterShared = out.substring(sharedBendPrefix.length)
            if (/^[\s\-–—:_/]/.test(afterShared)
                    && isStepMarker(afterShared.replace(/^[\s\-–—:_/]+/, "").trim()))
                return ""
        }
        return out.length === 0 || isStepMarker(out) ? "" : out
    }

    function isStepMarker(text) {
        return /^(?:(?:bend|step)\s*)?#?\d+$/i.test(text) || /^b\d+$/i.test(text)
    }

    function bendWidthText(bend) {
        var w = numericValue(bend && (bend.bendWidth !== undefined ? bend.bendWidth : bend.width), NaN)
        if (!isFinite(w) || w <= 0)
            return ""
        if (metric)
            return Units.lenText(w.toFixed(4), true)
        return w.toFixed(w >= 10 ? 2 : 3) + "\""
    }

    // Not capped: an overload must read above 100%.
    function machineLoadText(tons) {
        return qsTr("%1% OF %2T").arg(Math.round(tons / machineTons * 100)).arg(machineTons.toFixed(0))
    }

    function compactLenText(value) {
        var num = lenNum(value)
        return metric ? (num + " " + lenUnit(value)) : (num + "\"")
    }

    component InfoTile: Rectangle {
        id: tile
        property string caption: ""
        property string title: ""
        property string detail: ""
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.preferredWidth: 1
        Layout.minimumHeight: 48
        Layout.preferredHeight: 54
        radius: 6

        ColumnLayout {
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            anchors.topMargin: 6
            anchors.bottomMargin: 6
            spacing: 1
            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                Text {
                    renderType: Text.NativeRendering
                    text: tile.caption
                    color: "#FFFFFF"
                    opacity: 0.88
                    font.family: "Segoe UI"
                    font.bold: true
                    font.pixelSize: 9
                    font.letterSpacing: 0.4
                }
                Text {
                    Layout.fillWidth: true
                    renderType: Text.NativeRendering
                    text: tile.detail
                    color: "#FFFFFF"
                    opacity: 0.92
                    font.family: "Consolas"
                    font.bold: true
                    font.pixelSize: 10
                    horizontalAlignment: Text.AlignRight
                    elide: Text.ElideRight
                }
            }
            Text {
                Layout.fillWidth: true
                Layout.fillHeight: true
                verticalAlignment: Text.AlignVCenter
                renderType: Text.NativeRendering
                text: tile.title
                color: "#FFFFFF"
                font.family: "Segoe UI"
                font.bold: true
                font.pixelSize: 16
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
        anchors.margins: 6
        spacing: 6
        visible: seqLv.count > 0

        // ---------------------------------------------------------------------
        // LEFT PANE: COMPACT BEND SEQUENCE RAIL
        // ---------------------------------------------------------------------
        Rectangle {
            Layout.preferredWidth: Math.min(298, Math.max(256, Math.round((root.width - 18) * 0.355)))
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
                    Layout.preferredHeight: root.headerHeight
                    color: "#1E232A"
                    topLeftRadius: 8
                    topRightRadius: 8
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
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
                            Layout.preferredHeight: 20
                            implicitWidth: cntT.implicitWidth + 12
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
                    topMargin: 6
                    bottomMargin: 6
                    leftMargin: 6
                    rightMargin: 6
                    spacing: root.rowSpacing
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    property int dragFrom: -1
                    property int dragTo: -1
                    interactive: dragFrom < 0
                    model: root.bends ? root.bends.length : 0

                    ScrollBar.vertical: ScrollBar {
                        visible: seqLv.contentHeight > seqLv.height
                        width: 6
                        background: Item {}
                        contentItem: Rectangle {
                            radius: 3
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
                        width: seqLv.width - 12 - (seqLv.contentHeight > seqLv.height ? 8 : 0)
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

                            MouseArea {
                                id: srHover
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.bendSelected(sr.index)
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 6
                                anchors.rightMargin: 6
                                spacing: 5

                                // Drag Grip + Step Badge
                                Item {
                                    Layout.preferredWidth: 38
                                    Layout.fillHeight: true
                                    RowLayout {
                                        anchors.centerIn: parent
                                        spacing: 3
                                        Grid {
                                            columns: 2
                                            spacing: 2
                                            opacity: root.locked ? 0.22 : 0.85
                                            Repeater {
                                                model: 6
                                                Rectangle { width: 3; height: 3; radius: 2; color: "#94A3B8" }
                                            }
                                        }
                                        Rectangle {
                                            Layout.preferredWidth: 24
                                            Layout.preferredHeight: 24
                                            radius: 12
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
                                    Layout.preferredWidth: 48
                                    renderType: Text.NativeRendering
                                    text: root.textValue(sr.bend.angle, "90.0") + "\u00B0"
                                    color: sr.sel ? "#0369A1" : "#0F172A"
                                    font.family: "Consolas"
                                    font.bold: true
                                    font.pixelSize: 15
                                }

                                // Distinct Custom Label (only if not redundant) OR Clean CNC Telemetry (X / R / Tonnage)
                                ColumnLayout {
                                    id: cardMeta
                                    readonly property string customLabel: root.bendLabel(sr.bend)
                                    readonly property real rNum: root.numericValue(sr.bend.r, 0.0)
                                    Layout.fillWidth: true
                                    spacing: 3

                                    // Line 1: Custom label when unique, otherwise primary Backgauge X readout
                                    Text {
                                        visible: cardMeta.customLabel.length > 0
                                        Layout.fillWidth: true
                                        renderType: Text.NativeRendering
                                        text: cardMeta.customLabel
                                        color: "#0F172A"
                                        font.family: "Segoe UI"
                                        font.bold: true
                                        font.pixelSize: 12
                                        elide: Text.ElideRight
                                    }

                                    RowLayout {
                                        visible: cardMeta.customLabel.length === 0
                                        Layout.fillWidth: true
                                        spacing: 5
                                        Rectangle {
                                            Layout.preferredWidth: 16
                                            Layout.preferredHeight: 16
                                            radius: 3
                                            color: "#1E293B"
                                            Text {
                                                anchors.centerIn: parent
                                                renderType: Text.NativeRendering
                                                text: "X"
                                                color: "#FFFFFF"
                                                font.family: "Segoe UI"
                                                font.bold: true
                                                font.pixelSize: 9
                                            }
                                        }
                                        Text {
                                            Layout.fillWidth: true
                                            renderType: Text.NativeRendering
                                            text: root.compactLenText(sr.bend.x)
                                            color: "#0F172A"
                                            font.family: "Consolas"
                                            font.bold: true
                                            font.pixelSize: 12
                                            elide: Text.ElideRight
                                        }
                                    }

                                    // Line 2: Secondary axis + tonnage
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 5
                                        Text {
                                            renderType: Text.NativeRendering
                                            text: cardMeta.customLabel.length > 0
                                                ? ("X " + root.compactLenText(sr.bend.x))
                                                : ("R " + root.compactLenText(sr.bend.r))
                                            color: (cardMeta.customLabel.length === 0 && Math.abs(cardMeta.rNum) > 0.0005)
                                                ? "#0369A1" : "#475569"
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
                                            Layout.fillWidth: true
                                            renderType: Text.NativeRendering
                                            text: root.textValue(sr.bend.tonnage, "0.0") + " T"
                                            color: root.tonnageColor(sr.bend.tonnage)
                                            font.family: "Consolas"
                                            font.bold: true
                                            font.pixelSize: 10
                                            elide: Text.ElideRight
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

                // Compact Sequence Summary Footer (anchors rail cleanly with zero dead void)
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 28
                    color: "#F8FAFC"
                    bottomLeftRadius: 8
                    bottomRightRadius: 8
                    Rectangle {
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: 1
                        color: "#E2E8F0"
                    }
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 6
                        Text {
                            renderType: Text.NativeRendering
                            text: qsTr("%1 BENDS").arg(seqLv.count)
                            color: "#475569"
                            font.family: "Consolas"
                            font.bold: true
                            font.pixelSize: 10
                        }
                        Item { Layout.fillWidth: true }
                        Text {
                            renderType: Text.NativeRendering
                            text: qsTr("PEAK %1 T").arg(root.maxProgramTons.toFixed(2))
                            color: root.tonnageColor(root.maxProgramTons)
                            font.family: "Consolas"
                            font.bold: true
                            font.pixelSize: 10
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
                    Layout.preferredHeight: root.headerHeight
                    color: "#1E232A"
                    topLeftRadius: 8
                    topRightRadius: 8
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 8
                        Rectangle {
                            Layout.preferredHeight: 22
                            implicitWidth: stepPillTxt.implicitWidth + 12
                            radius: 4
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
                            readonly property string selLabel: root.bendLabel(root.selBend)
                            Layout.fillWidth: true
                            renderType: Text.NativeRendering
                            text: selLabel.length > 0
                                ? selLabel
                                : (qsTr("OF %1").arg(seqLv.count) + "  \u00B7  " + qsTr("BEND PARAMETERS"))
                            color: selLabel.length > 0 ? "#FFFFFF" : "#CBD5E1"
                            font.family: selLabel.length > 0 ? "Segoe UI" : "Consolas"
                            font.bold: true
                            font.pixelSize: selLabel.length > 0 ? 14 : 12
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
                    Layout.margins: 10
                    spacing: 8

                    // Full-Width Top KPI Band (Angle | Bend Width | Ram Load | BG Speed)
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.minimumHeight: 78
                        Layout.preferredHeight: 88
                        spacing: 7

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Layout.preferredWidth: 1.25
                            radius: 7
                            color: "#F0F9FF"
                            border.color: "#7DD3FC"
                            border.width: 1
                            ColumnLayout {
                                anchors.centerIn: parent
                                spacing: 2
                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    renderType: Text.NativeRendering
                                    text: qsTr("TARGET ANGLE")
                                    color: "#0369A1"
                                    font.family: "Segoe UI"
                                    font.bold: true
                                    font.pixelSize: 9
                                    font.letterSpacing: 0.3
                                }
                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    renderType: Text.NativeRendering
                                    text: root.textValue(root.selBend.angle, "90.0") + "\u00B0"
                                    color: "#0F172A"
                                    font.family: "Consolas"
                                    font.bold: true
                                    font.pixelSize: 26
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
                            visible: root.selWidthText.length > 0
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Layout.preferredWidth: 0.98
                            radius: 7
                            color: "#F8FAFC"
                            border.color: "#CBD5E1"
                            border.width: 1
                            ColumnLayout {
                                anchors.centerIn: parent
                                spacing: 2
                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    renderType: Text.NativeRendering
                                    text: qsTr("BEND WIDTH")
                                    color: "#475569"
                                    font.family: "Segoe UI"
                                    font.bold: true
                                    font.pixelSize: 9
                                    font.letterSpacing: 0.3
                                }
                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    renderType: Text.NativeRendering
                                    text: root.selWidthText
                                    color: "#0F172A"
                                    font.family: "Consolas"
                                    font.bold: true
                                    font.pixelSize: 21
                                }
                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    renderType: Text.NativeRendering
                                    text: qsTr("LENGTH")
                                    color: "#64748B"
                                    font.family: "Segoe UI"
                                    font.bold: true
                                    font.pixelSize: 9
                                }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Layout.preferredWidth: 1.15
                            radius: 7
                            color: ["#F8FAFC", "#FFFBEB", "#FEF2F2"][root.tonnageLevel(root.selTonsNum)]
                            border.color: ["#CBD5E1", "#FCD34D", "#FCA5A5"][root.tonnageLevel(root.selTonsNum)]
                            border.width: 1
                            ColumnLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                anchors.topMargin: 8
                                anchors.bottomMargin: 8
                                spacing: 3
                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    renderType: Text.NativeRendering
                                    text: qsTr("RAM LOAD")
                                    color: "#475569"
                                    font.family: "Segoe UI"
                                    font.bold: true
                                    font.pixelSize: 9
                                    font.letterSpacing: 0.3
                                }
                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    renderType: Text.NativeRendering
                                    text: root.textValue(root.selBend.tonnage, "0.000") + " T"
                                    color: root.tonnageColor(root.selTonsNum)
                                    font.family: "Consolas"
                                    font.bold: true
                                    font.pixelSize: 21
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
                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    renderType: Text.NativeRendering
                                    text: root.machineLoadText(root.selTonsNum)
                                    color: "#64748B"
                                    font.family: "Consolas"
                                    font.bold: true
                                    font.pixelSize: 9
                                }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Layout.preferredWidth: 0.85
                            radius: 7
                            color: "#F8FAFC"
                            border.color: "#CBD5E1"
                            border.width: 1
                            ColumnLayout {
                                anchors.centerIn: parent
                                spacing: 2
                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    renderType: Text.NativeRendering
                                    text: qsTr("BG SPEED")
                                    color: "#475569"
                                    font.family: "Segoe UI"
                                    font.bold: true
                                    font.pixelSize: 9
                                    font.letterSpacing: 0.3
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

                    // Tooling and material, two solid tiles per row (fills available height cleanly)
                    ColumnLayout {
                        id: setupGrid
                        readonly property var punch: root.nameParts(root.selBend.punch, "Punch")
                        readonly property var die: root.nameParts(root.selBend.die, "Die")
                        readonly property var material: root.nameParts(root.selBend.material, "Material")
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.preferredHeight: 116
                        spacing: 6
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            spacing: 6
                            InfoTile { caption: qsTr("PUNCH"); title: setupGrid.punch.title; detail: setupGrid.punch.detail; color: "#B91C1C" }
                            InfoTile { caption: qsTr("DIE"); title: setupGrid.die.title; detail: setupGrid.die.detail; color: "#2D83B2" }
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            spacing: 6
                            InfoTile { caption: qsTr("MATERIAL"); title: setupGrid.material.title; detail: setupGrid.material.detail; color: "#15803D" }
                            InfoTile {
                                Layout.fillWidth: false
                                Layout.preferredWidth: 118
                                caption: qsTr("THICKNESS")
                                title: root.thickText(root.selBend.thickness)
                                color: "#1E293B"
                            }
                        }
                    }

                    // Large Backgauge Finger Lower Edge X & R DRO
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.minimumHeight: 74
                        Layout.preferredHeight: 84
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
                                Layout.preferredHeight: 22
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
                                        Layout.preferredWidth: 28
                                        Layout.preferredHeight: 28
                                        radius: 5
                                        color: "#1E293B"
                                        Text {
                                            anchors.centerIn: parent
                                            renderType: Text.NativeRendering
                                            text: "X"
                                            color: "#FFFFFF"
                                            font.bold: true
                                            font.pixelSize: 14
                                        }
                                    }
                                    Text {
                                        renderType: Text.NativeRendering
                                        text: root.lenNum(root.selBend.x) + " " + root.lenUnit(root.selBend.x)
                                        color: "#0F172A"
                                        font.family: "Consolas"
                                        font.bold: true
                                        font.pixelSize: 20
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
                                        Layout.preferredWidth: 28
                                        Layout.preferredHeight: 28
                                        radius: 5
                                        color: "#2D83B2"
                                        Text {
                                            anchors.centerIn: parent
                                            renderType: Text.NativeRendering
                                            text: "R"
                                            color: "#FFFFFF"
                                            font.bold: true
                                            font.pixelSize: 14
                                        }
                                    }
                                    Text {
                                        renderType: Text.NativeRendering
                                        text: root.lenNum(root.selBend.r) + " " + root.lenUnit(root.selBend.r)
                                        color: "#0369A1"
                                        font.family: "Consolas"
                                        font.bold: true
                                        font.pixelSize: 20
                                    }
                                    Item { Layout.fillWidth: true }
                                }
                            }
                        }
                    }

                    // Touch-Friendly Action Footer
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 40
                            radius: 6
                            color: root.locked ? "#94A3B8" : (dashEditMa.pressed ? "#075985" : (dashEditMa.containsMouse ? "#0369A1" : "#2D83B2"))
                            opacity: root.locked ? 0.5 : 1.0
                            Row {
                                anchors.centerIn: parent
                                spacing: 7
                                Image {
                                    width: 14
                                    height: 14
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
                                    font.pixelSize: 13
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
                            Layout.preferredWidth: 140
                            Layout.preferredHeight: 40
                            radius: 6
                            color: root.locked ? "#94A3B8" : (dashDelMa.pressed ? "#991B1B" : (dashDelMa.containsMouse ? "#B91C1C" : "#DC2626"))
                            opacity: root.locked ? 0.5 : 1.0
                            Row {
                                anchors.centerIn: parent
                                spacing: 7
                                Image {
                                    width: 14
                                    height: 14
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
                                    font.pixelSize: 13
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
