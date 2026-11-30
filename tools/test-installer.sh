#!/bin/bash
# Dry run of the installer backend on a throwaway disk image (loop device) — never a real disk.
#   sudo bash tools/test-installer.sh uefi-alongside   fake Windows laptop (ESP + NTFS), shrink NTFS, install next to it
#   sudo bash tools/test-installer.sh bios-erase       empty disk, legacy BIOS, erase and install
# Leaves the image at /root/mos-test/<scenario>.img so it can be booted with QEMU.
set -euo pipefail
SCEN="${1:?scenario}"
SRC="$(cd "$(dirname "$0")/.." && pwd)"
BACKEND="$SRC/config/includes.chroot/usr/lib/material-installer/backend.py"
SQ=/root/mos-test/filesystem.squashfs      # copy of a built image (rebuilds delete binary/)
THEME=/root/mos-test/live-theme
D=/root/mos-test
mkdir -p "$D"
IMG="$D/$SCEN.img"
LOG="$SRC/logs/installer-$SCEN.log"
[ -f "$SQ" ] || { echo "no squashfs at $SQ (build the ISO first)"; exit 1; }

cleanup() {
  umount -R /root/mos-target 2>/dev/null || umount -R -l /root/mos-target 2>/dev/null || true
  for m in $(findmnt -rn -o TARGET | grep "^$D/mnt" | sort -r); do umount "$m" || true; done
  [ -n "${LOOP:-}" ] && losetup -d "$LOOP" 2>/dev/null || true
}
trap cleanup EXIT

rm -f "$IMG"; truncate -s 40G "$IMG"
LOOP="$(losetup -fP --show "$IMG")"
echo "test disk: $LOOP ($IMG)"

case "$SCEN" in
  uefi-alongside)
    FW=uefi
    # a disk laid out like a Windows laptop: ESP, MSR, NTFS C: filling the rest
    sfdisk "$LOOP" >/dev/null <<EOF
label: gpt
start=2048, size=532480, type=C12A7328-F81F-11D2-BA4B-00A0C93EC93B, name="EFI system partition"
size=32768, type=E3C9E316-0B5C-4DB8-817D-F92DF00215AE, name="Microsoft reserved partition"
type=EBD0A0A2-B9E5-4433-87C0-68B6B72699C7, name="Basic data partition"
EOF
    partx -u "$LOOP"; udevadm settle
    mkfs.vfat -F 32 -n SYSTEM "${LOOP}p1" >/dev/null
    mkntfs -f -Q -L Windows "${LOOP}p3" >/dev/null
    mkdir -p "$D/mnt/esp" "$D/mnt/c"
    mount "${LOOP}p1" "$D/mnt/esp"; mkdir -p "$D/mnt/esp/EFI/Microsoft/Boot"
    echo "not really windows" > "$D/mnt/esp/EFI/Microsoft/Boot/bootmgfw.efi"; umount "$D/mnt/esp"
    mount -t ntfs-3g "${LOOP}p3" "$D/mnt/c"; mkdir -p "$D/mnt/c/Users/Test/Documents"
    head -c 300M /dev/urandom > "$D/mnt/c/Users/Test/Documents/important.bin"
    sha256sum "$D/mnt/c/Users/Test/Documents/important.bin" | cut -d' ' -f1 > "$D/important.sha"
    umount "$D/mnt/c"
    ;;
  bios-erase)
    FW=bios
    ;;
  *) echo "unknown scenario"; exit 1 ;;
esac

export MOS_FIRMWARE=$FW MOS_ONLY_DISK=$LOOP MOS_SQUASHFS=$SQ MOS_TARGET=/root/mos-target MOS_NO_EFIVARS=1 MOS_GRUB_THEME=$THEME

echo "== probe"
python3 "$BACKEND" probe > "$D/probe.json"
python3 - "$D/probe.json" <<'EOF'
import json, sys
p = json.load(open(sys.argv[1]))
d = p["disks"][0]
print("firmware", p["firmware"], "| disk", d["path"], d["size"] // 2**30, "GiB", d["label"], "| systems", d["systems"])
for x in d["partitions"]:
    print("  ", x["path"], x["size"] // 2**20, "MiB", x["fstype"], "esp" if x["esp"] else "", x.get("shrink") or x.get("shrinkBlocked") or "")
print("   free:", [(g["start"] // 2**20, g["size"] // 2**20) for g in d["free"]])
EOF

python3 - "$D/probe.json" "$SCEN" "$LOOP" > "$D/plan.json" <<'EOF'
import json, sys
p = json.load(open(sys.argv[1])); scen, loop = sys.argv[2], sys.argv[3]
plan = {"disk": loop, "timezone": "Africa/Cairo", "locale": "en_US.UTF-8",
        "user": {"fullName": "Test User", "username": "tester", "password": "material123",
                 "hostname": "mos-test", "autologin": False}}
if scen == "uefi-alongside":
    c = next(x for x in p["disks"][0]["partitions"] if x.get("shrink"))
    plan.update(mode="alongside", shrink={"partition": c["path"], "newSize": c["size"] - 22 * 2**30})
else:
    plan.update(mode="erase")
print(json.dumps(plan))
EOF
echo "== plan: $(sed 's/"password": "[^"]*"/"password": "***"/' "$D/plan.json")"

echo "== install"
start=$(date +%s)
set +e
python3 "$BACKEND" install < "$D/plan.json" > "$D/install.jsonl"
rc=$?
set -e
python3 - "$D/install.jsonl" "$LOG" <<'EOF'
import json, sys
logf = open(sys.argv[2], "w")
for line in open(sys.argv[1]):
    m = json.loads(line)
    if "log" in m: logf.write(m["log"] + "\n")
    if "step" in m and not m["step"].startswith("Copying"): print(f"   {m['progress']:3d}%  {m['step']}")
    if "error" in m: print("   ERROR:", m["error"]); print(m.get("detail", "")[-2500:])
    if m.get("done"): print("   DONE")
EOF
echo "== backend exit $rc after $(( $(date +%s) - start )) s (full log: logs/installer-$SCEN.log)"
[ $rc = 0 ] || exit 1

echo "== checks"
partx -u "$LOOP"; udevadm settle; sleep 1
sfdisk -l "$LOOP" | sed -n '/^Device/,$p'
ROOT="$(lsblk -lnpo PATH,LABEL "$LOOP" | awk '$2=="MaterialOS"{print $1}')"
mkdir -p "$D/mnt/root"; mount -o ro "$ROOT" "$D/mnt/root"
echo "-- fstab:"; grep UUID "$D/mnt/root/etc/fstab"
echo "-- user:"; grep '^tester:' "$D/mnt/root/etc/passwd"; grep '^sudo:' "$D/mnt/root/etc/group"
echo "-- hostname: $(cat "$D/mnt/root/etc/hostname")  tz: $(readlink "$D/mnt/root/etc/localtime")"
echo "-- live bits left: $(chroot "$D/mnt/root" dpkg -l live-boot live-config python3-pyside6.qtcore 2>/dev/null | grep -c '^ii') (want 0)"
echo "-- installer left: $(ls "$D/mnt/root/usr/lib/material-installer" 2>/dev/null | wc -l) files (want 0)"
echo "-- kernel/initrd:"; ls "$D/mnt/root/boot" | grep -E 'vmlinuz|initrd'
echo "-- grub menu entries:"; grep -E "^menuentry|^submenu" "$D/mnt/root/boot/grub/grub.cfg" | cut -c1-90
grep -q "theme" "$D/mnt/root/boot/grub/grub.cfg" && echo "-- grub theme: set"
umount "$D/mnt/root"
if [ "$SCEN" = uefi-alongside ]; then
  mount -o ro "${LOOP}p1" "$D/mnt/esp"; echo "-- ESP:"; (cd "$D/mnt/esp" && find EFI -type f | sort); umount "$D/mnt/esp"
  mount -t ntfs-3g -o ro "${LOOP}p3" "$D/mnt/c"
  if [ "$(sha256sum "$D/mnt/c/Users/Test/Documents/important.bin" | cut -d' ' -f1)" = "$(cat "$D/important.sha")" ]; then
    echo "-- Windows file after shrink: INTACT"
  else
    echo "-- Windows file after shrink: CHANGED!"; exit 1
  fi
  umount "$D/mnt/c"
fi
echo "== TEST PASSED: $SCEN"
