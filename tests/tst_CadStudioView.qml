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
            const y = 15   // the grip is the top-left corner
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

        function test_touchOnTheCardScrollsAndKeepsTheOrder_data() {
            return [{ tag: "compact", view: compact, list: "cad-bend-list", card: "cad-bend-row-3" },
                    { tag: "studio", view: studio, list: "cad-studio-list", card: "cad-studio-step-3" }]
        }
        function test_touchOnTheCardScrollsAndKeepsTheOrder(data) {
            const names = "ABCDEFGHIJKLMNOP".split("")
            state.cadLoadedJson = { bends: names.map(function(id, i) { return { id: id, sequence: i + 1 } }) }
            state.cadBends = names.map(function(id, i) { return row(id, i + 1) })
            compact.z = data.view === compact ? 1 : 0
            wait(50)
            const list = findChild(data.view, data.list)
            const card = findChild(data.view, data.card)
            verify(list.contentHeight > list.height)
            const start = card.mapToItem(root, card.width / 2, 15)
            const touch = touchEvent(root)
            touch.press(0, root, start.x, start.y).commit()
            for (let i = 1; i <= 8; ++i) {
                wait(16)
                touch.move(0, root, start.x, start.y - i * 12).commit()
            }
            compare(studio.dragFrom, -1)
            verify(list.contentY > 20, "contentY " + list.contentY)
            touch.release(0, root, start.x, start.y - 96).commit()
            compare(ids(), names.join(""))
            compact.z = 0
        }

        function test_touchOnTheGripReordersCompactRows() {
            compact.z = 1
            const grip = findChild(compact, "cad-bend-grip-0")
            const start = grip.mapToItem(root, 20, 20)
            const touch = touchEvent(root)
            touch.press(0, root, start.x, start.y).commit()
            for (let i = 1; i <= 6; ++i)
                touch.move(0, root, start.x, start.y + i * 18).commit()
            touch.release(0, root, start.x, start.y + 108).commit()
            compare(ids(), "BCA")
            compact.z = 0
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

        function tooling(id, seq, punch, widths, rack) {
            const r = row(id, seq)
            r.punch = punch
            r.punchId = punch
            r.dieId = "D8"
            r.punchSegmentWidths = widths
            r.punchSegmentStartIn = 0
            r.dieSegmentWidths = [6]
            r.dieSegmentStartIn = 0
            r.toolingPhaseIndex = rack
            r.toolingRackIndex = rack
            return r
        }

        function ops(items) { return items.map(function(i) { return i.op[0] + i.w }).join(" ") }

        function test_segmentDiff() {
            compare(ops(Geometry.segmentDiff([1, 2, 4], [1, 4, 8])), "k1 r2 k4 a8")
            compare(ops(Geometry.segmentDiff([1, 2], [1, 2])), "k1 k2")
            compare(Geometry.segmentDiff([1, 2], [4, 8]).length, 0)
            compare(Geometry.segmentDiff([], [4]).length, 0)
            compare(Geometry.missingPieces([2, 2, 4], [4, 2]).join(), "2")
        }

        function test_initialToolingRowOpensTheStack() {
            const initial = findChild(studio, "cad-studio-tooling-initial")
            verify(initial.visible)
            verify(initial.info.initial)
            compare(initial.info.punch.to, "GN88")
            compare(ops(initial.info.punch.items), "k4 k2")   // operator view
            verify(findChild(compact, "cad-tooling-initial").info.initial)
            verify(!findChild(studio, "cad-tool-change-1").visible)
            studio.selectStep(2)
            mouseClick(initial)
            compare(studio.step, 0)
            verify(studio.stackOpen)
        }

        function test_toolChangeRows() {
            state.cadBends = [tooling("A", 1, "GN88", [2, 4], 0), tooling("B", 2, "GN88", [2, 4, 8], 1),
                              tooling("C", 3, "GN30", [2, 4], 2)]
            wait(10)
            const edit = findChild(studio, "cad-tool-change-1")
            verify(edit.visible)
            verify(!edit.profileChange)
            compare(edit.info.punch.mode, "inline")
            compare(ops(edit.info.punch.items), "a8 k4 k2")
            compare(edit.info.die.mode, "unchanged")
            compare(edit.hint, "P: ADD 8\"")
            const swap = findChild(compact, "cad-tool-change-2")
            verify(swap.visible)
            verify(swap.profileChange)
            compare(swap.info.punch.mode, "replace")
            compare(swap.hint, "P: GN88 \u2192 GN30")
            // The row sits between the cards without covering them.
            const previous = findChild(studio, "cad-studio-step-0")
            const next = findChild(studio, "cad-studio-step-1")
            verify(edit.implicitHeight > 40)
            compare(next.y - previous.y - previous.height, edit.implicitHeight + 12)
            mouseClick(edit)
            compare(studio.step, 1)
            verify(studio.stackOpen)
        }

        function test_sameRackIsNotAChange() {
            state.cadBends = [tooling("A", 1, "GN88", [2, 4], 0), tooling("B", 2, "GN88", [8], 0), row("C", 3)]
            wait(10)
            verify(!findChild(studio, "cad-tool-change-1").visible)
        }

        function test_coStationsAreInstalledPieces() {
            const first = tooling("A", 1, "GN88", [2], 0)
            first.toolingCoStations = [{ punchWidths: [4], punchStartIn: 10, dieWidths: [], dieStartIn: 0 }]
            const info = Geometry.toolingRow(null, first, null)
            compare(info.punch.count, 2)
            compare(info.punch.total, 6)
        }

        function test_dragAcrossAToolChange() {
            state.cadBends = [tooling("A", 1, "GN88", [2, 4], 0), tooling("B", 2, "GN88", [2, 8], 1),
                              tooling("C", 3, "GN88", [2, 8], 1)]
            wait(10)
            const first = findChild(studio, "cad-studio-step-0")
            const second = findChild(studio, "cad-studio-step-1")
            const target = second.y - first.y + second.height / 2
            mousePress(first, 20, 10)
            mouseMove(first, 20, 30)
            mouseMove(first, 20, target)
            compare(studio.dragTo, 1)
            mouseRelease(first, 20, target)
            compare(ids(), "BAC")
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
