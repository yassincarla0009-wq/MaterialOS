#!/bin/bash
# Builds the Material OS ISO. Run inside WSL (or any Debian/Ubuntu machine) as root:
#   sudo bash build.sh
# Output: out/material-os-<date>-amd64.iso (+ .sha256)
set -euo pipefail

SRC="$(cd "$(dirname "$0")" && pwd)"
WORK="${MOS_WORK:-/root/mos-build}"
OUT="$SRC/out"
LB_DEFAULTS=/usr/share/live/build/bootloaders/grub-pc

[ "$(id -u)" = 0 ] || { echo "run as root (sudo bash build.sh)"; exit 1; }
command -v lb >/dev/null || { echo "live-build missing: run tools/install-livebuild.sh"; exit 1; }

echo "==> host packages for the theme"
DEBIAN_FRONTEND=noninteractive apt-get install -y -q fonts-roboto python3-pil >/dev/null

echo "==> fresh work dir: $WORK"
# plain "lb clean" keeps cache/ (downloaded packages + bootstrap), so rebuilds are much faster
if [ -d "$WORK" ]; then (cd "$WORK" && lb clean >/dev/null 2>&1 || true); fi
mkdir -p "$WORK"
rsync -a --delete "$SRC/config/" "$WORK/config/"
# live-build reads its settings from auto/ at the top level (not config/auto/)
rsync -a --delete "$SRC/auto/" "$WORK/auto/"
# files edited on Windows may have CRLF line endings: fix every text file in the build copy
find "$WORK/auto" "$WORK/config" -type f ! -name '*.png' ! -name '*.jpg' ! -name '*.pf2' ! -name '*.gpg' \
     ! -name '*.key.*' ! -name '*.svgz' -exec grep -Il $'\r' {} + 2>/dev/null | xargs -r sed -i 's/\r$//' || true
     # (grep exits 1 when every file is already clean — that's fine)
chmod +x "$WORK"/auto/* "$WORK"/config/hooks/normal/*

echo "==> GRUB: live-build defaults + our Material You files on top"
for f in "$LB_DEFAULTS"/*; do
  name="$(basename "$f")"
  [ -e "$WORK/config/bootloaders/grub-pc/$name" ] || cp -r "$f" "$WORK/config/bootloaders/grub-pc/"
done
THEME="$WORK/config/bootloaders/grub-pc/live-theme"
python3 "$SRC/tools/make-grub-theme.py" "$THEME"
ROBOTO="$(dirname "$(fc-list | grep -m1 -i 'Roboto-Regular.ttf' | cut -d: -f1)")"
for spec in Regular:18 Regular:20 Regular:24 Medium:24; do
  weight="${spec%%:*}"; size="${spec##*:}"
  grub-mkfont -s "$size" -o "$THEME/roboto_${weight,,}_${size}.pf2" "$ROBOTO/Roboto-$weight.ttf"
done

echo "==> wallpapers: the login screen and the Material wallpaper collection"
INC="$WORK/config/includes.chroot"
python3 "$SRC/tools/make-wallpaper.py" "$INC/usr/share/sddm/themes/material/background.png"
python3 "$SRC/tools/make-wallpapers.py" "$INC/usr/share/wallpapers"

echo "==> checking that every Python program and shell script parses (fails the build)"
find "$INC/usr/lib" -name '*.py' -print0 | xargs -0 -n1 python3 -c 'import ast,sys; ast.parse(open(sys.argv[1]).read(), sys.argv[1])'
for f in "$INC"/usr/bin/* "$INC/usr/lib/material-os/magisk-helper" "$WORK"/config/hooks/normal/*; do
  [ -f "$f" ] && bash -n "$f"
done

echo "==> checking the login screen loads (fails the build on QML errors)"
if python3 -c 'import PySide6' 2>/dev/null; then
  mkdir -p "$SRC/logs"
  QT_QPA_PLATFORM=offscreen python3 "$SRC/tools/test-sddm-theme.py" \
    "$INC/usr/share/sddm/themes/material" "$SRC/logs/sddm-test.png" 2>&1 | grep -v 'of null$'
else
  echo "   (skipped: install python3-pyside6.qtquick python3-pyside6.qtquickcontrols2 to enable)"
fi

echo "==> building (this downloads Debian 13 and takes a while)"
cd "$WORK"
lb config
start=$(date +%s)
lb build 2>&1 | tee "$WORK/build.log"
echo "build took $(( ($(date +%s) - start) / 60 )) min"

ISO="$(ls -1 "$WORK"/*.hybrid.iso 2>/dev/null | head -1)"
[ -n "$ISO" ] || { echo "BUILD FAILED - see $WORK/build.log"; exit 1; }
mkdir -p "$OUT"
NAME="material-os-$(date +%Y%m%d)-amd64.iso"
cp "$ISO" "$OUT/$NAME"
(cd "$OUT" && sha256sum "$NAME" > "$NAME.sha256")
echo "==> done: $OUT/$NAME ($(du -h "$OUT/$NAME" | cut -f1))"
