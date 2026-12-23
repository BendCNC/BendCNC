# CAD Import (CAD tab)

Production port of the designer `v11-gemini-precision` CAD menu. The designer's sample data is
replaced by the real import, planner and tooling catalog in `AppState`.

## One layout, two sizes
- `qml/views/panels/CadStudioView.qml` holds the designer layout (`V11CadImportStudio.qml`) for both sizes.
  `expanded: false` is the CAD tab, `expanded: true` is the studio. Each body loads only when it is used.
- `qml/CadImportView.qml` embeds the compact size and keeps the file picker, the tooling details popup,
  the geometry modal and the load progress overlay.

## Compact view
- Header with IMPORT CAD, program name and EXPAND STUDIO; an empty state with BROWSE when no file is loaded.
- Part card, flat pattern preview, bend sequence table, punch stack and GENERATE BEND PROGRAM.
- The bend sequence shows the installed tooling (`CadToolingRow.qml`), in both sizes. The first row is the
  initial tooling. A row above a bend shows what changes there: kept pieces, removed (dashed red) and added
  (green), with KEEP when that tool does not change. Amber means segments only, red means a new punch or die.
  `Geometry.toolingRow()` compares the real stacks, in operator view; `AppState.toolChangeBeforeBend` decides
  whether there is a change. A click selects the step and opens the stack.
- In both sizes a bend is reordered by dragging the grip in its top-left corner (`DragGrip`). Dragging anywhere
  else on the card scrolls the list, and a tap selects the bend.
- The import picker keeps its production functions (folders, samples, USB, search, sorting, new folder).
- The selected step is shared with the studio through `AppState.cadSelectedBendIndex`.

## Studio
- Opened by `AppState.cadStudioOpen`; hosted by `main.qml` in the same animated frame as the 2D wizard.
- It covers STOP and KILL HYDRAULICS, so it closes when the tab changes or a run starts.
- Modes: 1 BEND SIM, 2 FLAT PATTERN, 3 3D FOLDED.
- Left: tooling options, punch stack, step details with editable BG R. Right: planner, restore, draggable steps with LOCK.
- BEND SIM reuses `RunExecutionCanvas` and `LiveScene3D`. PLAY SIM advances through the steps and stops after
  the last one; AT DEPTH shows the still pose at the final position. It only simulates and sends nothing to the press.
- Without a controller the scene uses a nominal ram opening of 8.25 in. Only differences between ram targets
  are drawn, so this value does not change the picture and is never used for a program or a command.
- GENERATE uses the same `AppState.cadAction("generate")` as the compact view.

## Shared code
- `qml/core/sheetmetal/CadPreviewGeometry.js`: `flatPattern`, `foldedModel`, `toolStack`, `rowBendId`, `toolingRow`.
- `CadToolStackBar.qml` in `qml/views/panels`.
- `LiveScene3D.cameraStripVisible` hides the scene's own camera buttons, because the studio has its own.
- MAX TONNAGE compares the total bend tonnage with 25.0 T, like Create Bend. 12.5 T is the limit per cylinder.
- `AppState.cadProgramBendRecords()` builds the bend records for both generation and simulation.
- The stack bar reports NOT COVERED when the segments are shorter than the bend. This is separate from the planner status.

## Automation arguments (with `--tab=5 --cad-import=<file>`)
- `--cad-studio=0|1|2` opens the studio in that mode; `--cad-studio-play` starts the simulation.
- `--cad-picker` opens the import picker.
- `--capture-full` captures after 350 ms and ignores `--capture-delay-ms`. It does not include popups,
  so capture the window itself to check playback, the picker or the result dialog.
- `--cad-generate` saves to the real local program store.

## Tests
- `tests/tst_CadStudioView.qml` and `tests/tst_CadImportView.qml`.
