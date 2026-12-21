# 2D Profile Wizard (CREATE BEND)

Production port of the designer `v11-gemini-precision` wizard.

## Flow
- CREATE BEND (`qml/views/panels/V7CreateBendLeftView.qml`) shows a **2D WIZARD** button
  (`show2DWizardButton: true`, set by `qml/CreateBendV7View.qml`). It emits
  `open2DWizardRequested()`, which sets `AppState.bend2DWizardOpen = true`.
- `main.qml` hosts `views/panels/V11Delem2DWizard.qml` in a Loader (`bend2DWizardLoader`)
  that covers the left and right columns (1326 x 668). The loader is only active while open.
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
