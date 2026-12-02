#!/bin/bash
# Installs Material OS with the real installer (whole-disk mode) onto a disk image inside WSL's own disk,
# then turns it into a .vhdx a VM can boot. Never touches a real disk: only the loop device of its own image.
#   sudo bash tools/make-demo-disk.sh            -> /root/mos-demo/material-os.vhdx
set -u
export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
grep -qi microsoft /proc/version || { echo "this only runs inside WSL"; exit 1; }
SRC="$(cd "$(dirname "$0")/.." && pwd)"
B="$SRC/config/includes.chroot/usr/lib/material-installer"
D=/root/mos-demo
SQ=/root/mos-build/binary/live/filesystem.squashfs
[ "$(df --output=fstype /root | tail -1)" = ext4 ] || { echo "/root isn't on WSL's own disk"; exit 1; }
[ -f "$SQ" ] || { echo "build the ISO first"; exit 1; }
mkdir -p "$D/target" "$D/bin"
mountpoint -q "$D/target" && { echo "a previous run is still mounted"; exit 1; }
IMG="$D/disk.img"; LOOP=""
cleanup() { umount -R "$D/target" 2>/dev/null; [ -n "$LOOP" ] && losetup -d "$LOOP" 2>/dev/null; }
trap cleanup EXIT
rm -f "$IMG"; truncate -s 32G "$IMG"
LOOP="$(losetup -fP --show "$IMG")"
case "$LOOP" in /dev/loop[0-9]*) ;; *) echo "REFUSING: $LOOP"; exit 1 ;; esac
[ "$(losetup -n -O BACK-FILE "$LOOP")" = "$IMG" ] || { echo "REFUSING: $LOOP isn't $IMG"; exit 1; }
printf '#!/bin/sh\nexit 0\n' > "$D/bin/os-prober"; chmod 755 "$D/bin/os-prober"

export MOS_FIRMWARE=uefi MOS_ONLY_DISK=$LOOP MOS_SQUASHFS=$SQ MOS_TARGET=$D/target MOS_NO_EFIVARS=1 \
       MOS_GRUB_THEME=/root/mos-build/binary/boot/grub/live-theme PATH="$D/bin:$PATH"
python3 - "$B" "$LOOP" > "$D/out.jsonl" 2> "$D/err.txt" <<'EOF'
import json, sys
sys.path.insert(0, sys.argv[1]); sys.dont_write_bytecode = True
import backend as b
loop = sys.argv[2]
assert loop.startswith("/dev/loop")
b.os_prober = lambda: []
b.GRUB_DEFAULT = b.GRUB_DEFAULT.replace("GRUB_DISABLE_OS_PROBER=false", "GRUB_DISABLE_OS_PROBER=true")
b.MODE = "install"
plan = {"mode": "erase", "disk": loop, "timezone": "Africa/Cairo", "locale": "en_US.UTF-8",
        "user": {"fullName": "Material You", "username": "demo", "password": "material-demo", "hostname": "material-os", "autologin": True}}
try:
    b.install(plan)
except b.Fail as e:
    b.emit({"error": str(e), "detail": e.detail}); b.unmount_all(); sys.exit(1)
EOF
rc=$?
grep -q '"done": true' "$D/out.jsonl" && [ $rc = 0 ] || { echo "INSTALL FAILED (exit $rc)"; tail -3 "$D/out.jsonl"; tail -8 "$D/err.txt"; exit 1; }
echo "installed: $(grep -c . "$D/out.jsonl") progress lines, no error"
sfdisk -l "$LOOP" | tail -4
cleanup; LOOP=""
qemu-img convert -p -O vhdx -o subformat=dynamic "$IMG" "$D/material-os.vhdx" && rm -f "$IMG"
ls -la "$D/material-os.vhdx"; qemu-img info "$D/material-os.vhdx" | grep -E 'format|virtual size|disk size'
