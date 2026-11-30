#!/bin/bash
# Boots the Material OS ISO in QEMU+KVM (inside WSL, window shows via WSLg).
#   bash tools/vm.sh [uefi|bios] [iso]
# A monitor socket at /tmp/mos-vm.sock allows screenshots:
#   echo "screendump /tmp/shot.ppm" | socat - UNIX-CONNECT:/tmp/mos-vm.sock
set -euo pipefail
MODE="${1:-uefi}"
SRC="$(cd "$(dirname "$0")/.." && pwd)"
ISO="${2:-$(ls -1t "$SRC"/out/material-os-*.iso | head -1)}"
MEM="${MOS_VM_MEM:-4096}"

FW=()
if [ "$MODE" = uefi ]; then
  cp /usr/share/OVMF/OVMF_VARS_4M.fd /tmp/mos-vm-vars.fd
  FW=(-drive if=pflash,format=raw,readonly=on,file=/usr/share/OVMF/OVMF_CODE_4M.fd
      -drive if=pflash,format=raw,file=/tmp/mos-vm-vars.fd)
fi

rm -f /tmp/mos-vm.sock /tmp/mos-qmp.sock
echo "booting $ISO in $MODE mode with ${MEM} MB RAM"
# The project folder is shared into the VM as "mos" (for tools/shell-dev.sh):
#   sudo mount -t 9p -o trans=virtio,version=9p2000.L mos /mnt
# QMP at /tmp/mos-qmp.sock is what tools/vm-input.py uses to type, click and take screenshots.
exec qemu-system-x86_64 -name "Material OS ($MODE)" \
  -enable-kvm -machine q35 -cpu host -smp 4 -m "$MEM" \
  "${FW[@]}" \
  -cdrom "$ISO" -boot d \
  -device virtio-vga,edid=on,xres=1920,yres=1080 -display gtk,zoom-to-fit=on \
  -nic user,model=virtio-net-pci \
  -device qemu-xhci -device usb-tablet \
  -virtfs "local,path=$SRC,mount_tag=mos,security_model=none,id=mos" \
  -monitor unix:/tmp/mos-vm.sock,server,nowait \
  -qmp unix:/tmp/mos-qmp.sock,server,nowait
