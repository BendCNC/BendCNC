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

The same helper starts signed system updates (`system-update` request); see
`docs/system-update.md`.

## Delivery

The app bundle ships `system-helpers/bendcnc-flash-firmware`. Since 2026-12-20,
`bendcnc-deploy-kiosk` installs it (root, after the sha256-verified bundle has
started) when it passes `bash -n`, has no CR and is a Press flasher; otherwise
the installed helper is kept. This only works on images that already have the
new `bendcnc-deploy-kiosk` (SD images built from 2026-12-20). Older machines
need the new SD image or a one-time install:

First image with the fix: `26.12.20.1` (R2 `images/bendcnc-orangepi3b-26.12.20.1.img.xz`,
sha256 `7ffb270b…638c`). Website download = license server: upload to R2 bucket
`bendcnc-releases`, then `flyctl secrets set -a bendcnc-license IMAGE_KEY/IMAGE_SHA256/
IMAGE_SIZE/IMAGE_VERSION/IMAGE_DATE` (check `/downloads.json`).

```sh
sudo install -m 0755 -o root -g root bendcnc-flash-firmware /usr/local/sbin/bendcnc-flash-firmware
```
