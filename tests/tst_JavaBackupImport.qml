import QtQuick
import QtTest
import "../qml" as BendCNC
import "../qml/core/storage/JavaBackupImport.js" as JavaImport

Item {
    id: root
    width: 1366
    height: 768

    BendCNC.JavaImportWizard {
        id: wizard
        width: 820
        height: 600
    }

    TestCase {
        name: "JavaBackupImportTests"
        when: windowShown

        property var state: null
        property var disk: ({})
        property bool failWrites: false

        readonly property var punch: ({ id: "p1", name: "Punch [LS-1]", heightInch: 4, segmentCount8In: 1 })
        readonly property var die: ({ id: "d1", name: "Die", heightInch: 2, vdieOpeningInch: 0.5 })
        readonly property var steel: ({ id: "m1", name: "Steel", materialTensileStrengthPsi: 58000,
            insideRadiusRuleOfThumb: 0.16, materialSpringback: 2 })

        function javaBend(id, extra) {
            return Object.assign({ id: id, name: "Bend " + id, materialThickness: 0.06, desiredBendAngle: 90,
                bendWidth: 6, punchId: "p1", dieId: "d1", materialId: "m1", backGaugeXPosition: 1.5 }, extra || {})
        }

        function backupFiles() {
            return {
                "programs.json": JSON.stringify([
                    { id: "j1", name: "Bracket", bendIds: ["b2", "b1"], cadPreviewJson: "{}" },
                    { id: "j2", name: "Cover", bendIds: ["b3"] },
                    { id: "j3", name: "Broken", bendIds: ["gone"] },
                    { id: "j4", name: "No die", bendIds: ["b5"] }
                ]),
                "bends.json": JSON.stringify([javaBend("b1"), javaBend("b2"), javaBend("b3", { punchId: "p2" }),
                    javaBend("loose"), javaBend("b5", { dieId: "nowhere" })])
                    .replace('"bendWidth":6', '"bendWidth":6,"overriddenFinalBendPosition":NaN'),
                "punches.json": JSON.stringify([
                    { id: "p1", name: "Punch [LS-PBRK-1]", heightInch: 4, segmentCount8In: 3 },
                    { id: "p2", name: "Special", heightInch: 5 }]),
                "dies.json": JSON.stringify([die]),
                "materials.json": JSON.stringify([steel])
            }
        }

        function init() {
            disk = ({})
            failWrites = false
            let component = Qt.createComponent("../qml/AppState.qml")
            verify(component.status === Component.Ready, component.errorString())
            state = component.createObject(root)
            state.storageIoOverride = {
                read: function(url) { return disk[url] === undefined ? null : disk[url] },
                write: function(url, text) {
                    if (failWrites && String(url).indexOf("programs.json") >= 0
                            && String(url).indexOf(".bak") < 0 && text.indexOf("j1") >= 0)
                        return false
                    disk[url] = text
                    return true
                },
                exists: function(url) { return disk[url] !== undefined }
            }
            state.setProgramsFromStorage([{ id: "own", name: "Bracket", bends: [javaBend("own-b")] }],
                [], [punch], [die], [steel], null)
        }

        function cleanup() {
            wizard.appState = null
            wizard.host = null
            wizard.backupData = null
            state.destroy()
            state = null
        }

        function stored(kind) { return JSON.parse(disk[state.writableCurrentDataPath(kind + ".json")]) }

        function test_analyze() {
            let rows = JavaImport.analyze(JavaImport.parse(backupFiles()), state.javaImportLibrary())
            let status = ({})
            rows.forEach(function(r) { status[r.kind + "/" + r.name] = r.status })
            compare(status["programs/Bracket"], "name-exists")
            compare(status["programs/Cover"], "new")
            compare(status["programs/Broken"], "incomplete")
            compare(status["programs/No die"], "incomplete")
            compare(status["punches/Punch [LS-1]"], "different")
            compare(status["punches/Special"], "new")
            compare(status["dies/Die"], "same")
            compare(status["materials/Steel"], "same")
            compare(status["bends/Bend loose"], "new")
        }

        function test_damagedOrForeignFilesAreRefused() {
            verify(!JavaImport.parse({}).ok)
            verify(!JavaImport.parse({ "programs.json": "{oops" }).ok)
            verify(!JavaImport.parse({ "programs.json": "{}" }).ok)
        }

        function test_importAddsAndKeepsExisting() {
            let data = JavaImport.parse(backupFiles())
            // The punch of "Cover" is not ticked, but the program needs it.
            let result = state.importJavaBackup(data, { "programs:0": true, "programs:1": true, "programs:2": true, "bends:0": true })
            verify(result.ok, result.reason)
            compare(result.programs, 2)
            compare(result.bends, 1)
            compare(result.tools, 1)
            let programs = stored("programs")
            compare(programs.map(function(p) { return p.name }), ["Bracket", "Bracket 1", "Cover"])
            compare(programs[1].folder, state.javaImportFolder)
            compare(programs[1].bends.map(function(b) { return b.id }), ["b2", "b1"])
            compare(programs[1].bends[0].seq, 1)
            compare(programs[1].bends[0].backGaugeXPosition, 1.5)
            verify(Number(programs[1].bends[0].finalPosition) !== -2)
            compare(stored("punches").map(function(p) { return p.name }), ["Punch [LS-1]", "Special"])
            compare(stored("punches")[0].segmentCount8In, 1)
            compare(stored("bends").length, 1)
            compare(state.programs.length, 3)
            compare(state.programToolingLibrary.punches.length, 2)
            compare(state.activeProgram, "Bracket")
        }

        function test_reimportCreatesCopiesWithNewIds() {
            let data = JavaImport.parse(backupFiles())
            verify(state.importJavaBackup(data, { "programs:0": true }).ok)
            verify(state.importJavaBackup(data, { "programs:0": true }).ok)
            compare(state.programs.length, 3)
            verify(state.programs[1].id !== state.programs[2].id)
        }

        function test_updateToolKeepsBendCncName() {
            let result = state.importJavaBackup(JavaImport.parse(backupFiles()), { "punches:0": true })
            verify(result.ok, result.reason)
            compare(stored("punches")[0].name, "Punch [LS-1]")
            compare(stored("punches")[0].segmentCount8In, 3)
        }

        function test_failedWriteChangesNothing() {
            failWrites = true
            let result = state.importJavaBackup(JavaImport.parse(backupFiles()), { "programs:0": true, "programs:1": true })
            verify(!result.ok)
            compare(state.programs.length, 1)
            compare(state.programToolingLibrary.punches.length, 1)
        }

        function test_refusedWhileRunning() {
            state.runActive = true
            verify(!state.importJavaBackup(JavaImport.parse(backupFiles()), { "programs:0": true }).ok)
            compare(state.programs.length, 1)
        }

        // Without a press the app starts with Manual already armed.
        function test_worksWithoutAPress() {
            state.offlineSimulationEnabled = true
            verify(state.manualModeEnabled)
            let result = state.importJavaBackup(JavaImport.parse(backupFiles()), { "programs:0": true })
            verify(result.ok, result.reason)
            compare(state.programs.length, 2)
        }

        function test_refusedInManualModeWithAPress() {
            state.machineControl = { manualModeEnabled: true }
            verify(state.manualModeEnabled)
            verify(!state.importJavaBackup(JavaImport.parse(backupFiles()), { "programs:0": true }).ok)
            compare(state.programs.length, 1)
            state.machineControl = null
        }

        function test_wizardFlow() {
            let backups = 0
            let backupOk = false
            wizard.appState = state
            wizard.host = {
                lastError: "Backup could not be created.",
                listJavaBackups: function() { return [{ path: "x.zip", label: "B2611121347", dateText: "", location: "" }] },
                readJavaBackup: function(path) { return { ok: true, error: "", files: backupFiles() } },
                createPreImportBackup: function() { backups++; return backupOk }
            }
            wizard.start()
            compare(findChild(wizard, "java-import-archives").count, 1)
            verify(wizard.openArchive("x.zip", "B2611121347"))
            compare(wizard.step, 1)
            compare(wizard.count("programs", true), 2)
            compare(findChild(wizard, "java-import-contents").count, 4)
            wizard.setAll(false)
            wizard.toggle(wizard.visibleRows[2])   // incomplete: stays unticked
            compare(wizard.count("programs", true), 0)
            wizard.toggle(wizard.visibleRows[1])
            compare(wizard.count("programs", true), 1)
            mouseClick(findChild(wizard, "java-import-next"))
            compare(wizard.step, 2)
            verify(wizard.reviewLines().length > 0)
            // No backup, no import.
            mouseClick(findChild(wizard, "java-import-run"))
            compare(wizard.step, 2)
            verify(findChild(wizard, "java-import-error").visible)
            compare(state.programs.length, 1)
            backupOk = true
            mouseClick(findChild(wizard, "java-import-run"))
            compare(wizard.step, 3)
            compare(backups, 2)
            compare(state.programs.length, 2)
        }
    }
}
