# 2D Profile Wizard (CREATE BEND)

Production port of the designer `v11-gemini-precision` wizard.

## Flow
- CREATE BEND (`qml/views/panels/V7CreateBendLeftView.qml`) shows a **2D WIZARD** button
  (`show2DWizardButton: true`, set by `qml/CreateBendV7View.qml`). It emits
  `open2DWizardRequested()`, which sets `AppState.bend2DWizardOpen = true`.
- `main.qml` hosts `views/panels/V11Delem2DWizard.qml` in `bend2DWizardFrame`: a rounded (radius 7, MultiEffect mask)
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

- Sharpness: the offscreen layer/MultiEffect mask is enabled only during the open/close animation; at rest the wizard renders directly (sharp NativeRendering text) and four Canvas corner caps keep the rounded corners.

- HiDPI: the wizard profile/tag canvases and the RUN preview canvas (`RunExecutionCanvas.previewCanvas`) set `canvasSize = size � Screen.devicePixelRatio` and scale the context, so they stay sharp under Windows scaling (125%). On the press (dpr 1) this is a no-op.
