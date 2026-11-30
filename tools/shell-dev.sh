#!/bin/bash
# Run INSIDE the Material OS VM (live session) to try the Material Shell from the shared project
# folder without rebuilding the ISO:
#   sudo mount -t 9p -o trans=virtio,version=9p2000.L mos /mnt && bash /mnt/tools/shell-dev.sh
# Installs theme + widgets + layout for the current user, resets the desktop layout and restarts
# plasmashell. Plasma's log goes to /mnt/logs/plasmashell.log (the shared folder).
P=/mnt/config/includes.chroot/usr/share/plasma
L="$HOME/.local/share/plasma"
mkdir -p "$L/plasmoids" "$L/desktoptheme" "$L/look-and-feel"
for d in plasmoids/org.materialos.launcher plasmoids/org.materialos.controlcentre plasmoids/org.materialos.home \
         desktoptheme/material look-and-feel/org.materialos.desktop; do
  rm -rf "$L/$d"; cp -r "$P/$d" "$L/$d"
done
find "$L" -type f -name '*.qml' -exec sed -i 's/\r$//' {} +
find "$L" -type f -name '*.js' -exec sed -i 's/\r$//' {} +

sed 's/\r$//' /mnt/config/includes.chroot/usr/lib/material-os/material-colors.py > /tmp/material-colors.py
python3 /tmp/material-colors.py --apply || true      # Material You colors from the wallpaper

# Material Home as the desktop (the ISO does this with dpkg-divert)
sudo cp /mnt/config/includes.chroot/usr/share/material-os/plasma-shell-defaults /usr/share/plasma/shells/org.kde.plasma.desktop/contents/defaults

kwriteconfig6 --file kdeglobals --group KDE --key LookAndFeelPackage org.materialos.desktop
kwriteconfig6 --file plasmarc --group Theme --key name material
rm -f "$HOME/.config/plasma-org.kde.plasma.desktop-appletsrc" "$HOME/.config/plasmashellrc"
rm -rf "$HOME/.cache/plasma"* "$HOME/.cache/qmlcache" 2>/dev/null

kquitapp6 plasmashell 2>/dev/null || killall plasmashell 2>/dev/null
sleep 2
mkdir -p /mnt/logs
QT_LOGGING_RULES="qml.debug=true" nohup plasmashell > /mnt/logs/plasmashell.log 2>&1 &
disown
echo "plasmashell restarted with the Material Shell"
