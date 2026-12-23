# BendCNC

BendCNC is the operator HMI for the **Titan 25T** CNC hydraulic press brake, written in
**Qt 6 / QML / C++**. One code base runs on the machine panel (an ARM64 Linux single-board
computer such as the Orange Pi 3B with a touch screen), on Windows / Linux PCs for offline
programming and simulation, and on Android tablets connected to the controller over USB serial.

> ⚠️ **SAFETY WARNING**
> This software commands a hydraulic press brake. Use it only with the machine's hardware
> safety systems in place. You use this software entirely at your own risk (see the GPL-3.0
> "no warranty" clauses).

## Part of the BendCNC ecosystem

| Repository | Role |
|---|---|
| **[BendCNC](https://github.com/BendCNC/BendCNC)** (this repo) | Qt/QML operator HMI |
| [machine-firmware](https://github.com/BendCNC/machine-firmware) | Press controller firmware (Arduino UNO R4 Minima); the HMI talks to it over a serial port |
| [sequence-planner](https://github.com/BendCNC/sequence-planner) | Bend-sequence planner, included here as the `sequence-planner/` git submodule |
| [fusion-addin](https://github.com/BendCNC/fusion-addin) | Autodesk Fusion add-in that exports `.bend` parts imported by this app |

## Table of contents

- [Features](#features)
- [Repository layout](#repository-layout)
- [Requirements](#requirements)
- [Building](#building)
- [Running](#running)
- [Configuration](#configuration)
- [Tests](#tests)
- [Release and deployment](#release-and-deployment)
- [Versioning](#versioning)
- [Troubleshooting / FAQ](#troubleshooting--faq)
- [Contributing](#contributing)
- [License](#license)

---

## Features

- **Run** — execute programs bend by bend with live ram/back-gauge DRO, tonnage and a 3D
  simulation of each bend (part, punch, die and back-gauge fingers). Programs without a 3D design,
  such as Java app imports, show their bend list instead: tap a card to select it, drag the
  handle to reorder, or use its buttons to edit or delete the bend.
- **Programs** — library of saved bend programs.
- **Create bend** — edit bends: angle, material, thickness, flange length, back-gauge position,
  dwell, tonnage.
- **Tools** — punch and die catalog.
- **Back gauge** — back-gauge jog and positioning.
- **Manual** — manual ram/back-gauge jog, measurement and calibration. The measurement modal
  shows Y1/Y2 skew and the ram tilt angle (atan(skew / 33 in cylinder spacing)) with the low side.
  **SEAT** (Constant tonnage hold row) seats the punches outside a program: same pedal-owned
  firmware seat as the RUN tool change, sent as `TH:SEATEQ` when Settings → Tool Change: Equal
  Tonnage Seat (Experimental) is on (Settings → DISPLAY). Requires Manual enabled with the press
  homed and idle.
  While a Manual Constant Tonnage Hold is armed or running, each tap of the **left palm switch
  lowers the target by 0.5 T** and each tap of the **right palm switch raises it by 0.5 T**
  (range 0.5–24 T). The new value also shows in the target field and takes effect live through
  `TH:TGT:<T>` (firmware r36e66+). A rejection (`{TH:TGT:REJECTED}`) does not end the hold.
   Requires firmware r36e67+ for reliable short taps: the controller latches each palm press until a
   status frame carrying it is written (r36e66 could drop taps between 300 ms frames under busy TX).
   The serial transport allowlist accepts exactly `<TH:TGT:T.TT>` (0.5–24 T); before this the frame
   was rejected locally (`result=disabled`) and the TARGET display never changed. The TARGET field in
   Manual shows the live value after each accepted tap.
   The same palm taps also work during the Manual **SEAT** (standalone seat); firmware r36e69+
   accepts `TH:TGT` while a SEAT is active. Firmware r36e69 also adds a hard over-target guard:
   above target + 0.1 T (r36e71; was 0.03 in r36e69, too tight for sensor noise) no TH/SEAT path may command further descent (2026-12-03 a 1.00 T SEAT
   overshot to 2.15 T). Root cause (fixed in r36e70): the r36e59 SEAT 0.45 IPM breakaway floor was written into the force-loop state, so the loop learned it as holding authority (ha=0.450 at 0.93 T) and kept descending. The floor is now dispatch-only and the over-target guard only zeroes the dispatched descent, leaving normal TH regulation unchanged. r36e72 applies the same dispatch-only breakaway floor in the SEAT HOLD phase (a seat that relaxed to 0.55 T crawled ~30 s at 0.07-0.16 IPM).
   Firmware r36e68 also exempts Manual pedal TH RELEASE LOAD from the fine-leveling stall timeout
   (it aborted with `TH:ERROR:NO_PROGRESS mask=4` on a steady 2.9 mil split while both rams rose);
   the absolute 0.025 in split abort still applies.
  This does not apply in Measure/Calibrate, RUN, or SEAT.
- **Tool change TOUCH backoff** — 0.010 in (default, same as ADVANCE contact release) or
  0.100 in. Requires firmware 1.0.48 or newer.
- **RUN tool change steps** — (1) pedal: the punch touches the die and backs off; (2) pedal
  released: the ram holds its position and split (firmware r36e61+) while the operator swaps the
  tooling and snugs the clamp screws by hand; (3) pedal: tonnage hold to the seat target, then
  fully tighten the screws and release.
- **Ram level** — in Calibrate (known uniform piece spanning the full tooling length), after
  the calibration completes **SAVE LEVEL** adds the averaged Y1−Y2 of the accepted samples to the
  Y2 offset in controller EEPROM (firmware `$L=`, max ±0.100 in). Takes effect at the next HOME.
  Settings shows the stored offset and **RESET** sets it back to 0 (also at the next HOME).
- **CAD import** — open `.bend` files from the Fusion add-in; automatic bend sequence,
  orientation and gauging. Search, new folder and rename open the on-screen keyboard.
- **Import from the Java app** — Backup & Restore > **IMPORT FROM JAVA APP** reads a Java
  BendControl backup (`B<date><name>.zip`) and lets you pick programs, punches, dies, materials and
  single bends. Backups are listed from this computer and from USB drives; the press mounts FAT32, exFAT and
  NTFS drives by itself (older SD cards need one step, see `deploy/README.md`). The import only adds
  records (programs go to the "Java import" folder, repeated names get a number) and saves a backup
  first. A tool or material that differs is only changed if you tick it. The Java backup has no
  machine settings or calibration. Positions are recalculated here, so check each program before
  bending.
- **On-screen keyboard** — shown in an overlay layer, above modal dialogs.
- **Settings** — units (inch/mm), speeds, safety, serial port, display sleep, Wi-Fi (panel).
- **Firmware** — firmware version check / update from the panel.
- **Simulation mode** — without a press connected the app runs in simulation, so every screen can
  be used on a PC.

### Back-gauge units

Back-gauge positions, jog step, jog speed and SET values are canonical inches end-to-end. The
native backend always emits G20 and scales GRBL reports accordingly. Selecting MILLIMETER (or
metric units) only converts display and keyboard entry (mm → in before any command). This applies
since 1.0.61; before that, a MILLIMETER setting sent mm numbers as G20 inches.

---

## Repository layout

| Path | Contents |
|---|---|
| `src/main.cpp` | Application entry point |
| `src/MachineControlBackend.*`, `src/MachineProtocolParsers.*` | Machine state, command dispatch and serial protocol parsing |
| `src/SerialMachineTransport.*`, `src/SerialDeviceDiscovery.*`, `src/NullMachineTransport.*`, `src/AndroidUsbSerialPort.*` | Serial transports (desktop, Android USB, simulation) |
| `src/MachineFirmwareBackend.*` | Firmware version check / update |
| `src/HostSystemBackend.*`, `src/DisplaySleepController.*` | Panel OS integration (Wi-Fi, display sleep, restart) |
| `src/NativeRunRenderer.*`, `src/CanvasPainterRunRenderer.*`, `live3d/` | Run-view 2D/3D renderers |
| `src/UnfoldSequencePlanner.*` | Bridge to the bend-sequence planner |
| `sequence-planner/` | Git submodule: [BendCNC/sequence-planner](https://github.com/BendCNC/sequence-planner) |
| `src/PressTelemetryRecorder.*`, `src/RunFrameTiming.*` | Telemetry recording and frame timing |
| `src/LicenseManager.*` | Optional license client (disabled by default, see [Build options](#build-options)) |
| `qml/` | All views (`*View.qml`), popups and `AppState.qml` |
| `qml/core/` | Pure-JS engines: sheet-metal fold solver, pose graph, sequence mapping |
| `qml/data/current/` | Initial (empty) catalogs and settings |
| `qml/fonts/`, `qml/icons/`, `assets/` | Fonts and images |
| `viewer3d/` | Stand-alone 3D scene viewer (`unfold3d_viewer`) |
| `setup/` | Installer app and `bendcnc-install.sh` |
| `setup.ps1`, `setup.sh` | CAD-import runtime setup (Python, Node.js, submodule) |
| `deploy/arm64/` | ARM64 cross build (Docker) and panel helper scripts |
| `deploy/kiosk-image/` | Orange Pi 3B kiosk SD-image build and verification scripts |
| `deploy/firmware/` | Firmware images shipped with the panel image |
| `tests/` | Qt Quick Test (`tst_*.qml`) and C++ unit tests (`tst_*.cpp`) |
| `cmake/`, `tools/feature-guard.txt` | Build-time feature regression guard |

---

## Requirements

| | Version |
|---|---|
| Qt | **6.8 or newer** (developed with 6.11). Modules: Quick, QuickControls2, SerialPort, Network, Concurrent. Optional: Quick3D, CanvasPainter |
| CMake | 3.16+ |
| Build tool | Ninja (recommended) |
| Compiler | C++17: MinGW 13 / MSVC 2022 (Windows), GCC 11+ / Clang 14+ (Linux) |
| Node.js | 18+ (sequence planner and JS tests) |
| Python | 3.10+ with Shapely 2.1+ and NumPy (sequence planner import step) |

Install Qt with the [Qt Online Installer](https://www.qt.io/download-qt-installer-oss) and select,
for your kit: **Qt Quick 3D**, **Qt Serial Port** and **Qt Shader Tools** (plus **Android** if needed).

### Quick setup (CAD import runtime)

One script installs Python, the Python packages and Node.js, and initializes the submodule:

```powershell
# Windows
powershell -ExecutionPolicy Bypass -File setup.ps1
```

```sh
# Linux / macOS
./setup.sh
```

On Windows it uses `winget` when Python or Node.js are missing and sets `UNFOLD_PYTHON` so the app
always uses the interpreter that has Shapely. FreeCAD is not required.

### Sequence planner (submodule)

Automatic bend sequencing on CAD import uses the
[sequence-planner](https://github.com/BendCNC/sequence-planner) submodule. If you cloned without
`--recurse-submodules`, run:

```sh
git submodule update --init
pip install shapely numpy networkx
```

The app finds it in the source checkout automatically. For an installed copy, place a
`sequence-planner/` folder next to the executable, or set `BENDCNC_UNFOLD_DIR`. Without the
planner, everything else works; you can still sequence bends manually.

---

## Building

### Windows (MinGW)

```powershell
git clone --recurse-submodules https://github.com/BendCNC/BendCNC.git
cd BendCNC
$env:Path = "C:\Qt\Tools\mingw1310_64\bin;C:\Qt\Tools\Ninja;C:\Qt\Tools\CMake_64\bin;$env:Path"
cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_PREFIX_PATH=C:/Qt/6.11.2/mingw_64
cmake --build build --target prototype
C:\Qt\6.11.2\mingw_64\bin\windeployqt.exe --qmldir qml build\prototype.exe   # copy Qt DLLs next to the exe
.\build\prototype.exe
```

Adjust the Qt version and kit paths to your installation.
You can also open `CMakeLists.txt` directly in **Qt Creator** or VS Code (CMake Tools).

### Linux (desktop)

```sh
sudo apt install build-essential ninja-build cmake libgl1-mesa-dev   # Debian/Ubuntu
git clone --recurse-submodules https://github.com/BendCNC/BendCNC.git
cd BendCNC
cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_PREFIX_PATH=$HOME/Qt/6.11.2/gcc_64
cmake --build build --target prototype
./build/prototype
```

Serial access needs your user in the `dialout` group: `sudo usermod -aG dialout $USER`.

### ARM64 panel (Orange Pi / Raspberry Pi class boards)

Either build natively on the board with Qt 6.8+ for `linux-aarch64` (same commands as Linux), or
cross-compile from a PC with a Qt for aarch64 sysroot:

```sh
cmake -S . -B build-arm64 -G Ninja -DCMAKE_BUILD_TYPE=Release \
      -DCMAKE_TOOLCHAIN_FILE=<your-aarch64-toolchain>.cmake \
      -DQT_HOST_PATH=$HOME/Qt/6.11.2/gcc_64 \
      -DCMAKE_PREFIX_PATH=<sysroot>/opt/Qt/6.11.2
cmake --build build-arm64 --target prototype
```

A Docker-based cross build is also provided (Linux/WSL2 with Docker), see
[Release and deployment](#release-and-deployment).

On a kiosk panel without a desktop, run with `-platform eglfs` (or `linuxfb`), for example
`QT_QPA_PLATFORM=eglfs ./prototype`.

### Android

Install the Qt *Android arm64-v8a* kit, Android SDK/NDK (via Qt Creator → Preferences → Devices →
Android), then:

```sh
<Qt>/6.11.2/android_arm64_v8a/bin/qt-cmake -S . -B build-android -G Ninja -DCMAKE_BUILD_TYPE=Release \
      -DANDROID_SDK_ROOT=<sdk> -DANDROID_NDK_ROOT=<ndk>
cmake --build build-android --target apk
```

USB serial on Android uses `src/AndroidUsbSerialPort.cpp`. An optional custom Android package
directory (manifest, icons) can be passed with `-DBENDCNC_ANDROID_PACKAGE_DIR=<dir>`.

### Build options

| Option | Default | Meaning |
|---|---|---|
| `BENDCNC_LICENSING` | `OFF` | Enables the license client. Requires `BENDCNC_LICENSE_SERVER` and `BENDCNC_LICENSE_PUBKEY` (Ed25519, base64) and OpenSSL. Leave OFF for normal builds — no server or keys are part of this repository. |
| `BENDCNC_REQUIRE_CANVAS_PAINTER` | `OFF` | Fail configuration if the Qt CanvasPainter module is missing (otherwise it is used when available). |

---

## Running

- Without a controller connected the app starts in **simulation**; all screens work.
- To connect to a press, plug in the controller's USB cable and choose the serial port in
  **Settings**. The firmware uses 115200 baud.
- User data (programs, tools, settings) is stored in the platform's application-data folder.
  The app starts with empty tool, material and program catalogs; add your punches, dies and
  materials in **Tools** / **Settings**.

## Configuration

### Environment variables

| Variable | Purpose |
|---|---|
| `BENDCNC_UNFOLD_DIR` | Override the sequence-planner folder |
| `UNFOLD_PYTHON` | Python interpreter used by the planner |
| `BENDCNC_UNFOLD_BUDGET_MS` | Time budget for the planner |
| `BENDCNC_FIRMWARE_CATALOG_DIR`, `BENDCNC_FIRMWARE_UPDATES` | Location / enablement of firmware update images |
| `BENDCNC_QT_HOME` | Override the data directory |

In-app settings (units, speeds, safety, serial port, display sleep, Wi-Fi, tool-change options)
are edited in the **Settings** screen.

---

## Tests

```sh
cmake --build build                         # builds the app and all test executables
ctest --test-dir build --output-on-failure
```

QML tests use Qt Quick Test (`tests/tst_*.qml`, runner `tests/qmltest_main.cpp`); C++ tests use
Qt Test. A feature regression guard (`cmake/FeatureGuard.cmake` + `tools/feature-guard.txt`) runs on
every build and fails if a required feature marker disappears from the sources.

---

## Release and deployment

The Orange Pi 3B kiosk image and the ARM64 app bundle are built with the scripts in `deploy/`
(Linux/WSL2 with Docker). See [deploy/README.md](deploy/README.md) for the full procedure,
first-boot credentials and the read-only root filesystem layout. In short:

```bash
bash deploy/arm64/build-arm64.sh out-arm64                       # ARM64 app bundle (cross build in Docker)
LICENSING=OFF bash deploy/arm64/build-arm64.sh out-arm64         # unlicensed build
bash deploy/kiosk-image/build-image.sh bendcnc-base.img out-arm64/bendcnc-qt-arm64.tar out
```

The panel image ships the BendCNC press firmware (`deploy/firmware/bendcnc-v1.3.bin`, built from
machine-firmware env `v53_smooth_level`) plus the original factory firmware v1.1 for rollback.

## Versioning

Releases use calendar versions **`YY.MM.DD.N`**: `26.11.30.1` is the first release published on
2026-11-30, and `N` increments for each additional release published the same day. The app version
is the CMake `project(... VERSION ...)` in `CMakeLists.txt` (currently **26.11.30.1**) and is shown
in the dashboard / About screen. The matching machine firmware is published as `26.11.30.1`; it
still answers the protocol identity `[BENDCNC v1.3]`. Releases before this scheme used `1.0.x`
(e.g. the `1.0.61` back-gauge units change above).

---

## Troubleshooting / FAQ

- **The app shows simulation although the press is connected.** Choose the correct serial port in
  **Settings** (115200 baud). On Linux add your user to `dialout` and log in again.
- **CAD import does not plan a sequence.** Initialize the submodule (`git submodule update --init`),
  run `setup.ps1` / `setup.sh`, or set `BENDCNC_UNFOLD_DIR` and `UNFOLD_PYTHON` to a planner folder
  and a Python with Shapely.
- **`prototype.exe` does not start on Windows (missing DLLs).** Run `windeployqt --qmldir qml`
  on the executable, as shown in [Windows (MinGW)](#windows-mingw).
- **Build fails with a feature-guard error.** A required feature marker listed in
  `tools/feature-guard.txt` disappeared from the sources; restore the feature or update the guard
  deliberately.
- **Kiosk panel shows nothing.** Run with `QT_QPA_PLATFORM=eglfs` (or `linuxfb`).

## Contributing

Issues and pull requests are welcome. Please run `ctest` before submitting and describe how
machine-facing changes were tested.

## License

Copyright (C) 2026 BendCNC — <support@bendcnc.com>

This program is free software: you can redistribute it and/or modify it under the terms of the
GNU General Public License as published by the Free Software Foundation, either version 3 of the
License, or (at your option) any later version. See [LICENSE](LICENSE).

Bundled fonts (Fira Sans, Noto) are licensed under the SIL Open Font License.

- Tool change: `Tool Change: Seat Tonnage` setting (1.0-5.0 T, persisted `toolChangeSeatTonnage`) sets the RUN tool-change SEAT target; Equal Tonnage Seat applies to RUN tool change and standalone SEAT.

- 2026-12-02: v10 ColumnRightView restored from the designer source v7-gemini-precision (STATUS header, BEND/JOG SPEED colored EDIT cards, colored RETRACT/ADVANCE/HOMED/STOP). Keeps the backend inch bgUnit fix. Previous version in _archive/ColumnRightView.pre-status-restore-20261202.qml.
