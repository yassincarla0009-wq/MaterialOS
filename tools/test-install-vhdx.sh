#!/bin/bash
# Runs the real installer backend on a disk-image FILE inside WSL's own .vhdx: a UEFI disk with
# Windows, a data partition and an old Ubuntu whose partition gets replaced by Material OS.
# Never touches a real disk: refuses to run outside WSL, and refuses any target that isn't the loop
# device of its own image. os-prober is replaced by a stand-in, so no other disk is even looked at.
#   sudo bash tools/test-install-vhdx.sh       needs a built ISO
set -u
export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin      # no Windows folders
grep -qi microsoft /proc/version || { echo "this test only runs inside WSL"; exit 1; }
SRC="$(cd "$(dirname "$0")/.." && pwd)"
B="$SRC/config/includes.chroot/usr/lib/material-installer"
D=/root/mos-insttest
SQ=/root/mos-build/binary/live/filesystem.squashfs
[ "$(df --output=fstype /root | tail -1)" = ext4 ] || { echo "/root isn't on WSL's own disk"; exit 1; }
[ -f "$SQ" ] || { echo "build the ISO first"; exit 1; }
mountpoint -q /root/mos-insttest/target && { echo "a previous run is still mounted"; exit 1; }
rm -rf "$D"; mkdir -p "$D"/{target,m,bin}
IMG="$D/disk.img"; LOOP=""
cleanup() {
  umount -R "$D/target" 2>/dev/null; umount "$D/m" 2>/dev/null
  [ -n "$LOOP" ] && losetup -d "$LOOP" 2>/dev/null
}
trap cleanup EXIT
truncate -s 34G "$IMG"
LOOP="$(losetup -fP --show "$IMG")"
guard() { case "$LOOP" in /dev/loop[0-9]*) ;; *) echo "REFUSING: $LOOP"; exit 1 ;; esac
          [ "$(losetup -n -O BACK-FILE "$LOOP")" = "$IMG" ] || { echo "REFUSING: $LOOP isn't $IMG"; exit 1; }; }
guard
printf '#!/bin/sh\nexit 0\n' > "$D/bin/os-prober"; chmod 755 "$D/bin/os-prober"

sfdisk -q "$LOOP" <<'EOF'
label: gpt
start=2048, size=300M, type=C12A7328-F81F-11D2-BA4B-00A0C93EC93B, name="EFI"
size=2G, type=EBD0A0A2-B9E5-4433-87C0-68B6B72699C7, name="Windows"
size=20G, type=0FC63DAF-8483-4772-8E79-3D69D8477DE4, name="old ubuntu"
size=1G, type=0FC63DAF-8483-4772-8E79-3D69D8477DE4, name="my data"
EOF
partx -u "$LOOP"; udevadm settle; sleep 1
mkfs.vfat -F32 -n SYSTEM "${LOOP}p1" >/dev/null; mkntfs -fQ -L Windows "${LOOP}p2" >/dev/null 2>&1
mkfs.ext4 -Fq -L ubuntu "${LOOP}p3"; mkfs.ext4 -Fq -L data "${LOOP}p4"
mount "${LOOP}p1" "$D/m"; mkdir -p "$D"/m/EFI/{Microsoft/Boot,ubuntu,BOOT}
echo win > "$D/m/EFI/Microsoft/Boot/bootmgfw.efi"; echo ubu > "$D/m/EFI/ubuntu/grubx64.efi"; echo fb > "$D/m/EFI/BOOT/BOOTX64.EFI"; umount "$D/m"
mount "${LOOP}p2" "$D/m" -t ntfs-3g; head -c 200M /dev/urandom > "$D/m/windows.bin"; umount "$D/m"
mount "${LOOP}p4" "$D/m"; head -c 200M /dev/urandom > "$D/m/photos.bin"; umount "$D/m"

# a real Ubuntu 22.04 LTS on the partition that gets replaced (downloaded once, signature-checked)
U=/root/mos-ubuntu-jammy.tar
if [ ! -s "$U" ]; then
  rm -rf /root/mos-ubuntu-jammy
  debootstrap --variant=minbase --keyring=/usr/share/keyrings/ubuntu-archive-keyring.gpg jammy /root/mos-ubuntu-jammy \
    http://archive.ubuntu.com/ubuntu > "$D/debootstrap.log" 2>&1 || { tail -3 "$D/debootstrap.log"; echo "couldn't get Ubuntu"; exit 1; }
  tar -C /root/mos-ubuntu-jammy --one-file-system -cf "$U" . && rm -rf /root/mos-ubuntu-jammy
fi
mount "${LOOP}p3" "$D/m"; tar -C "$D/m" -xf "$U"; echo "old user's file" > "$D/m/home/old.txt"
echo "on the disk before: $(. "$D/m/etc/os-release"; echo "$PRETTY_NAME")"; umount "$D/m"

pass=0; fail=0
t() { if eval "$2"; then echo "PASS  $1"; pass=$((pass+1)); else echo "FAIL  $1"; fail=$((fail+1)); fi; }
h() { sha256sum < "$1" | cut -d' ' -f1; }
export MOS_FIRMWARE=uefi MOS_ONLY_DISK=$LOOP MOS_SQUASHFS=$SQ MOS_TARGET=$D/target MOS_NO_EFIVARS=1 \
       MOS_GRUB_THEME=/root/mos-build/binary/boot/grub/live-theme PATH="$D/bin:$PATH"
# the backend, except that it can only ever be given our loop device, and probes no other disk
cat > "$D/run.py" <<EOF
import os, sys, json
sys.path.insert(0, "$B"); sys.dont_write_bytecode = True
import backend as b
plan = json.load(open(sys.argv[1]))
assert plan["disk"] == "$LOOP" and plan["disk"].startswith("/dev/loop")
b.os_prober = lambda: []
b.GRUB_DEFAULT = b.GRUB_DEFAULT.replace("GRUB_DISABLE_OS_PROBER=false", "GRUB_DISABLE_OS_PROBER=true")
b.MODE = "install"
try:
    b.install(plan)
except b.Fail as e:
    b.emit({"error": str(e), "detail": e.detail}); b.unmount_all(); sys.exit(1)
EOF
plan() { python3 - "$LOOP" "$1" "${2:-tester}" <<'EOF'
import json, sys
print(json.dumps({"mode": "manual", "disk": sys.argv[1], "timezone": "Africa/Cairo", "locale": "en_US.UTF-8",
  "user": {"fullName": "Test User", "username": sys.argv[3], "password": "test-only-pw", "hostname": "mos-test", "autologin": False},
  "manual": json.loads(sys.argv[2])}))
EOF
}
go() { guard; python3 "$D/run.py" "$D/plan.json" > "$D/out.jsonl" 2> "$D/err.txt"; rc=$?
       err="$(python3 -c 'import json,sys
for l in open(sys.argv[1]):
    m=json.loads(l)
    if "error" in m: print(m["error"], "|", m.get("detail","")[-900:])' "$D/out.jsonl")"; }
state() { sfdisk -d "$LOOP"; for i in 1 2 3 4; do blkid -p -o export "${LOOP}p$i" | grep -E "UUID|TYPE"; done; h "${LOOP}p1"; h "${LOOP}p4"; h "${LOOP}p2"; }
S0="$(state)"
refused() { WANT="$2"; go; now="$(state)"; said=no; printf '%s' "$err" | grep -q "$WANT" && said=yes
            t "refused, disk unchanged: $1" '[ $rc != 0 ] && [ $said = yes ] && [ "$now" = "$S0" ]'
            [ $rc != 0 ] && [ $said = yes ] && [ "$now" = "$S0" ] || { echo "        exit $rc, said: $err"; tail -2 "$D/err.txt"; diff <(echo "$S0") <(echo "$now") | head -6; }; }
U1='{"dev":"'$LOOP'p1","mount":"/boot/efi","format":false}'; U3='{"dev":"'$LOOP'p3","mount":"/","format":true}'
echo "== bad plans must change nothing"
t "this check notices a single changed byte" '[ "$(state)" = "$S0" ] && { printf X | dd of=${LOOP}p4 bs=1 seek=900000000 conv=notrunc status=none; sync; [ "$(state)" != "$S0" ]; }'
S0="$(state)"
plan '{"deletes":["'$LOOP'p4"],"creates":[],"uses":['"$U1"']}' > "$D/plan.json";        refused "deletes a partition but has no /" "choose a partition"
plan '{"deletes":[],"creates":[],"uses":['"$U3"']}' > "$D/plan.json";                    refused "no EFI partition chosen" "EFI partition"
plan '{"deletes":[],"creates":[],"uses":[{"dev":"'$LOOP'p1","mount":"/boot/efi","format":true},'"$U3"']}' > "$D/plan.json"; refused "would format Windows' EFI partition" "another system"
plan '{"deletes":[],"creates":[],"uses":['"$U1"',{"dev":"'$LOOP'p4","mount":"/","format":true}]}' > "$D/plan.json"; refused "partition too small" "at least"
plan '{"deletes":[],"creates":[],"uses":['"$U1"',{"dev":"/dev/sdd","mount":"/","format":true}]}' > "$D/plan.json";  refused "a partition on another disk" "isn.t a partition on"
plan '{"deletes":["'$LOOP'p3"],"creates":[],"uses":['"$U1,$U3"']}' > "$D/plan.json";     refused "same partition used and deleted" "both used and deleted"
plan '{"deletes":[],"creates":[],"uses":['"$U1,$U3"']}' root > "$D/plan.json";           refused "not-allowed username" "username"
mount "${LOOP}p1" "$D/m"; mkdir "$D/m/EFI/debian"; echo other > "$D/m/EFI/debian/grub.cfg"; umount "$D/m"; S1="$S0"; S0="$(state)"
plan '{"deletes":[],"creates":[],"uses":['"$U1,$U3"']}' > "$D/plan.json";                refused "would overwrite another Debian's boot files" "another Debian"
mount "${LOOP}p1" "$D/m"; rm -r "$D/m/EFI/debian"; umount "$D/m"

echo "== replacing the old Ubuntu"
W="$(h "${LOOP}p2")"; P="$(h "${LOOP}p4")"; T="$(sfdisk -d "$LOOP")"
start=$(date +%s); go; echo "      took $(( $(date +%s) - start )) s"
t "installs to the end" '[ $rc = 0 ] && grep -q "\"done\": true" "$D/out.jsonl"'
[ $rc = 0 ] || { echo "      $err"; tail -5 "$D/err.txt"; }
t "nothing left mounted" '! findmnt -rn -o TARGET | grep -q "^$D/"'
t "Windows partition identical, byte for byte" '[ "$(h "${LOOP}p2")" = "$W" ]'
t "data partition identical, byte for byte" '[ "$(h "${LOOP}p4")" = "$P" ]'
t "partition table unchanged" '[ "$(sfdisk -d "$LOOP")" = "$T" ]'
mount -o ro "${LOOP}p1" "$D/m"
t "Windows', Ubuntu's and the fallback boot files kept" '[ "$(cat "$D/m/EFI/Microsoft/Boot/bootmgfw.efi" "$D/m/EFI/ubuntu/grubx64.efi" "$D/m/EFI/BOOT/BOOTX64.EFI" | tr "\n" " ")" = "win ubu fb " ]'
t "Material OS boot files written (shim + signed GRUB)" '[ -s "$D/m/EFI/debian/shimx64.efi" ] && [ -s "$D/m/EFI/debian/grubx64.efi" ] && [ -s "$D/m/EFI/debian/grub.cfg" ]'
umount "$D/m"
mount -o ro "${LOOP}p3" "$D/m"
t "Ubuntu is gone" '! grep -qi ubuntu "$D/m/etc/os-release" && [ ! -e "$D/m/home/old.txt" ]'
t "it is Material OS" 'grep -qx ID=materialos "$D/m/etc/os-release"'
t "your account exists, with a password and sudo" 'grep -q "^tester:\\\$" "$D/m/etc/shadow" && grep -E "^sudo:" "$D/m/etc/group" | grep -q tester'
t "your shell is fish, root's is bash" 'grep -E "^tester:.*:/usr/bin/fish$" "$D/m/etc/passwd" >/dev/null && grep -E "^root:.*:/bin/bash$" "$D/m/etc/passwd" >/dev/null'
t "Wi-Fi support survived the cleanup" 'chroot "$D/m" dpkg -l wpasupplicant firmware-realtek firmware-atheros udisks2 fish 2>/dev/null | grep -c ^ii | grep -qx 5'
t "no live user, no passwordless admin rule" '! grep -q "^material:" "$D/m/etc/passwd" && [ ! -e "$D/m/etc/polkit-1/rules.d/49-material-live.rules" ] && ! grep -rqs NOPASSWD "$D/m/etc/sudoers" "$D/m/etc/sudoers.d"'
t "live packages and installer removed" '! chroot "$D/m" dpkg -l live-boot live-config 2>/dev/null | grep -q ^ii && [ ! -e "$D/m/usr/lib/material-installer" ]'
t "Settings, Files and the desktop survived that cleanup" '[ -e "$D/m/usr/lib/material-settings/main.py" ] && chroot "$D/m" dpkg -l python3-pyside6.qtquick plasma-desktop sddm kwin-wayland network-manager 2>/dev/null | grep -c ^ii | grep -qx 5'
t "kernel and startup image present" 'ls "$D"/m/boot/vmlinuz-* "$D"/m/boot/initrd.img-* >/dev/null 2>&1'
t "startup image isn't the live USB's" '! chroot "$D/m" lsinitramfs "$(cd "$D/m" && ls boot/initrd.img-* | head -1 | sed "s#^#/#")" 2>/dev/null | grep -q "scripts/live"'
t "boot menu points at the new system" 'grep -q "root=UUID=$(blkid -s UUID -o value "${LOOP}p3")" "$D/m/boot/grub/grub.cfg"'
t "old EFI files backed up" '[ -e "$D/m/var/backups/material-os-install/EFI/ubuntu/grubx64.efi" ]'
t "fstab right" '[ "$(grep -c ^UUID= "$D/m/etc/fstab")" = 2 ]'
umount "$D/m"
cp "$D/out.jsonl" "$SRC/logs/install-vhdx.jsonl"; cp "$D/err.txt" "$SRC/logs/install-vhdx.err"
echo; echo "$pass passed, $fail failed"
[ "$fail" = 0 ]
