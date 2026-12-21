import QtQuick
import "views/panels" as V10

// Production CREATE BEND tab: renders the v7 designer panel bound to the live AppState.
FocusScope {
    id: root
    objectName: "create-bend-v7-view"
    property var appState: null
    focus: true

    V10.V7CreateBendLeftView {
        anchors.fill: parent
        appState: root.appState
        focus: true
        show2DWizardButton: true
        onOpen2DWizardRequested: if (root.appState) root.appState.bend2DWizardOpen = true
    }
}
