# RUN angle correction modal

`RunView.qml` `angleCorrectionModal` (button ?° in RUN). The operator enters the measured angle; the signed error is applied to the material OVERRIDE (if active) or to all program bends.

## Measurement side

EXTERNAL / INTERNAL toggle with a profile diagram showing where the protractor reads.
- EXTERNAL (default): the reading uses the programmed angle convention.
- INTERNAL: the reading is the supplement; the app uses `180 - reading`.
Switching side converts the current value so it represents the same physical bend.


UI: 'MEASURED FROM' label with two selectable cards (mini profile + arc, name, target angle for that side); selected card highlighted in cyan.


Component: `qml/RunAngleCorrectionModal.qml` (instanced by RunView as `angleCorrectionModal`). `openPreview(sample)` opens it with sample info; the local V11 designer uses it under SCREEN POPUPS & MENUS > Run Angle Correction.


Design (2026-12-10): V11 two-column layout ported from the local designer candidate (EXTERNAL = outside arc, INTERNAL = inside arc; full-bleed footer).


## RUN cycle buttons (2026-12-10)

`RunView.qml` `ModeOption` (PROGRAM BEND / SINGLE BEND / PROGRAM LOOP / SINGLE REPEAT): the selected option is a solid blue fill (#2B7FB5) with a white dot; positions and sizes are unchanged.


Update: each cycle mode has its own solid selected colour (PROGRAM BEND #2B7FB5 blue, SINGLE BEND #0F8A7E teal, PROGRAM LOOP #7C3AED violet, SINGLE REPEAT #C2410C orange). DWELL HOLD tile is solid amber #D97706 with white text when active.

