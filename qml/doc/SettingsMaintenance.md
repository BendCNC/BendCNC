# Settings / Maintenance

`qml/views/panels/V8SettingsLeftView.qml`, tab 4.

## Layout

- **Left (3/5): Press Controller Firmware**
  - "Installed now" shows the catalog image whose SHA matches the last applied flash, else the version the board reported at handshake, else "Unknown".
  - Remote firmware is auto-downloaded (never auto-flashed); CHECK ONLINE forces a check.
  - Cards side by side: ORIGINAL first, then newest. Catalog titles STABLE/CURRENT display as MAIN. The card shows the release version (`version`), falling back to the protocol banner only when missing.
  - Status box explains why INSTALL is disabled. The block reason is sampled every 1 s and changes only after two equal samples (no blinking from telemetry noise).
  - INSTALL → YES, INSTALL (10 s timeout) / CANCEL.
- **Right (2/5): App updates, backup & recovery**
  - App update channel MAIN (`stable`) / BETA, USB package, Fusion pairing, database backup, compact factory reset.

## Flash gate

`MachineFirmwareBackend::machineBlockReason()` allows IDLE, STARTUP_HOMING_REQUIRED (homing not needed) and HYDRAULIC_SHUTDOWN; the state is normalized (spaces → `_`). Ram must be still, pedals released, no run/tool change.
