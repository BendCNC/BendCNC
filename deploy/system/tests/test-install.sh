#!/bin/bash
# Isolated test of the system package. Run in a throwaway container only:
#   docker run --rm --privileged -v "$PWD/deploy/system":/s:ro ubuntu:22.04 bash /s/tests/test-install.sh
set -uo pipefail
[[ -f /.dockerenv ]] || { echo "container only" >&2; exit 64; }
command -v openssl >/dev/null || { apt-get update -qq && apt-get install -y -qq openssl >/dev/null 2>&1; }
L=/media/root-ro; S=/data/bendcnc-system; H=/data/bendcnc-qt/system-helpers
FL=usr/local/sbin/bendcnc-flash-firmware; ST=etc/bendcnc/system-version
fail=0
ok() { if eval "$2"; then echo "PASS $1"; else echo "FAIL $1"; fail=1; fi; }
for c in systemctl udevadm; do printf '#!/bin/sh\nexit 0\n' > /usr/bin/$c; chmod 755 /usr/bin/$c; done
mkdir -p $L /data /run/lock /pkg; tar -xf /s/system-update.tar -C /pkg

reset() { # size
    umount $L 2>/dev/null; rm -rf /data/* /etc/bendcnc /usr/local/sbin/bendcnc-* /pkg2
    truncate -s "$1" /lower.img; mkfs.ext4 -qF /lower.img
    mount -o loop /lower.img $L; mkdir -p $L/usr/local/sbin $L/etc
    echo '#old flasher' > $L/$FL; echo '#old update' > $L/usr/local/sbin/bendcnc-app-update
    chmod 755 $L/usr/local/sbin/*; cp $L/usr/local/sbin/* /usr/local/sbin/
    sync; mount -o remount,ro $L; cp -r /pkg /pkg2
}
is_ro() { grep -q "^/dev/[^ ]* $L ext4 ro" /proc/mounts; }
original() { [[ $(cat $L/$FL) == '#old flasher' && ! -e $L/$ST && ! -e $L/usr/local/sbin/bendcnc-usb-mount ]] && ! find $L -name '*.new' | grep -q .; }
installed() { while read -r m p; do cmp -s /pkg/files/$p $L/$p && cmp -s /pkg/files/$p /$p && [[ 0$(stat -c %a $L/$p) == $m ]] || return 1; done < /pkg/files.list; }

reset 80M; bash /pkg2/install.sh; rc=$?
ok install           "[[ $rc == 0 ]] && installed && is_ro && grep -q STATE=INSTALLED $S/status"
ok backup-kept       "grep -q 'old flasher' $S/previous/files/$FL && [[ ! -e $S/backup-open ]]"
bash /pkg2/install.sh; ok repeat "[[ $? == 0 ]] && installed && is_ro"
rm /etc/bendcnc/system-version; bash /pkg2/install.sh; ok live-only "installed"

# Like the press: the running system is an overlay that already used the old files.
reset 80M; mkdir -p /rw; mount -t tmpfs t /rw; mkdir /rw/u /rw/w
mount -t overlay o -o lowerdir=$L/usr/local/sbin,upperdir=/rw/u,workdir=/rw/w /usr/local/sbin
cat /usr/local/sbin/bendcnc-* >/dev/null
out=$(bash /pkg2/install.sh 2>&1); rc=$?; echo "$out"
ok overlay-readonly  "[[ $rc == 0 ]] && installed && is_ro && ! grep -q WARNING <<<\"\$out\""
umount /usr/local/sbin; umount /rw

# A file fails half way (its target name is taken by a directory).
reset 80M; mount -o remount,rw $L; mkdir -p $L/etc/udev/rules.d/99-bendcnc-usb-mount.rules.new/x; mount -o remount,ro $L
bash /pkg2/install.sh; rc=$?
ok mid-failure       "[[ $rc != 0 ]] && grep -q STATE=FAILED $S/status && [[ \$(cat $L/$FL) == '#old flasher' && ! -e $L/$ST ]] && is_ro"
ok live-untouched    "grep -q 'old flasher' /$FL"

# Power cut: kill -9 at every file, then run again.
for n in 1 2 3 4 5 6 7; do
    reset 80M
    sed -i "s|^put() {.*|put() { K=\$((\${K:-0}+1)); [[ \$STEP != persistent \|\| \$K != $n ]] \|\| kill -9 \$\$|" /pkg2/install.sh
    bash /pkg2/install.sh >/dev/null 2>&1; rc=$?
    ok cut-$n        "[[ $rc == 137 && -d $S/backup-open ]]"
    umount $L; mount -o loop /lower.img $L; mount -o remount,ro $L
    out=$(bash /pkg/install.sh 2>&1); rc=$?; [[ $rc == 0 ]] || echo "$out"
    ok recover-$n    "[[ $rc == 0 ]] && installed && is_ro && grep -q 'old flasher' $S/previous/files/$FL"
done

reset 16M; bash /pkg2/install.sh; rc=$?
ok disk-full         "[[ $rc != 0 ]] && original && is_ro"
reset 80M; mkdir -p /etc/bendcnc; echo 99 > /$ST; bash /pkg2/install.sh; rc=$?
ok no-downgrade      "[[ $rc == 0 ]] && original"

# Through the flasher: signature.
reset 80M; mkdir -p $H; cp /s/system-update.tar* $H/; F=/pkg/files/$FL
printf x >> $H/system-update.tar; bash $F --system-update; rc=$?
ok bad-signature     "[[ $rc != 0 ]] && original && grep -q STATE=FAILED $S/status"
rm $H/system-update.tar.sig; bash $F --system-update; rc=$?
ok no-signature      "[[ $rc != 0 ]] && original"
cp /s/system-update.tar* $H/; bash $F --system-update; rc=$?
ok signed            "[[ $rc == 0 ]] && installed && is_ro && ! ls /run | grep -q bendcnc-system-update"
umount $L; echo "RESULT fail=$fail"; exit $fail