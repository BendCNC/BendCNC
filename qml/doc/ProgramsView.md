# ProgramsView

## Component Overview

`ProgramsView` is the PROGRAMS tab: a library for the programs that the RUN tab
executes. It is loaded by `main.qml` as tab index 7 and shown second in the
header strip (`LayoutMetrics.tabOrder`). Design notes and data format:
`docs/63-programs-tab.md`.

## Structure

| Item | Description |
|------|-------------|
| `qml/ProgramsView.qml` | `FocusScope` wrapper. Properties `appState`; signal `openInRunRequested()`. |
| `qml/views/panels/V7ProgramsLeftView.qml` | The panel (`objectName: "programs-left-panel-v7"`, 864 x 638, v7 tokens shared with the Tools tab). |
| `qml/AppState.qml` | Owns the data and every mutation. The view never edits `programs` directly. |

`main.qml` connects `openInRunRequested` to `requestTabChange(0)`.

## Panel state

| Property | Meaning |
|----------|---------|
| `filterMode`, `filterFolder` | `"all"`, `"unfiled"` or `"folder"` + folder path (the folder filter includes its subfolders) |
| `canAddSubfolder` | A real folder is selected and is below `appState.programFolderMaxDepth` |
| `searchText` | Case-insensitive name filter |
| `sortKey`, `sortDescending` | Persisted via `appState.persistLocalSetting` |
| `pickedIndex` | Index into `appState.programs` of the highlighted row |
| `rows` | Filtered + sorted view model |
| `railEntries` | Folder rail model in tree order: `mode`, `folder` (path), `label` (leaf), `depth`, `count` (includes subfolders) |
| `canEdit`, `busyReason` | From `appState.programLibraryBusyReason()` |

Functions: `selectFilter`, `chooseSort`, `openPicked`, `renamePicked`,
`duplicatePicked`, `deletePicked`, `movePickedTo`, `newFolder(thenMovePicked, parentPath)`,
`renameSelectedFolder`, `deleteSelectedFolder`, `folderDisplay(path)`.

## Subfolders

- A folder is a path: `"Customer/Project A"` is subfolder `Project A` of
  `Customer`. Programs store the path in `program.folder`; `programFolders`
  (local setting) stores paths. Existing one-level data needs no migration.
- Each name is at most 32 characters and cannot contain `/`. Nesting is
  limited to `programFolderMaxDepth` (4) levels.
- Rail: **NEW** creates a top-level folder; **NEW SUBFOLDER** creates one
  inside the selected folder. Subfolders are indented under their parent.
- **RENAME** edits only the selected folder's own name; its subfolders and
  programs follow automatically.
- **DELETE** removes the folder and all its subfolders. Their programs move up
  to the parent folder (UNFILED for a top-level folder); no program is deleted.
- MOVE TO FOLDER lists the tree; its NEW FOLDER button creates inside the
  folder currently selected in the rail.
- AppState helpers: `programFolderPath`, `programFolderSegments`,
  `programFolderParent`, `programFolderLeaf`, `programFolderDepth`,
  `programFolderWithin`, `programFolderRebase`;
  `createProgramFolder(name, parentPath)`, `renameProgramFolder(path, newName)`,
  `deleteProgramFolder(path)`.

## Object names (tests / automation)

`programs-search`, `programs-sort-<name|created|updated|bends>`,
`programs-new-folder`, `programs-new-subfolder`, `programs-list`, `programs-row-<index>`,
`programs-open-run`, `programs-rename`, `programs-move`, `programs-duplicate`,
`programs-delete`, `programs-move-picker`. Header tab: `left-tab-7`.

## Behaviour notes

- Text entry (search, names) uses the app on-screen keyboard.
- Delete asks through `appState.showConfirmation`.
- When the library is locked (run active or program loading) actions are
  disabled and a strip states the reason.
- Rows keep `appState.programs` indices, so sorting and filtering never change
  which program an action targets.

## Tests

`tests/tst_ProgramLibrary.qml` (AppState rules, in-memory storage),
`tests/tst_ProgramsView.qml` (sort, filter, search, counts, open, lock, move),
`tests/tst_ProgramsOpenInRun.qml` (hand-off to a RunView mounted after the request).

### Moving folders

MOVE (rail, next to SUBFOLDER) opens a picker: TOP LEVEL plus every folder outside the selected subtree. `AppState.moveProgramFolder(path, newParent)` moves the folder with its subfolders and programs; it rejects moves into itself/descendants, same-place moves, name clashes and subtrees that would exceed `programFolderMaxDepth`.


### Browsing folders

Selecting a folder lists its direct subfolders first (amber rows with program count; click to open) followed only by the programs filed directly in it. A search inside a folder still covers the whole subtree.

