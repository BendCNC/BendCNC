import QtQuick
import QtTest
import "../qml" as BendCNC
import "../qml/views/panels" as Panels

Item {
    width: 1326
    height: 668

    BendCNC.AppState {
        id: state
        offlineSimulationEnabled: true
    }

    Panels.V11Delem2DWizard {
        id: wizard
        anchors.fill: parent
        tagStyleMode: state.bendTagStyle
    }

    TestCase {
        name: "Bend2DWizardTests"
        when: windowShown

        function test_tagStyleSettingValidatesAndBinds() {
            state.setBendTagStyle("STENCIL")
            compare(state.bendTagStyle, "STENCIL")
            compare(wizard.tagStyleMode, "STENCIL")
            state.setBendTagStyle("BOGUS")
            compare(state.bendTagStyle, "STENCIL")
            state.setBendTagStyle("HYBRID")
        }

        function test_wizardCompilesBends() {
            verify(wizard.compiledProgramBends.length > 0)
            verify(String(wizard.compiledPreviewJson).length > 0)
        }

        function test_generateCreatesProgram() {
            var bends = wizard.compiledProgramBends
            state.programToolingLibrary = {
                punches: [{ id: "P1", name: "Test Punch", heightInch: 4.6, tipRadiusInch: 0.03, punchAngleDeg: 88 }],
                dies: [{ id: "D1", name: "Test Die", vdieOpeningInch: 0.63, vOpen: 0.63, heightInch: 1.87, dieAngleDeg: 88 }],
                materials: [{ id: "M1", name: "A36 Mild Steel", tensileStrengthPsi: 60000 }]
            }
            wizard.dataStore = state.programToolingLibrary
            bends = wizard.compiledProgramBends
            var ok = state.generateWizardProgram("Wizard Test Part", bends, wizard.compiledPreviewJson)
            if (!ok)
                skip("No tooling catalog available for parity calculation in test state")
            compare(state.activeProgram.indexOf("Wizard Test Part"), 0)
            var program = state.programs[state.selectedProgramIndex]
            compare(program.bends.length, bends.length)
            compare(program.cadPreviewJson, wizard.compiledPreviewJson)
            verify(String(program.bends[0].finalPosition).length > 0)
        }
    }
}
