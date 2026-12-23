#!/bin/bash
# Installer inside the signed system package (docs/system-update.md). Runs as root from
# bendcnc-flash-firmware, which has already verified the package signature.
#
# The persistent root is updated as one transaction: the originals are copied to
# /data first, and an interrupted run is undone by the next one. The running
# system (tmpfs overlay) is only touched once the persistent copy is complete.
set -Eeuo pipefail
PKG=$(cd "$(dirname "$0")" && pwd)
STATE=/data/bendcnc-system
OPEN=$STATE/backup-open          # exists only while a transaction is unfinished
LOWER=/media/root-ro
STAMP=etc/bendcnc/system-version
NEW=$(<"$PKG/files/$STAMP")
[[ $NEW =~ ^[0-9]+$ ]]

PERSIST=""                       # empty: / itself is persistent (no overlayroot)
if mountpoint -q "$LOWER"; then PERSIST=$LOWER; fi

status() {
    printf 'STATE=%s\nVERSION=%s\nMESSAGE=%s\nUPDATED_UTC=%s\n' "$1" "$NEW" "$2" "$(date -u +%FT%TZ)" > "$STATE/status.new"
    chmod 0644 "$STATE/status.new"
    mv -f "$STATE/status.new" "$STATE/status"
    echo "SYSTEM-UPDATE $1 version=$NEW $2"
}

version_in() {
    local v=0
    [[ ! -f "$1/$STAMP" ]] || v=$(tr -d '\r\n' < "$1/$STAMP")
    [[ $v =~ ^[0-9]+$ ]] || v=0
    echo "$v"
}

put() { # source root path mode
    # Replacing an identical file would only leave a deleted copy in use.
    if cmp -s "$1" "$2/$3" && [[ $(stat -c %a "$2/$3") == "${4#0}" ]]; then return 0; fi
    mkdir -p "$(dirname "$2/$3")"
    install -o root -g root -m "$4" "$1" "$2/$3.new"
    cmp "$1" "$2/$3.new"
    mv -f "$2/$3.new" "$2/$3"
}

writable() { [[ -z $PERSIST ]] || mount -o remount,rw "$PERSIST"; }
readonly_again() { # [quiet]
    [[ -n $PERSIST ]] || return 0
    if mount -o remount,ro "$PERSIST" 2>/dev/null; then return 0; fi
    # The overlay keeps the replaced files in its cache, which blocks the remount.
    sync
    echo 2 > /proc/sys/vm/drop_caches || true
    if mount -o remount,ro "$PERSIST" 2>/dev/null; then return 0; fi
    [[ ${1:-} == quiet ]] || echo "WARNING: $PERSIST stays writable until the next restart" >&2
}

restore() { # put the originals back and close the transaction
    local mode path
    while read -r mode path; do
        rm -f "$PERSIST/$path.new"
        if [[ -e "$OPEN/files/$path" ]]; then
            put "$OPEN/files/$path" "$PERSIST" "$path" "$(stat -c %a "$OPEN/files/$path")"
        else
            rm -f "$PERSIST/$path"
        fi
    done < "$OPEN/files.list"
    sync -f "$PERSIST/etc"
    rm -rf "$OPEN"
}

STEP=check
on_failure() {
    trap - ERR INT TERM HUP
    set +e
    if [[ $STEP == persistent && -d $OPEN ]]; then
        # Not inside `if`: bash would ignore set -e there.
        (set -e; restore)
        if (( $? == 0 )); then
            status FAILED "Previous system files restored"
        else
            status FAILED "Restore incomplete; it will be retried"
        fi
    elif [[ $STEP == live ]]; then
        status FAILED "Installed; restart the press to finish"
    else
        status FAILED "Nothing was changed"
    fi
    readonly_again
    exit 1
}
mkdir -p "$STATE"
trap on_failure ERR INT TERM HUP

if [[ -d $OPEN ]]; then
    echo "Undoing an interrupted system update"
    STEP=persistent
    writable
    restore
    readonly_again
    STEP=check
fi

if (( $(version_in "$PERSIST") > NEW || $(version_in "") > NEW )); then
    echo "A newer system version is already installed"
    exit 0
fi

while read -r mode path; do
    [[ -s "$PKG/files/$path" ]]
    case $path in
        usr/local/sbin/*)  bash -n "$PKG/files/$path" ;;
        etc/sudoers.d/*)   visudo -cqf "$PKG/files/$path" ;;
    esac
done < "$PKG/files.list"

if (( $(version_in "$PERSIST") < NEW )); then
    status INSTALLING "Installing system files"
    (( $(df --output=avail -k "$PERSIST/etc" | tail -n 1) > 20480 ))

    rm -rf "$OPEN.tmp"
    mkdir -p "$OPEN.tmp/files"
    cp "$PKG/files.list" "$OPEN.tmp/files.list"
    while read -r mode path; do
        [[ -e "$PERSIST/$path" ]] || continue
        mkdir -p "$OPEN.tmp/files/$(dirname "$path")"
        cp -a "$PERSIST/$path" "$OPEN.tmp/files/$path"
    done < "$PKG/files.list"
    sync -f "$STATE"
    mv "$OPEN.tmp" "$OPEN"
    sync -f "$STATE"

    STEP=persistent
    writable
    # The version stamp is the last entry of files.list.
    while read -r mode path; do
        put "$PKG/files/$path" "$PERSIST" "$path" "$mode"
    done < "$PKG/files.list"
    sync -f "$PERSIST/etc"
    while read -r mode path; do
        cmp "$PKG/files/$path" "$PERSIST/$path"
    done < "$PKG/files.list"
    rm -rf "$STATE/previous"
    mv "$OPEN" "$STATE/previous"
    sync -f "$STATE"
    readonly_again quiet
fi

STEP=live
if [[ -n $PERSIST ]]; then
    while read -r mode path; do
        put "$PKG/files/$path" "" "$path" "$mode"
    done < "$PKG/files.list"
fi
# Again: the running system may have been using the replaced files until now.
readonly_again
systemctl daemon-reload
udevadm control --reload
# Drives that are already plugged in.
udevadm trigger --action=add --subsystem-match=block
status INSTALLED "System $NEW installed"
