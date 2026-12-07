# LIVE 3D: backgauge fingers and sequence transitions

Implemented in `qml/LiveScene3D.qml`.

## Finger placement
- `placeFingersOnEdge(frame)` computes the stations on the gauge edge (latched per bend).
  The result is stored unclamped in `fingerEdgeZ1/Z2/fingerEdgeTwo`.
- `clampFingersToTravel()` always starts from those unclamped stations (never from an
  already clamped node), so a later table-bounds update cannot leave a finger stuck at
  the previous bend's limit.
- Lateral travel: 27 in (`fingerTravelHalfIn: 13.5`) centred on the table, minus half
  the finger body. Contact must stay on a real edge run (`fingerContactRuns`) with a
  0.5 in margin; the second finger is hidden if it does not fit.

## Machine frame
Scene Z is part-section relative, so the table centre shifts between bends
(e.g. -5.045 / 0 / +5.045 in on Inverter Cover). `machineOffsetZ` is driven by
`tableCentreIn`, which is latched in `syncFrame` only when the pose belongs to the
selected bend (`poseCoherent`). Tooling of the next bend can arrive before its pose;
a live binding to the table bounds made the whole scene jump and come back.

## Sequence transition (full-sequence SIM)
- Only the fingers animate; punch, die and table do not.
- `onSimulatedCycleEnding` -> `startFingerGlide()` captures the end pose (e.g. retracted)
  in machine coordinates (Z + `machineOffsetZ`).
- The visible nodes `fingerView/fingerView2` hold that pose during exit/load, then
  interpolate X, R and Z to the live target over `fingerGlideMs` (700 ms, InOutQuad)
  once the entry phase starts (`transitionPhase === 3`). Target updates mid-glide
  bend the path smoothly instead of restarting it.
- `fingerNode/fingerNode2` remain the logical (computed) placement; outside the glide
  the views follow them directly, so live RUN motion is unfiltered.

## Part entry continuity
The mesh transition (`transitionAt`) does not include the part seat (`partModel.x/y`) nor the table-centre change. At the first entry frame `transSeatCorr` = old world placement - new one (seat rotated by the entry rotation, plus `tableCentreIn` delta); it is added to `partTransitionNode` and faded out with smoothstep over the entry, so there is no jump.

