# 2D Profile Wizard (CREATE BEND)

Production port of the designer `v11-gemini-precision` wizard.

## Flow
- CREATE BEND (`qml/views/panels/V7CreateBendLeftView.qml`) shows a **2D WIZARD** button
  (`show2DWizardButton: true`, set by `qml/CreateBendV7View.qml`). It emits
  `open2DWizardRequested()`, which sets `AppState.bend2DWizardOpen = true`.
- `main.qml` hosts `views/panels/V11Delem2DWizard.qml` in `bend2DWizardFrame`: a rounded (radius 7)
  overlay anchored to the left column that animates its width 864 ? left+right (260 ms OutCubic) on open and back
  on close, with an opacity fade. The wizard keeps its full size while the frame reveals it.
- On PC the desktop shortcut launches with `--offline-validation` (offline simulation, no MACHINE CONNECTION FAILED).
- Wizard inputs: `dataStore` = `AppState.programToolingLibrary` (punches/dies/materials),
  `tagStyleMode` = `AppState.bendTagStyle`.
- **Close** (`closeRequested`) closes the overlay.
- **Generate** (`generateRequested`, step 3) calls
  `AppState.generateWizardProgram(partName, compiledProgramBends, compiledPreviewJson)`.
  It resolves the tooling by id, then by name, computes START/CLAMP/FINAL with
  `calcBendParity` (same record shape as CAD generation), and saves the result through
  `setActiveProgram(..., "cad", previewJson)`. On success the overlay closes and the app
  switches to RUN. If any bend cannot be calculated, an alarm is raised and nothing is saved.

## 3D Bend Tag Style setting
- SETTINGS (`V8SettingsLeftView.qml`) has a **3D Bend Tag Style** row with the options
  `CLASSIC`, `STENCIL`, `EDGE` and `HYBRID` (default `HYBRID`).
- It writes through `AppState.setBendTagStyle()`, which validates the value and persists it in
  Qt settings (`bendTagStyle`). The value is restored in `applyLocalSettings`.

## CREATE BEND preview
- The designer's DXF loader was not ported, because production already draws real catalog
  tooling (`punchOutline()` / `dieOutline()`, at 1:1 scale with thickness). Only the button
  and layout widths (82→78, 76→72) were merged.

## Tests
- `tests/tst_Bend2DWizard.qml` covers:
  - tag-style validation and binding
  - wizard compilation
  - program generation (bends, preview JSON and final positions)

- Opening on the press: the page is loaded and drawn almost transparent for 3 frames, then the frame animates a still picture of it (`layer.live: false`), without a mask. At rest it renders directly (sharp NativeRendering text). Four Canvas corner caps give the rounded corners. Each animation logs `PANEL-ANIM open|close frames N`.

- Text sharpness: Canvas `fillText` is grayscale-AA raster and looks soft under Windows scaling. The profile canvas (step 1) and the 3D tag canvas (step 2) draw only shapes/pills; their label text is collected into `textLabels` and rendered by a child `Repeater` of QML `Text` (NativeRendering; rotated stencil tags use QtRendering with outline). Do not set `canvasSize` for HiDPI: it is a logical size and shrinks the drawing (reverted `bcb7110`).

## Undo/redo
The wizard keeps up to 40 profile snapshots (flanges, bends, heading, selection) for undo/redo.


## Radius, bump and flange checks (2026-12-22)
- Inside radius = V opening x material rule x tensile/60 ksi, never below the punch tip radius. The radius card and the summary show IR and OR.
- Each bend can carry its own bump radius (BUMP R).
- Warnings cover the minimum flange and the minimum angle of the selected die.
- Add-flange arrows follow the real heading of the profile, and remove works on the active end.
- Dragging an endpoint takes one undo snapshot. The program name uses a large touch QWERTY keyboard.
- The production file keeps the sharp `textLabels` overlays, so do not replace it with the designer copy.
