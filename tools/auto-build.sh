#!/bin/bash
# Material OS auto-builder: watches the project and rebuilds the ISO by itself after changes.
# Run in WSL as root (keeps running):   bash /mnt/e/Projects/MaterialOS/tools/auto-build.sh
#  - waits until nothing has changed for SETTLE seconds (so half-finished edits don't build)
#  - changes made during a build trigger another build afterwards
#  - status: logs/autobuild-status.txt, full log of each build: logs/autobuild-last.log
SRC="$(cd "$(dirname "$0")/.." && pwd)"
SETTLE="${SETTLE:-90}"
STATE=/root/mos-autobuild.state
STATUS="$SRC/logs/autobuild-status.txt"
mkdir -p "$SRC/logs"

# everything that goes into the ISO
fingerprint() {
  find "$SRC/config" "$SRC/auto" "$SRC/build.sh" "$SRC"/tools/make-*.py "$SRC/tools/test-sddm-theme.py" \
       -type f -printf '%T@ %s %p\n' 2>/dev/null | sort | md5sum | cut -d' ' -f1
}
say() { echo "$(date '+%Y-%m-%d %H:%M:%S')  $*" | tee -a "$STATUS"; }

say "auto-builder started (settle ${SETTLE}s)"
last="$(cat "$STATE" 2>/dev/null)"
while true; do
  cur="$(fingerprint)"
  if [ "$cur" != "$last" ]; then
    # wait for the edits to settle
    while true; do
      sleep "$SETTLE"
      now="$(fingerprint)"
      [ "$now" = "$cur" ] && break
      cur="$now"
    done
    say "changes detected → building the ISO"
    start=$(date +%s)
    if bash "$SRC/build.sh" > "$SRC/logs/autobuild-last.log" 2>&1; then
      iso="$(ls -1t "$SRC"/out/material-os-*.iso 2>/dev/null | head -1)"
      say "✓ build OK in $(( ($(date +%s) - start) / 60 )) min: $(basename "$iso") ($(du -h "$iso" | cut -f1))"
    else
      say "✗ build FAILED after $(( ($(date +%s) - start) / 60 )) min — see logs/autobuild-last.log:"
      grep -E "^E: |ERROR|FAIL|Error" "$SRC/logs/autobuild-last.log" | tail -5 | sed 's/^/      /' | tee -a "$STATUS"
    fi
    last="$cur"
    echo "$last" > "$STATE"
  fi
  sleep 20
done
