#!/bin/bash
# Add automatic USB drive mounting to a press installed before the SD image had it.
# Shipped in the app bundle; run once on the press:
#   sudo bash /data/bendcnc-qt/system-helpers/install-usb-mount.sh
set -euo pipefail
(( EUID == 0 )) || { echo "Run with sudo." >&2; exit 77; }
SRC=$(cd "$(dirname "$0")" && pwd)/usb-mount
HELPER=usr/local/sbin/bendcnc-usb-mount
UNIT=etc/systemd/system/bendcnc-usb-mount@.service
RULE=etc/udev/rules.d/99-bendcnc-usb-mount.rules
for f in "$HELPER" "$UNIT" "$RULE"; do
    [[ -s "$SRC/$f" ]] || { echo "Missing $SRC/$f" >&2; exit 66; }
done
bash -n "$SRC/$HELPER"

# / is a tmpfs overlay: write the read-only layer below it first, so the files
# survive a reboot. Plain cat: that layer has no /dev inside the chroot.
if [[ -d /media/root-ro ]] && mountpoint -q /media/root-ro; then
    for f in "$HELPER" "$UNIT" "$RULE"; do
        mode=0644; [[ "$f" != "$HELPER" ]] || mode=0755
        overlayroot-chroot sh -c "cat > '/$f.new' && chmod $mode '/$f.new' && mv -f '/$f.new' '/$f'" < "$SRC/$f"
        cmp "$SRC/$f" "/media/root-ro/$f"
    done
    sync
fi
install -o root -g root -m 0755 "$SRC/$HELPER" "/$HELPER"
install -o root -g root -m 0644 "$SRC/$UNIT" "/$UNIT"
install -o root -g root -m 0644 "$SRC/$RULE" "/$RULE"

systemctl daemon-reload
udevadm control --reload
# Drives that are already plugged in.
udevadm trigger --action=add --subsystem-match=block
echo "USB-MOUNT-INSTALLED"
