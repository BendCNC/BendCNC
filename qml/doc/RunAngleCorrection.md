# RUN angle correction modal

`RunView.qml` `angleCorrectionModal` (button ?° in RUN). The operator enters the measured angle; the signed error is applied to the material OVERRIDE (if active) or to all program bends.

## Measurement side

EXTERNAL / INTERNAL toggle with a profile diagram showing where the protractor reads.
- EXTERNAL (default): the reading uses the programmed angle convention.
- INTERNAL: the reading is the supplement; the app uses `180 - reading`.
Switching side converts the current value so it represents the same physical bend.

