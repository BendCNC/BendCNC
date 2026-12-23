# ProgramBendList

`qml/ProgramBendList.qml` is the bend list RUN shows instead of the canvas when
the active program has no schema 5 CAD export, such as Java app imports.

- Layout: sequence rail on the left (select, drag, edit, delete) and the details
  of the selected bend on the right.
- Inputs: `bends`, `selectedIndex`, `metric`, `locked`.
- Signals: `bendSelected`, `editRequested`, `deleteRequested`, `moveRequested`.
  The list never changes data itself; `RunView.qml` handles the signals.
- `locked` disables edit, delete and reorder. Selecting stays available and
  `AppState.selectRunBend` decides whether to accept it.
- Punch, die, material and thickness are solid color tiles, two per row, with
  a narrow thickness tile so the material gets the rest of the row. A trailing
  `[part]` or `(e.g. grade)` in the name moves to the top right of its tile.
- Tonnage is green up to 12.5 T (one ram), amber above it and red above 25 T (the
  machine), the same limits as the CAD checks. The bar is full at 25 T.
- The step dots show the position of the selected bend, not completed bends.
- If `rowHeight` changes, `rowPitch` follows it and drag reordering keeps working.
- Metric lengths show as mm below 100 mm and as cm above. Take the unit from
  `lenUnit(value)`; never write a fixed "mm" next to `lenNum(value)`.

The V11 Modal Designer entry *Run Bend List* hosts this same file at its RUN
size, with the saved programs in read-only mode. Changes to the file show in the
designer after F5 and in the app after a rebuild.
