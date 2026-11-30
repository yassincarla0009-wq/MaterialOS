#!/bin/bash
# Stops a running Material OS build and cleans up its mounts.
pkill -f "lb build" 2>/dev/null; pkill -f "lb chroot" 2>/dev/null; pkill -f debootstrap 2>/dev/null
pkill -f "apt-get" 2>/dev/null; sleep 2
for m in $(mount | awk '{print $3}' | grep '^/root/mos-build/chroot' | sort -r); do umount -lf "$m" 2>/dev/null; done
echo "mounts left: $(mount | grep -c /root/mos-build)"
echo "lb processes left: $(pgrep -fc 'lb (build|chroot)' || true)"
