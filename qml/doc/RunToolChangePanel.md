# RunToolChangePanel

`qml/RunToolChangePanel.qml` is the RUN tool change operator panel (docs 42b).
RunView centers it over the canvas; it is visible while
`appState.runToolChangeActive` and `toolChangeState !== "DONE"`.

Layout (V11 light design, no animations):

- **Header**: kicker `TOOL CHANGE · BEFORE BEND #n`, a headline with the
  operator action for the current `toolChangeState`, and 3 step pills
  (Position / Swap / Seat).
- **Body**: one detail line plus two cards, *ON MACHINE NOW* and *INSTALL NEW*,
  each with punch/die names, punch height and a front-view diagram from
  `appState.toolChangeLayout(info)` (red = remove, green = install,
  grey = keep, dashed centerline ℄).
- **Footer**: HOLD JOG DOWN (`runToolChangeJogDown`), TOOLING REMOVED
  (`runToolChangeToolingRemoved`), SEAT AGAIN, a passive status pill, legend
  and the BACKOFF selector (`setToolChangeBackoff`, editable only in
  `AWAIT_TOUCH`/`IDLE`).

The object names `run-tool-change-panel`, `run-tool-change-jog-down`,
`run-tool-change-removed` and `run-tool-change-seat-again` are kept for tests.
The V11 Modal Designer entry *Run Tool Change* hosts the real RunView and lets
you step through every phase.
