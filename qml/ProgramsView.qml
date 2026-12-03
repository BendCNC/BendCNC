import QtQuick
import "modal-previews/v10" as V10

// Production PROGRAMS tab: program library (folders, sort, search, open in RUN).
FocusScope {
    id: root
    objectName: "programs-view"
    property var appState: null
    // main.qml switches to the RUN tab when this fires.
    signal openInRunRequested()
    focus: true

    V10.V7ProgramsLeftView {
        anchors.fill: parent
        appState: root.appState
        focus: true
        onOpenInRunRequested: root.openInRunRequested()
    }
}
