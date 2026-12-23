#!/bin/bash
# Build and sign system-update.tar (docs/system-update.md).
#   SYSTEM_UPDATE_KEY=/path/key.pem bash make-system-update.sh   build + sign
#   bash make-system-update.sh --check                           committed package is current and signed
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
DEPLOY=$(cd "$HERE/.." && pwd)
OVERLAY=$DEPLOY/kiosk-image/rootfs-overlay
TAR=$HERE/system-update.tar
WORK=$(mktemp -d); trap 'rm -rf "$WORK"' EXIT
mkdir -p "$WORK/pkg/files"

add() { # source mode installed-path
    # Nothing here may stop the board from booting (kernel, /boot, fstab, partitions).
    case $3 in
        usr/local/sbin/*|etc/systemd/system/*|etc/udev/rules.d/*|etc/sudoers.d/*|etc/polkit-1/rules.d/*|etc/bendcnc/system-version) ;;
        *) echo "path not allowed in a system package: $3" >&2; exit 1 ;;
    esac
    mkdir -p "$WORK/pkg/files/$(dirname "$3")"
    tr -d '\r' < "$1" > "$WORK/pkg/files/$3"
    echo "$2 $3" >> "$WORK/pkg/files.list"
}
# The flasher goes first: it is what retries an interrupted update.
add "$DEPLOY/arm64/bendcnc-flash-firmware" 0755 usr/local/sbin/bendcnc-flash-firmware
add "$DEPLOY/arm64/bendcnc-app-update"     0755 usr/local/sbin/bendcnc-app-update
add "$DEPLOY/arm64/deploy-kiosk-bundle.sh" 0755 usr/local/sbin/bendcnc-deploy-kiosk
for f in usr/local/sbin/bendcnc-usb-mount etc/systemd/system/bendcnc-usb-mount@.service etc/udev/rules.d/99-bendcnc-usb-mount.rules; do
    mode=0644; [[ $f != usr/local/sbin/* ]] || mode=0755
    add "$OVERLAY/$f" "$mode" "$f"
done
# The version stamp must stay last: it marks a complete installation.
add "$OVERLAY/etc/bendcnc/system-version" 0644 etc/bendcnc/system-version
tr -d '\r' < "$HERE/install.sh" > "$WORK/pkg/install.sh"
bash -n "$WORK/pkg/install.sh"

find "$WORK/pkg" -type d -exec chmod 0755 {} +
find "$WORK/pkg" -type f -exec chmod 0644 {} +
tar --sort=name --mtime=@0 --owner=0 --group=0 --numeric-owner --format=ustar \
    -cf "$WORK/system-update.tar" -C "$WORK/pkg" files files.list install.sh

if [[ ${1:-} == --check ]]; then
    cmp "$WORK/system-update.tar" "$TAR" || {
        echo "system-update.tar is out of date: raise etc/bendcnc/system-version and rebuild it" >&2; exit 1; }
else
    openssl pkeyutl -sign -inkey "${SYSTEM_UPDATE_KEY:?signing key}" -rawin \
        -in "$WORK/system-update.tar" -out "$WORK/sig"
    cp "$WORK/system-update.tar" "$TAR"
    cp "$WORK/sig" "$TAR.sig"
fi

# Verify with the public key that the presses use.
sed -n '/^-----BEGIN PUBLIC KEY-----$/,/^-----END PUBLIC KEY-----$/p' \
    "$WORK/pkg/files/usr/local/sbin/bendcnc-flash-firmware" > "$WORK/pub.pem"
openssl pkeyutl -verify -pubin -inkey "$WORK/pub.pem" -rawin -in "$TAR" -sigfile "$TAR.sig"
echo "system $(tr -d '\r\n' < "$OVERLAY/etc/bendcnc/system-version") sha256 $(sha256sum "$TAR" | cut -d' ' -f1)"
