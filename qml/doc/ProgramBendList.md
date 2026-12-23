# ProgramBendList

`qml/ProgramBendList.qml` is the bend list RUN shows instead of the canvas when
the active program has no schema 5 CAD export, such as Java app imports.

- Inputs: `bends`, `selectedIndex`, `metric`, `locked`.
- Signals: `bendSelected`, `editRequested`, `deleteRequested`, `moveRequested`.
  The list never changes data itself; `RunView.qml` handles the signals.
- `locked` disables edit, delete and reorder. Selecting stays available and
  `AppState.selectRunBend` decides whether to accept it.
- If `cardHeight` changes, `rowPitch` follows it and drag reordering keeps working.

The V11 Modal Designer entry *Run Bend List* hosts this same file at its RUN
size, with the saved programs in read-only mode. Changes to the file show in the
designer after F5 and in the app after a rebuild.
