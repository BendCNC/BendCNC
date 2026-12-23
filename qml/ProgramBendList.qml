import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import "core/Units.js" as Units

// Bend list shown in RUN for programs without a 3D design, with the same
// card content as the Java app.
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

    readonly property color ink: "#232323"
    readonly property color charcoal: "#2B2B2B"
    readonly property color red: "#A61C10"
    readonly property color blue: "#2B80B4"
    readonly property color green: "#58A60C"
    readonly property int rowPitch: cardHeight + 8
    readonly property int cardHeight: 92

    color: "#E0E0E0"

    function text(value, fallback) {
        return value === undefined || value === null || String(value).length === 0 ? fallback : String(value)
    }
    function lengthText(value) {
        return metric ? Units.lenText(value, true).replace(" ", "\n") : value + "\nIn"
    }
    function showSelected() {
        if (selectedIndex >= 0 && selectedIndex < list.count)
            list.positionViewAtIndex(selectedIndex, ListView.Contain)
    }
    onSelectedIndexChanged: Qt.callLater(showSelected)

    component Chip: Rectangle {
        property string label: ""
        implicitHeight: 21
        radius: 3
        Text {
            anchors.fill: parent
            anchors.leftMargin: 5
            anchors.rightMargin: 5
            text: parent.label
            color: "white"
            font.bold: true
            font.pixelSize: 11
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }
    }

    component Panel: Rectangle {
        property string title: ""
        default property alias content: body.data
        radius: 4
        color: "#E0E0E0"
        Rectangle {
            id: panelHeader
            width: parent.width
            height: 20
            radius: 4
            color: root.charcoal
            Text {
                anchors.fill: parent
                anchors.margins: 2
                text: parent.parent.title
                color: "white"
                font.bold: true
                font.pixelSize: 11
                fontSizeMode: Text.HorizontalFit
                minimumPixelSize: 7
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
        }
        RowLayout {
            id: body
            anchors.top: panelHeader.bottom
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            spacing: 0
        }
    }

    component Value: Text {
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        color: root.ink
        font.bold: true
        font.pixelSize: 11
        horizontalAlignment: Text.AlignHCenter
    }

    component CardButton: Rectangle {
        id: cardButton
        signal clicked()
        property string icon: ""
        Layout.fillWidth: true
        Layout.fillHeight: true
        radius: 4
        opacity: root.locked ? 0.45 : 1
        Image {
            anchors.centerIn: parent
            width: 14
            height: 14
            source: cardButton.icon
            fillMode: Image.PreserveAspectFit
        }
        MouseArea { anchors.fill: parent; enabled: !root.locked; onClicked: cardButton.clicked() }
    }

    Text {
        anchors.centerIn: parent
        visible: list.count === 0
        text: qsTr("NO BEND MOVES AVAILABLE")
        color: root.ink
        font.bold: true
        font.pixelSize: 18
    }

    ListView {
        id: list
        objectName: "program-bend-list-view"
        anchors.fill: parent
        anchors.margins: 8
        spacing: 8
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: root.bends ? root.bends.length : 0
        ScrollBar.vertical: ScrollBar { policy: list.contentHeight > list.height ? ScrollBar.AlwaysOn : ScrollBar.AsNeeded }

        delegate: Item {
            id: row
            required property int index
            readonly property var bend: root.bends[index] || ({})
            readonly property bool selected: root.selectedIndex === index
            width: ListView.view.width - 14
            height: root.cardHeight
            z: handle.pressed ? 2 : 0

            Text {
                width: 30
                height: parent.height
                text: "#" + (row.index + 1)
                color: root.ink
                font.bold: true
                font.pixelSize: 14
                verticalAlignment: Text.AlignVCenter
            }

            Rectangle {
                objectName: "program-bend-card-" + row.index
                x: 30
                y: handle.pressed ? handle.offset : 0
                width: parent.width - x
                height: parent.height
                radius: 7
                color: "#F4F4F4"
                border.color: root.red
                border.width: row.selected ? 3 : 0

                MouseArea { anchors.fill: parent; onClicked: root.bendSelected(row.index) }

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 7
                    spacing: 7

                    Item {
                        Layout.preferredWidth: 26
                        Layout.fillHeight: true
                        opacity: root.locked ? 0.35 : 1
                        Grid {
                            anchors.centerIn: parent
                            columns: 2
                            spacing: 4
                            Repeater { model: 6; Rectangle { width: 9; height: 9; radius: 2; color: root.ink } }
                        }
                        MouseArea {
                            id: handle
                            objectName: "program-bend-handle-" + row.index
                            property real startY: 0
                            property real offset: 0
                            anchors.fill: parent
                            enabled: !root.locked
                            preventStealing: true
                            cursorShape: Qt.SizeVerCursor
                            onPressed: function(mouse) { offset = 0; startY = mapToItem(list, mouse.x, mouse.y).y }
                            onPositionChanged: function(mouse) { offset = mapToItem(list, mouse.x, mouse.y).y - startY }
                            onReleased: {
                                var target = Math.max(0, Math.min(list.count - 1,
                                    row.index + Math.round(offset / root.rowPitch)))
                                offset = 0
                                if (target !== row.index)
                                    root.moveRequested(row.index, target)
                                else
                                    root.bendSelected(row.index)
                            }
                            onCanceled: offset = 0
                        }
                    }

                    Column {
                        Layout.preferredWidth: 68
                        Layout.alignment: Qt.AlignVCenter
                        Text { width: parent.width; text: root.text(row.bend.angle, "90.0") + "\u00B0"; color: root.ink; font.bold: true; font.pixelSize: 22; horizontalAlignment: Text.AlignHCenter }
                        Text { width: parent.width; text: "(" + root.text(row.bend.compensation, "0.0") + "\u00B0)"; color: "#707070"; font.bold: true; font.pixelSize: 11; horizontalAlignment: Text.AlignHCenter }
                        Text { width: parent.width; text: root.text(row.bend.state, ""); color: "#707070"; font.bold: true; font.pixelSize: 10; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 120
                        Layout.alignment: Qt.AlignVCenter
                        spacing: 4
                        Text { Layout.fillWidth: true; text: root.text(row.bend.name, "Bend"); color: root.ink; font.bold: true; font.pixelSize: 13; elide: Text.ElideRight }
                        RowLayout {
                            spacing: 4
                            Chip { Layout.fillWidth: true; Layout.preferredWidth: 1; label: root.text(row.bend.punch, "Punch"); color: root.red }
                            Chip { Layout.fillWidth: true; Layout.preferredWidth: 1; label: root.text(row.bend.die, "Die"); color: root.blue }
                        }
                        RowLayout {
                            spacing: 4
                            Chip {
                                Layout.preferredWidth: 60
                                label: root.metric ? Units.lenText(root.text(row.bend.thickness, "0"), true)
                                                   : root.text(row.bend.thickness, "0.0000") + "\""
                                color: root.charcoal
                            }
                            Chip { Layout.fillWidth: true; label: root.text(row.bend.material, "Material"); color: root.green }
                        }
                    }

                    Panel {
                        Layout.preferredWidth: 176
                        Layout.fillHeight: true
                        title: "BACKGAUGE FINGER LOWER EDGE"
                        Value { text: "X\n" + root.lengthText(root.text(row.bend.x, "0.0000")) }
                        Value { text: "R\n" + root.lengthText(root.text(row.bend.r, "0.0000")) }
                        Value {
                            text: "SPEED\n" + Units.speedText(root.text(row.bend.speed, "100.000"), root.metric)
                                + "\n" + Units.speedLabel(root.metric)
                        }
                    }
                    Panel {
                        Layout.preferredWidth: 92
                        Layout.fillHeight: true
                        title: "RAM LOAD"
                        Value { text: "BEND\nTONNAGE\n" + root.text(row.bend.tonnage, "0.000") + " T" }
                    }

                    ColumnLayout {
                        Layout.preferredWidth: 30
                        Layout.fillHeight: true
                        spacing: 4
                        CardButton { objectName: "program-bend-delete-" + row.index; color: root.red; icon: "icons/fa-trash.svg"; onClicked: root.deleteRequested(row.index) }
                        CardButton { objectName: "program-bend-edit-" + row.index; color: root.blue; icon: "icons/fa-pen-white.svg"; onClicked: root.editRequested(row.index) }
                    }
                }
            }
        }
    }
}
