#!/bin/bash
# Quick status of a running Material OS build.
W=/root/mos-build
echo "stages done: $(ls $W/.build/ 2>/dev/null | tr '\n' ' ')"
echo "chroot size: $(du -sh $W/chroot 2>/dev/null | cut -f1)"
echo "packages installed in chroot: $(chroot $W/chroot dpkg -l 2>/dev/null | grep -c '^ii')"
echo "--- last log lines:"; tail -n 5 $W/build.log 2>/dev/null | cut -c1-140
echo "--- WSL memory:"; free -m | awk 'NR<=2'
