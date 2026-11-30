#!/bin/bash
# Run INSIDE the VM: start Android and check that Magisk runs and root works.
O=/mnt/logs/magisk-check.txt
echo "== $(date)" > $O
(waydroid session start >/dev/null 2>&1 &)
for i in $(seq 1 60); do waydroid status 2>/dev/null | grep -q "RUNNING" && break; sleep 3; done
waydroid status >> $O 2>&1
sleep 40     # let Android boot completely
sudo waydroid shell -- sh -c 'echo "magisk version: $(/debug_ramdisk/magisk -v) ($(/debug_ramdisk/magisk -V))"; echo "magiskd pid: $(pidof magiskd)"; echo "su test: $(/debug_ramdisk/su -c id 2>&1)"; ls -la /debug_ramdisk; getprop sys.boot_completed' >> $O 2>&1
sudo waydroid shell -- pm path com.topjohnwu.magisk >> $O 2>&1
echo "== done" >> $O
