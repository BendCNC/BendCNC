import QtQuick
import QtTest
import "../qml" as BendCNC
import "../qml/views/panels" as Panels
import "../qml/core/sheetmetal/CadPreviewGeometry.js" as Geometry

Item {
    id: root
    width: 1280
    height: 668

    BendCNC.AppState {
        id: state
        offlineSimulationEnabled: true
    }

    BendCNC.CadImportView {
        id: compact
        width: 864
        height: 668
        appState: state
    }

    Panels.CadStudioView {
        id: studio
        anchors.fill: parent
        appState: state
        viewMode: 1   // the 3D scene is covered by the app capture
    }

    SignalSpy { id: closeSpy; target: studio; signalName: "closeRequested" }

    TestCase {
        name: "CadStudioViewTests"
        when: windowShown

        function row(id, seq) {
            return { id: id, seq: seq, fix: "AUTO", locked: false, angle: "90.0", angleValue: 90,
                     width: "6.0", tonnage: "3.2", tonnageValue: 3.2, vdie: "8mm", dir: "UP", ref: "EDGE",
                     setupLabel: "STD", punch: "GN88", punchName: "Punch", dieName: "Die", chg: "SAME",
                     bg: "0.9494", bgr: "-0.2500", bgrValue: -0.25, status: "OK", errors: [], warnings: [],
                     punchSegmentWidths: [2, 4], punchSegmentStartIn: -3, toolingPhaseIndex: 0 }
        }

        function init() {
            closeSpy.clear()
            state.cadStudioOpen = false
            state.cadImported = true
            state.cadHasErrors = false
            state.cadUnfoldState = "applied"
            state.cadLoadedJson = { bends: [{ id: "A", sequence: 1 }, { id: "B", sequence: 2 }, { id: "C", sequence: 3 }] }
            state.cadSuggestedOrderIds = ["A", "B", "C"]
            state.cadBends = [row("A", 1), row("B", 2), row("C", 3)]
            compact.selectedBendIndex = 0
            studio.stackOpen = false
            wait(10)
        }

        function ids() { return state.cadBends.map(function(r) { return r.id }).join("") }

        function test_expandOpensOnlyWithBends() {
            compact.z = 1
            const button = findChild(compact, "cad-expand-studio")
            verify(button)
            verify(!button.disabled)
            mouseClick(button)
            verify(state.cadStudioOpen)
            state.cadStudioOpen = false
            state.cadBends = []
            verify(button.disabled)
            compact.z = 0
        }

        function test_selectionIsSharedBothWays() {
            studio.selectStep(2)
            compare(compact.selectedBendIndex, 2)
            compact.selectedBendIndex = 1
            compare(studio.step, 1)
            compare(studio.bend.id, "B")
        }

        function test_dragHandleReordersRealRows() {
            const first = findChild(studio, "cad-studio-step-0")
            verify(first)
            const y = first.height / 2
            mousePress(first, 20, y)
            mouseMove(first, 20, y + 20)   // the drag starts after 6 px
            mouseMove(first, 20, y + 2 * (first.height + 6))
            compare(studio.dragFrom, 0)
            compare(studio.dragTo, 2)
            mouseRelease(first, 20, y + 2 * (first.height + 6))
            compare(ids(), "BCA")
            compare(studio.dragFrom, -1)
            compare(studio.step, 2)
        }

        function test_generateIsBlockedByErrorsAndPlanning() {
            const button = findChild(studio, "cad-studio-generate")
            verify(button.active)
            state.cadHasErrors = true
            verify(!button.active)
            state.cadHasErrors = false
            state.cadUnfoldState = "planning"
            verify(!button.active)
            verify(!findChild(studio, "cad-studio-rerun").active)
        }

        function test_compactAndStackButtons() {
            mouseClick(findChild(studio, "cad-studio-stack-toggle"))
            verify(findChild(studio, "cad-studio-stack-overlay").visible)
            studio.stackOpen = false   // the overlay covers the header
            mouseClick(findChild(studio, "cad-studio-compact"))
            compare(closeSpy.count, 1)
        }

        function test_stackGeometryAndMissingData() {
            const stack = Geometry.toolStack(row("A", 1), "punch")
            compare(stack.pieces.length, 2)
            compare(stack.total, 6)
            compare(stack.required, 6)
            // Operator view is mirrored: the 4 in segment is on the left.
            compare(stack.pieces[0].w, 4)
            compare(Geometry.toolStack(null, "punch").pieces.length, 0)
            compare(Geometry.flatPattern(null), null)
            compare(Geometry.foldedModel({ bends: [] }, [], -1, ""), null)
            compare(Geometry.rowBendId({ id: "A-P", partialOf: "A" }), "A")
            compare(Geometry.rowBendId({ id: "A", partialOf: "" }), "A")
        }
    }
}
