# Modal design versions

## Production = v10 (since 2026-12-02)

Production views import only `modal-previews/v10` (alias `V10`): ColumnRightView
(+RamDroView), V6BackGaugeLeftView, V6ToolsLeftView, V7CreateBendLeftView,
V7ProgramsLeftView and V8SettingsLeftView. The Modal Designer (LATEST or
`--modal-preview --modal-preview-version=v10`) loads these same files, so edits in
`v10` show up in both the designer and the app. In `v10/PreviewScene.qml` the RUN,
CREATE BEND, MANUAL and SETTINGS pages render the production components
(`Production.RunView`, V7CreateBendLeftView, `Production.ManualModeView`,
V8SettingsLeftView). The `RUN_PROPOSAL_*` cockpit pages are still design proposals. Older versions (v1-v8) and the v10 draft archive were removed from the repository (2026-12-03); only `current/` and `v10/` remain.

CREATE BEND (2026-12-02) uses the Precision studio design from the designer`s`v10-gemini-precision/CreateBendLeftView.qml` (previous production view archived as`_archive/V7CreateBendLeftView.pre-designer-20261202.qml`). Its LIVE PREVIEW draws the realcatalog punch/die DXF outlines (`AppState.cadPunchSilhouette` / `cadDieSilhouette`, same asthe RUN canvas) to scale with the material thickness and the air-bend depth for the angle;tools without a DXF fall back to a generic outline from `heightInch`/`vdieOpeningInch`.Not yet ported from the previous view: metric display of lengths.

`current/` renders the actual production popup components with simulated state.
It is the exact visual reference and should not contain alternate designs.

Every other subdirectory is an isolated, editable design candidate. Production
QML does not import those candidates. A selected version must be deliberately
ported into the production components after review.

The Design Lab discovers every direct child folder that contains a
`PreviewScene.qml` and shows each version as a button in the top bar. Creating a
new valid version folder therefore requires no manual registry edit. Press
**RELOAD DESIGN / F5** to refresh both the open scene and the visible version
list; select the new version button to open it.

A candidate must replace only the modal it proposes. Every other selector must
instantiate the corresponding production component directly rather than a
detached approximation. Keep previews in the full `1366 Ã— 768` production
coordinate space; the Design Lab rail is an overlay and must not shift modal
centering.

The `Right panel` selector renders the complete production
`ColumnRightView` at its native `462 Ã— 668` geometry, including `LIVE REPORT`
and `USER CONTROLS` as one unit. Use it as the unchanged production reference
when evaluating a right-panel candidate; proposals should remain isolated in
their version folder until explicitly promoted.

## Create a candidate

1. Compare against `current/`, then copy `v10/` to a new folder such as
	`v2-specialist-name/`.
2. Keep `PreviewScene.qml` as the entry point.
3. Edit any QML inside that version folder without changing production QML.
4. Launch the reference with `qt/tools/launch-modal-previewer.ps1` or the
	candidate with `qt/tools/launch-modal-previewer.ps1 -Version v2-specialist-name`.
5. Tell the implementation agent which folder is approved.

The previewer loads source files directly on PC, so ordinary candidate edits only
require pressing **RELOAD DESIGN** (or `F5`); they do not require rebuilding the
embedded QML resources. The launcher configures the known Qt runtime paths and
only closes another Modal Design Lab instance, leaving the normal Qt app open.

Use `-Rebuild` only after changing the designer shell, C++, CMake, or production
QML. That option closes all `prototype.exe` processes because Windows locks the
executable during linking, rebuilds `prototype`, and opens the requested version:

`qt/tools/launch-modal-previewer.ps1 -Version current -Rebuild`

Standard production geometry:

- Operational: `950 Ã— 600`
- Critical: `850 Ã— 500`
- Notification: `550 Ã— 300`