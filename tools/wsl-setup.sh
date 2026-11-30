#!/bin/bash
# Installs what WSL Ubuntu needs to build Material OS (Debian live images).
set -e
export DEBIAN_FRONTEND=noninteractive
apt-get update -q >/dev/null
apt-get install -y -q live-build debootstrap debian-archive-keyring squashfs-tools xorriso \
  grub-pc-bin grub-efi-amd64-bin grub-efi-amd64-signed shim-signed mtools dosfstools \
  isolinux syslinux-common rsync git python3-pil imagemagick >/tmp/mos-setup.log 2>&1 \
  && echo "TOOLS OK" || { echo "TOOLS FAILED"; tail -20 /tmp/mos-setup.log; exit 1; }
echo "live-build: $(lb --version 2>/dev/null | head -1)"
echo "debootstrap: $(debootstrap --version | head -1)"
ls /usr/share/debootstrap/scripts/ | grep -E '^(trixie|forky)$' | tr '\n' ' '; echo "<- debian suites debootstrap knows"
ls /usr/share/keyrings/ | grep -i debian | head -5
