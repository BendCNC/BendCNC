# Press firmware installer (`bendcnc-flash-firmware`)

Root helper installed at `/usr/local/sbin/bendcnc-flash-firmware` (source:
`deploy/arm64/bendcnc-flash-firmware`). The app calls it from Machine →
Firmware.

## Which board gets flashed

- Only the Press controller: the single `/dev/ttyACM*` with USB ID `2341:0069`
  (Arduino Uno R4), the same role `SerialDeviceDiscovery` assigns.
- Exactly one such port must exist, otherwise preflight fails.
- Before entering DFU, the board must answer `<?>` with `[LS-BEND v` or
  `[BENDCNC v`. Otherwise the flash is refused.
- The back gauge (Uno R3 `2341:0043` / `16D0:0EFB`) never matches and is never
  touched. DFU stays bound to the Press USB physical path.
- No per-board serial is pinned (removed 2026-12: it made every customer
  machine fail with "found 0"). Licensing/authorization stays in the app
  (Orange Pi registration), not in the helper.
- Preflight reports the detected `PRESS_SERIAL_SHORT`.

## Delivery

App updates (`bendcnc-app-update` → `bendcnc-deploy-kiosk`) only replace
`/data/bendcnc-qt`; they do not refresh this helper. New SD images embed it.
Existing machines need a one-time install:

```sh
sudo install -m 0755 -o root -g root bendcnc-flash-firmware /usr/local/sbin/bendcnc-flash-firmware
```
