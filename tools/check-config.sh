#!/bin/bash
# Runs only "lb config" in a scratch dir and prints the settings that matter.
set -e
T=/root/mos-configcheck; rm -rf $T; mkdir -p $T; cd $T
cp -r /mnt/e/Projects/MaterialOS/auto /mnt/e/Projects/MaterialOS/config .
find auto config -type f -exec sed -i 's/\r$//' {} +
chmod +x auto/*
lb config >/tmp/lbconfig.log 2>&1 || { echo "lb config FAILED:"; tail -20 /tmp/lbconfig.log; exit 1; }
grep -hE '^LB_(DISTRIBUTION|PARENT_DISTRIBUTION|APT_RECOMMENDS|BOOTLOADERS|IMAGE_TYPE|ARCHIVE_AREAS|FIRMWARE_CHROOT|FIRMWARE_BINARY|DEBIAN_INSTALLER|BOOTAPPEND_LIVE|ISO_VOLUME|DEBOOTSTRAP_OPTIONS)=' config/* | sort -u
grep -iE 'warn|error|unknown' /tmp/lbconfig.log | head -5 || true
cd /; rm -rf $T
