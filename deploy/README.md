# BendCNC SD image (Orange Pi 3B)

Builds the kiosk image: BendCNC Qt app connected to the BendCNC license server
(license.bendcnc.com; register the machine once with an email, access
terms are set by the server), the BendCNC press firmware v1.3 (`firmware/bendcnc-v1.3.bin`,
built from BendCNC/machine-firmware env `v53_smooth_level`, build 26.12.3.16, SHA-256 `6418d282...79962d5`, banner
`[BENDCNC v1.3]`) plus the original factory firmware v1.1 for rollback.
Settings shows the installed firmware build (YY.MM.DD.N) only after the app flashes it; a fresh\nSD card has no flash record, so the controller's protocol version shows as `1.3 (build ?)` and\nthe current remote firmware is offered until it is installed from the app,
Channel Bracket demo program, and the 3D sequence planner (`sequence-planner/` in the app
bundle with Node 22 arm64 and shapely/numpy/networkx for Python 3.10). Requires Linux/WSL2 with Docker. For an unlicensed build run
`LICENSING=OFF bash deploy/arm64/build-arm64.sh` (or set your own
`LICENSE_SERVER` / `LICENSE_PUBKEY`).

```bash
# 1. Base Armbian image (Orange Pi 3B, Ubuntu jammy minimal)
bash deploy/kiosk-image/armbian-build.sh            # or download an Armbian img
bash deploy/kiosk-image/prepare-base.sh base.img bendcnc-base.img
bash deploy/kiosk-image/verify-base.sh bendcnc-base.img
# 2. ARM64 app bundle (cross build in Docker)
bash deploy/arm64/build-arm64.sh out-arm64
# 3. Final image
bash deploy/kiosk-image/build-image.sh bendcnc-base.img out-arm64/bendcnc-qt-arm64.tar out
# 4. Read-only verification
docker run --rm --privileged -v /dev:/dev -v "$PWD":/w ubuntu:22.04 \
  bash /w/deploy/kiosk-image/verify-image.sh /w/out/BendCNC-OrangePi3B.img
```

Flash `BendCNC-OrangePi3B.img` with balenaEtcher or `dd`.

First boot: hostname `bendcnc` (`bendcnc.local` via mDNS), SSH enabled,
user `cnc` / password `1234` (`ssh cnc@bendcnc.local`; append your public key to
`~/.ssh/authorized_keys` for key login).
Root is locked. SSH host keys are generated on first boot; `/data` grows to fill the SD.
The root filesystem is read-only (overlayroot tmpfs); persistent state lives in `/data`.

## USB drives

The image mounts FAT32, exFAT and NTFS drives on `/media/usb-<device>`, writable by `cnc`, so the app
can import Java backups from USB and export its own. The parts are the udev rule
`99-bendcnc-usb-mount.rules`, `bendcnc-usb-mount@.service` and `/usr/local/sbin/bendcnc-usb-mount`.
The SD card, the eMMC and a USB disk the system runs from are never touched. ext4 is not mounted.

First published image with USB mounting: `26.12.23.2` (sha256 `4f2b0a33...be52`).

App updates install system files too (see `docs/system-update.md`). If that did not work, update the
app first and then run once (it asks for the `cnc` password and survives reboots):

```bash
ssh -t cnc@bendcnc.local sudo bash /data/bendcnc-qt/system-helpers/install-usb-mount.sh
```
