import QtQuick
import QtTest
import "../qml" as BendCNC

Item {
    width: 1024
    height: 768

    BendCNC.DataStore { id: store }

    BendCNC.AppState {
        id: state
        offlineSimulationEnabled: true
        virtualInputMode: "NEVER"
    }

    BendCNC.RunView {
        id: view
        width: 650
        height: 700
        appState: state
        dataStore: store
    }

    SignalSpy { id: editSpy; target: view; signalName: "editBendRequested" }

    TestCase {
        name: "ProgramBendListTests"
        when: windowShown

        function cadJson(topology) {
            return JSON.stringify({ schemaVersion: "1.0", topologySchemaVersion: topology,
                                    flatPattern: { width_in: 10, length_in: 4 }, bends: [] })
        }
        function bend(id, angle) {
            return { id: id, name: id, desiredBendAngle: angle, bendWidth: 4, materialThickness: 0.048,
                     backGaugeXPosition: 1.5, backGaugeRPosition: 0, backGaugeJogSpeed: 100,
                     punchName: "Punch", dieName: "Die", vdieValue: 0.63 }
        }
        function init() {
            state.runSimulatedRun = false
            state.runSceneMode = "LIVE"
            state.setProgramsFromStorage([
                { id: "none", name: "No CAD", bends: [bend("a", 90), bend("b", 120), bend("c", 135)] },
                { id: "old", name: "Old CAD", bends: [bend("o", 90)], cadPreviewJson: cadJson("4.0") },
                { id: "v5", name: "V5", bends: [bend("v", 90)], cadPreviewJson: cadJson("5.0") },
                { id: "empty", name: "Empty", bends: [] }
            ], [], [], [], {})
            state.selectProgram(0)
            editSpy.clear()
        }
        function list() { return findChild(view, "program-bend-list") }
        function loader() { return findChild(view, "live-3d-view") }
        function names() { return state.programBends.map(function(b) { return b.name }).join(",") }

        function test_which_programs_show_the_list_data() {
            return [ { tag: "no CAD", index: 0, list: true, rows: 3 }, { tag: "older CAD", index: 1, list: true, rows: 1 },
                     { tag: "V5", index: 2, list: false, rows: 0 }, { tag: "no bends", index: 3, list: true, rows: 0 } ]
        }
        function test_which_programs_show_the_list(data) {
            state.selectProgram(data.index)
            compare(list().visible, data.list)
            compare(!!loader().active, !data.list)
            compare(findChild(list(), "program-bend-list-view").count, data.rows)
        }

        function test_previous_part_is_unloaded() {
            state.selectProgram(2)
            verify(loader().active)
            state.selectProgram(0)
            verify(!loader().active)
            verify(loader().item === null)
        }

        function test_select_and_edit() {
            tryVerify(function() { return findChild(list(), "program-bend-card-1") !== null })
            mouseClick(findChild(list(), "program-bend-card-1"), 200, 5)
            compare(state.selectedRunBend, 1)
            mouseClick(findChild(list(), "program-bend-edit-2"))
            compare(editSpy.count, 1)
            compare(editSpy.signalArguments[0][0], 2)
        }

        function test_length_units_data() {
            return [ { tag: "inches", metric: false, value: "10.0354", text: "10.0354 in" },
                     { tag: "below 100 mm", metric: true, value: "0.9494", text: "24.11 mm" },
                     { tag: "above 100 mm", metric: true, value: "10.0354", text: "25.49 cm" },
                     { tag: "missing", metric: true, value: undefined, text: "0.00 mm" } ]
        }
        function test_length_units(data) {
            state.metricUnits = data.metric
            var shown = list().lenNum(data.value) + " " + list().lenUnit(data.value)
            state.metricUnits = false
            compare(shown, data.text)
        }

        function test_tonnage_level_data() {
            return [ { tag: "one ram", tons: "12.500", level: 0 }, { tag: "over one ram", tons: "12.501", level: 1 },
                     { tag: "machine max", tons: "25.000", level: 1 }, { tag: "over machine max", tons: "25.001", level: 2 },
                     { tag: "missing", tons: undefined, level: 0 } ]
        }
        function test_tonnage_level(data) {
            compare(list().tonnageLevel(data.tons), data.level)
        }

        function test_name_parts_data() {
            return [ { tag: "part number", value: "4 Way Die (0.630in) + Riser [LS-4387]", title: "4 Way Die (0.630in) + Riser", detail: "LS-4387" },
                     { tag: "grade", value: "Hot Rolled Steel (e.g. A36)", title: "Hot Rolled Steel", detail: "e.g. A36" },
                     { tag: "plain", value: "4 Way Die (0.630in)", title: "4 Way Die (0.630in)", detail: "" },
                     { tag: "missing", value: undefined, title: "Die", detail: "" } ]
        }
        function test_name_parts(data) {
            var parts = list().nameParts(data.value, "Die")
            compare(parts.title, data.title)
            compare(parts.detail, data.detail)
        }

        function test_delete_asks_first() {
            tryVerify(function() { return findChild(list(), "program-bend-delete-0") !== null })
            mouseClick(findChild(list(), "program-bend-delete-0"))
            compare(names(), "a,b,c")
        }

        function test_drag_reorders() {
            tryVerify(function() { return findChild(list(), "program-bend-handle-0") !== null })
            var handle = findChild(list(), "program-bend-handle-0")
            // The card moves with the pointer, so use fixed coordinates.
            var start = handle.mapToItem(view, 10, 30)
            mousePress(view, start.x, start.y)
            mouseMove(view, start.x, start.y + 50)
            mouseMove(view, start.x, start.y + 100)
            mouseRelease(view, start.x, start.y + 100)
            compare(names(), "b,a,c")
            compare(state.selectedRunBend, 1)
        }

        function test_locked_during_sim() {
            state.runSimulatedRun = true
            verify(list().locked)
            tryVerify(function() { return findChild(list(), "program-bend-edit-0") !== null })
            mouseClick(findChild(list(), "program-bend-edit-0"))
            compare(editSpy.count, 0)
        }

        // The loading overlay waited for a CAD frame that never comes.
        function test_program_switch_overlay_ends() {
            state.selectProgram(2)
            state.requestProgramSelection(0)
            verify(state.runProgramSwitching)
            tryCompare(state, "runProgramSwitching", false, 3000)
            compare(state.selectedProgramIndex, 0)
        }
    }
}
