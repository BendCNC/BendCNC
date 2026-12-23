import QtQuick
import "../../core/Units.js" as Units
import "../../core/sheetmetal/CadPreviewGeometry.js" as Geometry

// Installed punch or die segments for one CAD bend, to scale, with gaps and
// the required bend length (amber outline).
Item {
    id: bar
    property var bend: null
    property string kind: "punch"
    property bool metric: false
    property int barHeight: 24
    property bool showCaption: true

    readonly property var stack: Geometry.toolStack(bend, kind)
    readonly property bool covered: stack.total + 0.01 >= stack.required
    readonly property real margin: stack.total - stack.required
    readonly property real pxPerIn: width / Math.max(stack.hi - stack.lo, 1e-6)

    function len(value, decimals) {
        return metric ? Units.len(value, true) : value.toFixed(decimals) + "\""
    }

    implicitHeight: barHeight + (showCaption ? 24 : 8)

    Rectangle {
        visible: bar.stack.required > 0
        x: (bar.stack.center - bar.stack.required / 2 - bar.stack.lo) * bar.pxPerIn
        y: 1
        z: 2
        width: bar.stack.required * bar.pxPerIn
        height: bar.barHeight + 6
        color: bar.covered ? "#12F59E0B" : "#1ADC2626"
        border.color: bar.covered ? "#F59E0B" : "#DC2626"
        border.width: 2
        radius: 4
    }

    Repeater {
        model: bar.stack.gaps
        Item {
            required property var modelData
            x: (modelData.x - bar.stack.lo) * bar.pxPerIn
            y: 4
            z: 3
            width: modelData.w * bar.pxPerIn
            height: bar.barHeight
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                height: 1
                color: "#DC2626"
            }
            Rectangle {
                anchors.centerIn: parent
                width: gapLabel.implicitWidth + 8
                height: 16
                radius: 3
                color: "#FEF2F2"
                border.color: "#DC2626"
                Text {
                    id: gapLabel
                    anchors.centerIn: parent
                    renderType: Text.NativeRendering
                    text: qsTr("GAP ") + bar.len(Math.round(modelData.w * 1000) / 1000, 3)
                    color: "#B91C1C"
                    font.pixelSize: 11
                    font.bold: true
                }
            }
        }
    }

    Repeater {
        model: bar.stack.pieces
        Rectangle {
            required property var modelData
            x: (modelData.x - bar.stack.lo) * bar.pxPerIn
            y: 4
            width: Math.max(2, modelData.w * bar.pxPerIn)
            height: bar.barHeight
            opacity: modelData.active ? 1 : 0.55
            radius: 3
            color: bar.kind === "die" ? "#786956" : "#334155"
            border.color: "#F8FAFC"
            Text {
                anchors.centerIn: parent
                visible: implicitWidth + 2 <= parent.width
                renderType: Text.NativeRendering
                text: bar.metric ? Units.len(modelData.w, true) : String(Math.round(modelData.w * 100) / 100) + "\""
                color: "#FFFFFF"
                font.family: "Consolas"
                font.pixelSize: 11
                font.bold: true
            }
        }
    }

    Text {
        visible: bar.showCaption
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        renderType: Text.NativeRendering
        text: bar.stack.pieces.length === 0 ? qsTr("No stack assigned")
            : qsTr("Bend ") + bar.len(bar.stack.required, 3)
              + "  \u00B7  " + (!bar.covered ? qsTr("NOT COVERED") + " (" + bar.len(bar.margin, 2) + ")"
                 : bar.margin >= 0.015 ? "+" + bar.len(bar.margin, 2) + " " + qsTr("margin") : qsTr("COVERED"))
        color: bar.stack.pieces.length === 0 ? "#64748B" : (bar.covered ? "#B45309" : "#B91C1C")
        font.family: "Consolas"
        font.pixelSize: 10
        font.bold: true
    }
}
