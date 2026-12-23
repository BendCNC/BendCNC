import QtQuick
import QtQuick.Layouts

// Row of the CAD bend sequence that shows the installed tooling: the initial
// setup above step 1, or what changes before a bend (kept, removed and added
// segments). `info` comes from Geometry.toolingRow(); pieces are in operator view.
Rectangle {
    id: toolingRow

    property var info: null
    property bool compact: false      // narrow sidebar of the expanded studio
    property bool metric: false
    signal clicked()

    readonly property bool initial: !info || info.initial
    readonly property bool profileChange: !!info && info.profileChange
    readonly property color accent: initial ? "#1E232A" : profileChange ? "#B91C1C" : "#D97706"
    readonly property color accentText: initial ? "#0369A1" : profileChange ? "#991B1B" : "#92400E"
    readonly property string hint: info && !initial ? hintText() : ""

    function pieceText(value) {
        return metric ? String(Math.round(Number(value) * 254) / 10)
                      : String(Math.round(Number(value) * 1000) / 1000)
    }
    function totalText(value) {
        return metric ? (Number(value) * 25.4).toFixed(0) + " mm" : Number(value).toFixed(1) + "\""
    }
    function toolHint(tool) {
        if (tool.kind === "profile")
            return tool.from + " \u2192 " + tool.to
        var unit = metric ? "" : "\""
        function list(widths) { return widths.map(function(w) { return toolingRow.pieceText(w) + unit }).join(", ") }
        var parts = []
        if (tool.removed.length > 0) parts.push(qsTr("REM") + " " + list(tool.removed))
        if (tool.added.length > 0) parts.push(qsTr("ADD") + " " + list(tool.added))
        return parts.length > 0 ? parts.join(" \u00B7 ") : qsTr("REARRANGE")
    }
    function hintText() {
        var parts = []
        if (info.punch.kind !== "none") parts.push("P: " + toolHint(info.punch))
        if (info.die.kind !== "none") parts.push("D: " + toolHint(info.die))
        return parts.join("  ")
    }

    visible: info !== null
    implicitHeight: content.implicitHeight + 10
    radius: 6
    clip: true
    color: initial ? (area.containsMouse ? "#F0F9FF" : "#F8FAFC")
         : profileChange ? (area.containsMouse ? "#FEE2E2" : "#FEF2F2")
                         : (area.containsMouse ? "#FEF3C7" : "#FFFBEB")
    border.color: initial ? "#94A3B8" : profileChange ? "#EF4444" : "#F59E0B"
    border.width: 1

    component Label: Text {
        renderType: Text.NativeRendering
        font.family: "Consolas"
        font.bold: true
        font.pixelSize: toolingRow.compact ? 9 : 10
    }

    component Pill: Rectangle {
        property alias text: pillLabel.text
        property alias textColor: pillLabel.color
        property alias strikeout: pillLabel.font.strikeout
        property int maximum: 120
        implicitWidth: Math.min(maximum, pillLabel.implicitWidth + 10)
        implicitHeight: toolingRow.compact ? 17 : 19
        radius: 3
        Label {
            id: pillLabel
            anchors.fill: parent
            anchors.leftMargin: 4
            anchors.rightMargin: 4
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            color: "#FFFFFF"
            elide: Text.ElideRight
        }
    }

    // Segments drawn in proportion to their width, never wider than the bar.
    component Segments: Item {
        id: bar
        property var items: []
        property bool die: false
        property bool muted: false
        readonly property int gap: 2
        readonly property var widths: {
            var n = items.length, usable = Math.max(0, width - gap * (n - 1))
            var minimum = Math.min(toolingRow.compact ? 22 : 28, n > 0 ? usable / n : 0)
            function size(item) { return Math.max(0.25, Number(item.w) || 0) }
            // Pieces that would fall below the minimum are fixed to it; the rest share
            // what is left, which can push more pieces below, so repeat until stable.
            var small = items.map(function() { return false })
            var free = usable, total = 0, changed = true
            while (changed) {
                changed = false
                free = usable
                total = 0
                for (var i = 0; i < n; ++i) {
                    if (small[i]) free -= minimum
                    else total += size(items[i])
                }
                for (var j = 0; j < n; ++j) {
                    if (!small[j] && size(items[j]) / total * free < minimum - 0.001)
                        small[j] = changed = true
                }
            }
            return items.map(function(item, k) {
                return Math.floor(small[k] ? minimum : size(item) / total * free)
            })
        }
        Row {
            spacing: bar.gap
            Repeater {
                model: bar.items.length
                Rectangle {
                    id: segment
                    required property int index
                    readonly property var item: bar.items[index] || ({ w: 0, op: "keep" })
                    readonly property bool removed: item.op === "rem"
                    readonly property bool added: item.op === "add"
                    width: bar.widths[index] || 0
                    height: bar.height
                    radius: 3
                    color: removed ? "#FEE2E2" : added ? "#DCFCE7" : bar.muted ? "#E2E8F0"
                         : bar.die ? (index % 2 ? "#2D83B2" : "#1E5B85") : (index % 2 ? "#475569" : "#334155")
                    border.color: added ? "#16A34A" : bar.muted ? "#94A3B8" : bar.die ? "#0F3D5E" : "#0F172A"
                    border.width: removed ? 0 : added ? 2 : 1

                    Canvas {
                        anchors.fill: parent
                        visible: segment.removed
                        onPaint: {
                            var ctx = getContext("2d")
                            ctx.reset()
                            ctx.setLineDash([4, 2])
                            ctx.strokeStyle = "#DC2626"
                            ctx.lineWidth = 1.5
                            ctx.beginPath()
                            ctx.roundedRect(0.75, 0.75, Math.max(1, width - 1.5), Math.max(1, height - 1.5), 3, 3)
                            ctx.stroke()
                        }
                    }

                    Label {
                        anchors.fill: parent
                        anchors.margins: 1
                        visible: segment.width >= 14
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        fontSizeMode: Text.HorizontalFit
                        minimumPixelSize: 7
                        text: (segment.removed ? "\u2212" : segment.added ? "+" : "")
                              + (toolingRow.compact && toolingRow.metric   // no room for decimals
                                 ? Math.round(Number(segment.item.w) * 25.4) : toolingRow.pieceText(segment.item.w))
                              + (!toolingRow.metric && segment.width >= 30 ? "\"" : "")
                        color: segment.removed ? "#B91C1C" : segment.added ? "#15803D"
                             : bar.muted ? "#475569" : "#FFFFFF"
                    }
                }
            }
        }
    }

    component Track: RowLayout {
        id: track
        property var tool: null
        property bool die: false
        readonly property bool unchanged: !!tool && tool.mode === "unchanged"
        readonly property bool replaced: !!tool && tool.mode === "replace"
        readonly property bool tagged: replaced && tool.kind === "profile" && !toolingRow.compact
        readonly property int barHeight: toolingRow.compact ? 16 : 19
        Layout.fillWidth: true
        spacing: toolingRow.compact ? 4 : 6

        Pill {
            Layout.preferredWidth: 18
            Layout.preferredHeight: track.barHeight
            color: track.unchanged ? "#94A3B8" : track.die ? "#2D83B2" : "#B91C1C"
            text: track.die ? "D" : "P"
        }
        Pill {
            visible: track.tagged
            maximum: 80
            Layout.preferredHeight: track.barHeight
            color: "#FEE2E2"
            textColor: "#991B1B"
            strikeout: true
            text: track.tool ? track.tool.from : ""
        }
        Segments {
            Layout.fillWidth: true
            Layout.preferredWidth: 24 * Math.max(1, items.length)
            Layout.preferredHeight: track.barHeight
            die: track.die
            muted: track.unchanged
            items: !track.tool ? [] : track.replaced ? track.tool.oldItems : track.tool.items
        }
        Label {
            visible: track.replaced
            text: "\u279C"
            color: "#D97706"
            font.pixelSize: 12
        }
        Pill {
            visible: track.tagged
            maximum: 80
            Layout.preferredHeight: track.barHeight
            color: track.die ? "#2D83B2" : "#B91C1C"
            text: track.tool ? track.tool.to : ""
        }
        Segments {
            visible: track.replaced
            Layout.fillWidth: true
            Layout.preferredWidth: 24 * Math.max(1, items.length)
            Layout.preferredHeight: track.barHeight
            die: track.die
            items: track.replaced ? track.tool.newItems : []
        }
        Label {
            Layout.preferredWidth: toolingRow.compact ? 48 : 92
            horizontalAlignment: Text.AlignRight
            color: track.unchanged ? "#64748B" : toolingRow.initial ? "#0F172A" : "#92400E"
            text: !track.tool ? "" : track.unchanged ? qsTr("KEEP")
                : (toolingRow.initial ? "" : "\u2192 ") + toolingRow.totalText(track.tool.total)
                  + (toolingRow.compact ? "" : " (" + track.tool.count + "p)")
        }
    }

    Rectangle {
        width: 4
        height: parent.height
        color: toolingRow.accent
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: toolingRow.clicked()
    }

    GridLayout {
        id: content
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: 10
        anchors.rightMargin: toolingRow.compact ? 7 : 10
        y: 5
        columns: toolingRow.compact ? 1 : 2
        columnSpacing: 12
        rowSpacing: 4

        // Side by side in the sidebar, two lines (188 px) in the wide list.
        GridLayout {
            Layout.fillWidth: toolingRow.compact
            Layout.minimumWidth: toolingRow.compact ? 0 : 188
            Layout.maximumWidth: toolingRow.compact ? 10000 : 188
            columns: toolingRow.compact ? 2 : 1
            columnSpacing: 5
            rowSpacing: 4

            RowLayout {
                spacing: 5
                Pill {
                    objectName: "cad-tooling-title"
                    maximum: 140
                    color: toolingRow.accent
                    text: toolingRow.initial ? (toolingRow.compact ? qsTr("INITIAL") : qsTr("INITIAL TOOLING"))
                                             : "\u21C4 " + toolingRow.info.title
                }
                Label {
                    text: !toolingRow.info ? "" : toolingRow.initial ? "S" + toolingRow.info.station
                        : "S" + toolingRow.info.fromStation + "\u2192S" + toolingRow.info.station
                    color: toolingRow.accentText
                }
            }
            RowLayout {
                Layout.fillWidth: true
                spacing: 5
                Pill {
                    visible: toolingRow.initial
                    maximum: 90
                    color: "#B91C1C"
                    text: toolingRow.info ? "P " + toolingRow.info.punch.to : ""
                }
                Pill {
                    visible: toolingRow.initial
                    maximum: 90
                    color: "#2D83B2"
                    text: toolingRow.info ? "D " + toolingRow.info.die.to : ""
                }
                Label {
                    objectName: "cad-tooling-hint"
                    Layout.fillWidth: true
                    Layout.preferredWidth: 60
                    text: toolingRow.hint
                    color: toolingRow.accentText
                    elide: Text.ElideRight
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 4
            Track { tool: toolingRow.info ? toolingRow.info.punch : null }
            Track { tool: toolingRow.info ? toolingRow.info.die : null; die: true }
        }
    }
}
