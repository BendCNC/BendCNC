pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Dialogs
import QtQuick.Layouts
import "core/storage/JavaBackupImport.js" as JavaImport

// Selective import of a Java BendControl backup zip.
// Steps: 0 choose file, 1 choose contents, 2 review, 3 result.
Rectangle {
    id: wizard
    objectName: "java-import-wizard"
    property var appState: null
    property var host: null
    property int step: 0
    property var archives: []
    property string sourceLabel: ""
    property var backupData: null
    property var rows: []
    property var checkedRows: ({})
    property string activeKind: "programs"
    property string errorText: ""
    property var outcome: null
    signal closeRequested()

    readonly property color ink: "#1E293B"
    readonly property color grey: "#64748B"
    readonly property color paper: "#F8FAFC"
    readonly property color line: "#CBD5E1"
    readonly property color green: "#0B7F5A"
    readonly property color amber: "#B45309"
    readonly property color red: "#A82011"
    readonly property color blue: "#0284C7"
    readonly property color charcoal: "#334155"

    readonly property var kinds: [
        { kind: "programs", label: qsTr("PROGRAMS") },
        { kind: "punches", label: qsTr("PUNCHES") },
        { kind: "dies", label: qsTr("DIES") },
        { kind: "materials", label: qsTr("MATERIALS") },
        { kind: "bends", label: qsTr("SINGLE BENDS") }
    ]
    readonly property var visibleRows: rows.filter(function(r) { return r.kind === wizard.activeKind })
    readonly property var plan: backupData && appState
        ? JavaImport.plan(backupData, checkedRows, appState.javaImportLibrary()) : null

    color: "white"
    radius: 8
    clip: true

    function start() {
        step = 0
        errorText = ""
        outcome = null
        backupData = null
        rows = []
        checkedRows = ({})
        archives = host ? host.listJavaBackups() : []
    }

    function openArchive(path, label) {
        errorText = ""
        var read = host.readJavaBackup(path)
        if (!read.ok) {
            errorText = read.error
            return false
        }
        var parsed = JavaImport.parse(read.files)
        if (!parsed.ok) {
            errorText = parsed.error
            return false
        }
        var found = JavaImport.analyze(parsed, appState.javaImportLibrary())
        var initial = ({})
        found.forEach(function(r) { if (r.selected) initial[r.key] = true })
        checkedRows = initial
        rows = found
        backupData = parsed
        sourceLabel = label
        activeKind = "programs"
        step = 1
        return true
    }

    function toggle(row) {
        if (!row.selectable)
            return
        var next = Object.assign({}, checkedRows)
        if (next[row.key]) delete next[row.key]
        else next[row.key] = true
        checkedRows = next
    }

    function setAll(on) {
        var next = Object.assign({}, checkedRows)
        visibleRows.forEach(function(r) {
            if (on && r.selectable) next[r.key] = true
            else delete next[r.key]
        })
        checkedRows = next
    }

    function count(kind, onlyChecked) {
        return rows.filter(function(r) { return r.kind === kind && (!onlyChecked || checkedRows[r.key]) }).length
    }

    function statusLabel(row) {
        if (row.status === "new") return qsTr("NEW")
        if (row.status === "same") return qsTr("ALREADY IN BENDCNC")
        if (row.status === "different") return qsTr("DIFFERENT")
        if (row.status === "imported") return qsTr("ALREADY IMPORTED")
        if (row.status === "name-exists") return qsTr("NAME EXISTS")
        return qsTr("INCOMPLETE")
    }

    function detail(row) {
        if (row.status === "incomplete")
            return row.missingTools.length > 0
                ? qsTr("Cannot be imported: missing %1").arg(row.missingTools.join(", "))
                : qsTr("Cannot be imported: some of its bends are missing from the backup")
        if (row.status === "different")
            return qsTr("Tick to use the Java values: ") + row.differences.map(function(d) {
                return typeof d.to === "object" ? d.key : d.key + " " + d.from + " → " + d.to }).join(", ")
        var parts = []
        if (row.kind === "programs")
            parts.push(qsTr("%1 bends").arg(row.bendCount))
        if (row.status === "name-exists")
            parts.push(qsTr("imported as a copy with a new name"))
        if (row.status === "imported" && row.selectable)
            parts.push(qsTr("tick to import another copy"))
        if (row.manualFinals > 0)
            parts.push(qsTr("%1 with manual final depth").arg(row.manualFinals))
        return parts.join("  ·  ")
    }

    function reviewLines() {
        if (!plan)
            return []
        var out = []
        if (plan.programs.length > 0)
            out.push(qsTr("Programs: %1 (folder \"%2\")").arg(plan.programs.length).arg(appState.javaImportFolder))
        if (plan.bends.length > 0)
            out.push(qsTr("Single bends: %1").arg(plan.bends.length))
        var tools = [["punches", qsTr("Punches")], ["dies", qsTr("Dies")], ["materials", qsTr("Materials")]]
        tools.forEach(function(t) {
            var change = plan[t[0]]
            if (change.add.length > 0)
                out.push(qsTr("%1: %2 new").arg(t[1]).arg(change.add.length))
            if (change.update.length > 0)
                out.push(qsTr("%1: %2 changed to the Java values").arg(t[1]).arg(change.update.length))
        })
        return out
    }

    function reviewWarnings() {
        if (!plan)
            return []
        var out = []
        if (plan.autoTools.length > 0)
            out.push(qsTr("Added because your selection needs them: %1").arg(plan.autoTools.join(", ")))
        if (plan.punches.update.length + plan.dies.update.length + plan.materials.update.length > 0)
            out.push(qsTr("Changing a tool or material also recalculates your existing programs that use it."))
        if (plan.manualFinals > 0)
            out.push(qsTr("Bends with a manual final depth from the Java app: %1. Check them before bending.").arg(plan.manualFinals))
        if (plan.programs.length + plan.bends.length > 0)
            out.push(qsTr("Positions are recalculated with this machine's settings. Check each program before bending."))
        out.push(qsTr("Unsaved edits in the open tab are discarded."))
        return out
    }

    function runImport() {
        errorText = ""
        if (!host.createPreImportBackup()) {
            errorText = host.lastError
            return
        }
        var result = appState.importJavaBackup(backupData, checkedRows)
        if (!result.ok) {
            errorText = result.reason
            return
        }
        outcome = result
        step = 3
    }

    MouseArea { anchors.fill: parent }

    FileDialog {
        id: zipDialog
        title: qsTr("Select a Java BendControl backup")
        nameFilters: [qsTr("Java backups (*.zip)")]
        onAccepted: wizard.openArchive(String(selectedFile), decodeURIComponent(String(selectedFile).split("/").pop()))
    }

    component WizardButton: Button {
        id: wb
        property color base: wizard.charcoal
        implicitWidth: 130
        implicitHeight: 44
        padding: 0
        opacity: enabled ? 1 : 0.45
        Accessible.name: text
        contentItem: Text {
            text: wb.text; color: "white"; font.bold: true; font.pixelSize: 14
            horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
        }
        background: Rectangle { radius: 6; color: wb.down ? Qt.darker(wb.base, 1.15) : wb.base }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 52
            color: wizard.red
            Text {
                anchors.left: parent.left
                anchors.leftMargin: 16
                anchors.verticalCenter: parent.verticalCenter
                text: qsTr("IMPORT FROM JAVA APP")
                color: "white"; font.bold: true; font.pixelSize: 17
            }
            Text {
                anchors.right: parent.right
                anchors.rightMargin: 16
                anchors.verticalCenter: parent.verticalCenter
                visible: wizard.step < 3
                text: qsTr("STEP %1 OF 3").arg(wizard.step + 1)
                color: "white"; font.pixelSize: 14
            }
        }

        StackLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.margins: 14
            currentIndex: wizard.step

            // Step 1: file
            ColumnLayout {
                spacing: 10
                Text {
                    Layout.fillWidth: true
                    text: qsTr("Choose the backup. Your current programs and settings are kept.")
                    color: wizard.grey; font.pixelSize: 14; wrapMode: Text.WordWrap
                }
                ListView {
                    id: archiveList
                    objectName: "java-import-archives"
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    spacing: 6
                    boundsBehavior: Flickable.StopAtBounds
                    model: wizard.archives
                    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
                    delegate: Rectangle {
                        id: archiveRow
                        required property var modelData
                        width: ListView.view.width
                        height: 54
                        radius: 6
                        color: archiveMouse.pressed ? "#E2E8F0" : wizard.paper
                        border.color: wizard.line
                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.leftMargin: 12
                            spacing: 2
                            Text { text: archiveRow.modelData.label; color: wizard.ink; font.bold: true; font.pixelSize: 15 }
                            Text { text: archiveRow.modelData.dateText + "  ·  " + archiveRow.modelData.location; color: wizard.grey; font.pixelSize: 13 }
                        }
                        MouseArea {
                            id: archiveMouse
                            anchors.fill: parent
                            onClicked: wizard.openArchive(archiveRow.modelData.path, archiveRow.modelData.label)
                        }
                    }
                    Text {
                        anchors.centerIn: parent
                        width: parent.width - 40
                        visible: archiveList.count === 0
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        text: qsTr("No Java backups found. Copy the B...zip file to the root of a USB drive and press REFRESH.")
                        color: wizard.grey; font.pixelSize: 15
                    }
                }
            }

            // Step 2: contents
            ColumnLayout {
                spacing: 8
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    Repeater {
                        model: wizard.kinds
                        delegate: Rectangle {
                            id: kindTab
                            required property var modelData
                            readonly property bool current: wizard.activeKind === modelData.kind
                            objectName: "java-import-tab-" + modelData.kind
                            Layout.fillWidth: true
                            Layout.preferredHeight: 50
                            radius: 6
                            color: current ? wizard.charcoal : wizard.paper
                            border.color: wizard.line
                            Column {
                                anchors.centerIn: parent
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: kindTab.modelData.label
                                    color: kindTab.current ? "white" : wizard.ink; font.bold: true; font.pixelSize: 13
                                }
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: qsTr("%1 of %2").arg(wizard.count(kindTab.modelData.kind, true)).arg(wizard.count(kindTab.modelData.kind, false))
                                    color: kindTab.current ? "white" : wizard.grey; font.pixelSize: 12
                                }
                            }
                            MouseArea { anchors.fill: parent; onClicked: wizard.activeKind = kindTab.modelData.kind }
                        }
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    Text { Layout.fillWidth: true; text: wizard.sourceLabel; color: wizard.grey; font.pixelSize: 13; elide: Text.ElideMiddle }
                    WizardButton { text: qsTr("ALL"); implicitWidth: 80; implicitHeight: 36; onClicked: wizard.setAll(true) }
                    WizardButton { text: qsTr("NONE"); implicitWidth: 80; implicitHeight: 36; onClicked: wizard.setAll(false) }
                }
                ListView {
                    id: contentList
                    objectName: "java-import-contents"
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    spacing: 4
                    boundsBehavior: Flickable.StopAtBounds
                    model: wizard.visibleRows
                    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
                    delegate: Rectangle {
                        id: contentRow
                        required property var modelData
                        readonly property bool ticked: wizard.checkedRows[modelData.key] === true
                        width: ListView.view.width
                        height: 50
                        radius: 6
                        color: ticked ? "#ECFDF5" : wizard.paper
                        border.color: ticked ? wizard.green : wizard.line
                        opacity: modelData.selectable ? 1 : 0.6
                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 14
                            spacing: 12
                            Rectangle {
                                Layout.preferredWidth: 24
                                Layout.preferredHeight: 24
                                radius: 4
                                visible: contentRow.modelData.selectable
                                color: contentRow.ticked ? wizard.green : "white"
                                border.color: contentRow.ticked ? wizard.green : wizard.grey
                                Text { anchors.centerIn: parent; visible: contentRow.ticked; text: "\u2713"; color: "white"; font.bold: true; font.pixelSize: 16 }
                            }
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 1
                                Text { Layout.fillWidth: true; text: contentRow.modelData.name; color: wizard.ink; font.bold: true; font.pixelSize: 15; elide: Text.ElideRight }
                                Text { Layout.fillWidth: true; visible: text.length > 0; text: wizard.detail(contentRow.modelData); color: wizard.grey; font.pixelSize: 12; elide: Text.ElideRight }
                            }
                            Text {
                                text: wizard.statusLabel(contentRow.modelData)
                                font.bold: true; font.pixelSize: 12
                                color: contentRow.modelData.status === "new" ? wizard.green
                                    : contentRow.modelData.status === "incomplete" ? wizard.red
                                    : contentRow.modelData.status === "same" ? wizard.grey : wizard.amber
                            }
                        }
                        MouseArea { anchors.fill: parent; onClicked: wizard.toggle(contentRow.modelData) }
                    }
                    Text {
                        anchors.centerIn: parent
                        visible: contentList.count === 0
                        text: qsTr("The backup has none of these.")
                        color: wizard.grey; font.pixelSize: 15
                    }
                }
            }

            // Step 3: review
            ColumnLayout {
                spacing: 10
                Text { text: qsTr("This will be added to BendCNC:"); color: wizard.ink; font.bold: true; font.pixelSize: 16 }
                Repeater {
                    model: wizard.step === 2 ? wizard.reviewLines() : []
                    delegate: Text {
                        required property string modelData
                        Layout.fillWidth: true
                        text: "•  " + modelData; color: wizard.ink; font.pixelSize: 16; wrapMode: Text.WordWrap
                    }
                }
                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: wizard.line }
                Repeater {
                    model: wizard.step === 2 ? wizard.reviewWarnings() : []
                    delegate: Text {
                        required property string modelData
                        Layout.fillWidth: true
                        text: modelData; color: wizard.amber; font.pixelSize: 14; wrapMode: Text.WordWrap
                    }
                }
                Text {
                    Layout.fillWidth: true
                    text: qsTr("A backup of your current data is saved first.")
                    color: wizard.grey; font.pixelSize: 14; wrapMode: Text.WordWrap
                }
                Item { Layout.fillHeight: true }
            }

            // Result
            ColumnLayout {
                spacing: 12
                Item { Layout.fillHeight: true }
                Text {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: qsTr("IMPORT COMPLETE"); color: wizard.green; font.bold: true; font.pixelSize: 22
                }
                Text {
                    objectName: "java-import-result"
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    color: wizard.ink; font.pixelSize: 16
                    text: wizard.outcome && wizard.appState
                        ? qsTr("Programs: %1  Â·  Single bends: %2  Â·  Tools and materials: %3")
                            .arg(wizard.outcome.programs).arg(wizard.outcome.bends).arg(wizard.outcome.tools)
                          + (wizard.outcome.programs > 0
                             ? "\n" + qsTr("The programs are in the folder \"%1\".").arg(wizard.appState.javaImportFolder) : "")
                        : ""
                }
                Item { Layout.fillHeight: true }
            }
        }

        Text {
            objectName: "java-import-error"
            Layout.fillWidth: true
            Layout.leftMargin: 14
            Layout.rightMargin: 14
            Layout.bottomMargin: 8
            visible: wizard.errorText.length > 0
            text: wizard.errorText
            color: wizard.red; font.pixelSize: 14; wrapMode: Text.WordWrap
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 64
            color: wizard.paper
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 14
                anchors.rightMargin: 14
                spacing: 10
                WizardButton {
                    visible: wizard.step < 3
                    text: wizard.step === 0 ? qsTr("CANCEL") : qsTr("BACK")
                    onClicked: {
                        wizard.errorText = ""
                        if (wizard.step === 0) wizard.closeRequested()
                        else wizard.step -= 1
                    }
                }
                Item { Layout.fillWidth: true }
                WizardButton { visible: wizard.step === 0; text: qsTr("REFRESH"); onClicked: wizard.start() }
                WizardButton {
                    // The panel has no desktop file dialog; it lists USB drives instead.
                    visible: wizard.step === 0 && Qt.platform.os !== "linux"
                    text: qsTr("BROWSE..."); base: wizard.blue
                    onClicked: zipDialog.open()
                }
                WizardButton {
                    objectName: "java-import-next"
                    visible: wizard.step === 1
                    text: qsTr("NEXT"); base: wizard.blue
                    enabled: wizard.plan !== null && wizard.plan.total > 0
                    onClicked: wizard.step = 2
                }
                WizardButton {
                    objectName: "java-import-run"
                    visible: wizard.step === 2
                    text: qsTr("IMPORT"); base: wizard.green
                    onClicked: wizard.runImport()
                }
                WizardButton { visible: wizard.step === 3; text: qsTr("DONE"); onClicked: wizard.closeRequested() }
            }
        }
    }
}
