# Manual mode

## Repeat stroke and held pedal (2026-12-11)

With REPEAT on, a completed stroke is not re-armed while the pedal is still held (`bendJogPedal` or backend `bendPedal`). `manualRepeatAwaitPedalRelease` waits for release, then dispatches the next stroke, which needs a fresh pedal tap. Turning REPEAT off clears the wait.


## Precision layout (2026-12-22)

`qml/ManualModeView.qml` is the production port of the designer `ManualLeftView.qml`.

- The designer file enables controls without a machine (`designerInteractive`) and keeps local fallback values. Neither was ported: motion needs `pressCanOperate`, AUTO needs `contactProfileCanOperate`, SEAT needs `standaloneSeatAvailable`, and an active hold can always be cancelled.
- The tonnage gauge is scaled to 12.5 T per ram, the limit applied by `setManualSetting`.
- The live tonnage pill shows a dash without ram telemetry.
- Stroke-map labels are QML `Text`, not Canvas text, so they stay sharp under Windows scaling.
- Test: `tests/tst_ManualModeView.qml`.
