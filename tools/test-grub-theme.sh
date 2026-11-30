#!/bin/bash
# Fast check of the GRUB menu look without a full ISO build: makes a tiny GRUB-only ISO with
# our theme + menu, boots it headless in QEMU (BIOS and UEFI) and saves screenshots.
#   sudo bash tools/test-grub-theme.sh            -> logs/grub-bios.png, logs/grub-uefi.png
set -euo pipefail
SRC="$(cd "$(dirname "$0")/.." && pwd)"
T=/tmp/mos-grubtest
rm -rf "$T"; mkdir -p "$T/iso/boot/grub"
G="$T/iso/boot/grub"

cp "$SRC"/config/bootloaders/grub-pc/{config.cfg,theme.cfg} "$G/"
# real menu, but the live-build placeholders point at nothing (we only look at the menu)
sed -e 's#@KERNEL_LIVE@#/live/vmlinuz#; s#@INITRD_LIVE@#/live/initrd.img#; s#@APPEND_LIVE@#boot=live#' \
    "$SRC/config/bootloaders/grub-pc/grub.cfg" > "$G/grub.cfg"
sed -i 's/\r$//' "$G"/*.cfg
sed -i 's/^set timeout=.*/set timeout=60/' "$G/config.cfg"   # stay on the menu for the screenshot
mkdir -p "$G/live-theme"
cp "$SRC"/config/bootloaders/grub-pc/live-theme/theme.txt "$G/live-theme/"
sed -i 's/\r$//' "$G/live-theme/theme.txt"
python3 "$SRC/tools/make-grub-theme.py" "$G/live-theme" >/dev/null
ROBOTO="$(dirname "$(fc-list | grep -m1 -i 'Roboto-Regular.ttf' | cut -d: -f1)")"
for spec in Regular:18 Regular:20 Regular:24 Medium:24; do
  w="${spec%%:*}"; s="${spec##*:}"
  grub-mkfont -s "$s" -o "$G/live-theme/roboto_${w,,}_${s}.pf2" "$ROBOTO/Roboto-$w.ttf"
done
grub-mkrescue -o "$T/test.iso" "$T/iso" >/dev/null 2>&1

shot() {  # mode out
  local mode="$1" out="$2" fw=()
  if [ "$mode" = uefi ]; then
    cp /usr/share/OVMF/OVMF_VARS_4M.fd "$T/vars.fd"
    fw=(-drive if=pflash,format=raw,readonly=on,file=/usr/share/OVMF/OVMF_CODE_4M.fd
        -drive "if=pflash,format=raw,file=$T/vars.fd")
  fi
  rm -f "$T/mon.sock"
  qemu-system-x86_64 -enable-kvm -machine q35 -m 512 "${fw[@]}" -cdrom "$T/test.iso" -boot d \
    -device virtio-vga -display none -monitor "unix:$T/mon.sock,server,nowait" &
  local pid=$!
  for _ in $(seq 1 6); do read -rt 1 < /dev/zero 2>/dev/null || true; done
  python3 - "$T/mon.sock" "$T/shot.ppm" <<'EOF'
import socket, sys, time
s = socket.socket(socket.AF_UNIX); s.connect(sys.argv[1]); s.settimeout(2)
s.sendall(f"screendump {sys.argv[2]}\n".encode()); time.sleep(1.5)
EOF
  kill "$pid" 2>/dev/null; wait "$pid" 2>/dev/null || true
  python3 -c "from PIL import Image; im=Image.open('$T/shot.ppm'); print('$mode', im.size); im.save('$out')"
}
mkdir -p "$SRC/logs"
shot bios "$SRC/logs/grub-bios.png"
shot uefi "$SRC/logs/grub-uefi.png"
