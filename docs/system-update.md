# System updates (without a new SD image)

App updates carry a small signed package with the root-owned files of the press
(helpers, udev rules, systemd units). It has its own version number, separate
from the app version.

Not covered: kernel, boot loader, partitions and Ubuntu packages. Those still
need a new SD image.

## Flow

1. The new app starts and compares `/data/bendcnc-qt/system-helpers/system-version`
   (bundled) with `/etc/bendcnc/system-version` (installed, missing = 0).
2. If the installed one is older, it writes `system-update` to
   `/tmp/bendcnc-firmware.request` and runs `sudo -n bendcnc-flash-firmware --queue`.
   First try 45 s after start, at most 3 requests per app start.
3. The flasher starts the unit `bendcnc-system-update`. It copies the package to a
   root-only folder in `/run`, verifies the Ed25519 signature and runs `install.sh`.
4. `install.sh` backs up the originals, writes the persistent root
   (`/media/root-ro`), and then the running system. No reboot is needed.

Settings shows `System: N`, with `(M pending)` and the error if it failed.

The flasher is used as the entry point because it already has a sudo rule and is
the only root helper that `bendcnc-deploy-kiosk` refreshes from the app bundle.

## Failures

State is kept in `/data/bendcnc-system`:

- `status`: last result.
- `backup-open`: originals of an unfinished update. After a power cut, the next
  run restores them before trying again.
- `previous`: originals replaced by the last successful update.

The version stamp is written last, so a partial update is never reported as installed.

The persistent root is writable only during the update. Replaced files stay cached by
the overlay and block the read-only remount, so `install.sh` drops that cache and
retries. If it still fails, the journal shows a warning and the next restart fixes it.

## Signature

The public key is in `deploy/arm64/bendcnc-flash-firmware`. The private key is
not in the repository. If it is lost, presses carrying this public key cannot
receive system packages until their flasher is replaced with a new key.

The signature covers this package only. `bendcnc-deploy-kiosk` still installs the
bundled flasher after checking just the bundle SHA-256, so it does not protect
against someone who can already replace the app bundle.

## Changing a system file

1. Edit the file and raise the number in
   `deploy/kiosk-image/rootfs-overlay/etc/bendcnc/system-version`.
2. For a new file, add it to the list in `deploy/system/make-system-update.sh`.
3. Build, sign and test:

```bash
SYSTEM_UPDATE_KEY=/path/to/system-update-signing.pem bash deploy/system/make-system-update.sh
docker run --rm --privileged -v "$PWD/deploy/system:/s:ro" ubuntu:22.04 bash /s/tests/test-install.sh
```

`build-arm64.sh` runs `make-system-update.sh --check` before adding the package to
the bundle.

## Older SD images

- From `26.12.20.1`: the app update refreshes the flasher, so no extra step.
- Earlier: their deploy never refreshes the flasher, but it runs the bundled
  `recover-press-usb.sh` as root when the Press USB is not detected. That script
  now installs the flasher, so updating with the Press USB cable unplugged should
  be enough. **Not tested on a real press yet.**
