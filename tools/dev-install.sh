#!/bin/bash
# Run INSIDE the Material OS VM (live session) to make it match the next ISO, without rebuilding:
#   sudo mount -t 9p -o trans=virtio,version=9p2000.L mos /mnt     (once)
#   bash /mnt/tools/dev-install.sh
# Copies our files from the shared project folder into the system (like the ISO's includes),
# runs what the build hooks do, resets the desktop layout and restarts Plasma.
set -u
I=/mnt/config/includes.chroot

PATHS=(
  usr/lib/material-os usr/lib/material-settings usr/lib/material-installer
  usr/lib/material-files usr/bin/material-files usr/share/applications/material-files.desktop etc/xdg/mimeapps.list
  usr/bin/material-settings usr/bin/material-colors usr/bin/material-installer
  usr/share/applications/material-settings.desktop usr/share/applications/magisk-installer.desktop
  usr/share/polkit-1/actions/org.materialos.magisk.policy
  usr/share/plasma/plasmoids/org.materialos.launcher usr/share/plasma/plasmoids/org.materialos.controlcentre
  usr/share/plasma/plasmoids/org.materialos.home usr/share/plasma/plasmoids/org.materialos.taskbar
  usr/share/plasma/desktoptheme/material usr/share/plasma/look-and-feel/org.materialos.desktop
  usr/share/material-os/plasma-shell-defaults etc/xdg/autostart/material-colors.desktop
  usr/share/sddm/themes/material/Main.qml
)
echo "• Installing Material OS files"
for p in "${PATHS[@]}"; do
  [ -e "$I/$p" ] || { echo "  missing: $p"; continue; }
  sudo rm -rf "/$p"
  sudo mkdir -p "/$(dirname "$p")"
  sudo cp -r "$I/$p" "/$p"
  # Windows line endings off every text file we copied
  sudo find "/$p" -type f \( -name '*.qml' -o -name '*.js' -o -name '*.py' -o -name '*.json' -o -name '*.xml' \
       -o -name '*.desktop' -o -name '*.policy' -o -name '*.svg' -o -name 'material-*' -o -name 'magisk-helper' \
       -o -name 'plasma-shell-defaults' -o -name 'plasmarc' \) -exec sed -i 's/\r$//' {} +
done

echo "• What the build hooks do"
sudo chmod 755 /usr/bin/material-settings /usr/bin/material-colors /usr/bin/material-installer \
  /usr/lib/material-os/material-colors.py /usr/lib/material-os/magisk-helper \
  /usr/lib/material-settings/main.py /usr/lib/material-installer/*.py
sudo cp /usr/share/material-os/plasma-shell-defaults /usr/share/plasma/shells/org.kde.plasma.desktop/contents/defaults
sudo mkdir -p /usr/local/share/applications
sed '/^\[Desktop Entry\]/a NoDisplay=true' /usr/share/applications/systemsettings.desktop \
  | sudo tee /usr/local/share/applications/systemsettings.desktop >/dev/null
sudo rm -f /usr/local/bin/material-colors          # the dev shortcut from settings-dev.sh
[ -d /usr/share/wallpapers/MaterialWaves ] || sudo python3 /mnt/tools/make-wallpapers.py /usr/share/wallpapers >/dev/null
python3 -c 'import PIL' 2>/dev/null || sudo apt-get install -y -q python3-pil >/dev/null
sudo update-desktop-database -q /usr/share/applications /usr/local/share/applications
kbuildsycoca6 >/dev/null 2>&1

echo "• Using system copies (removing dev copies from ~/.local)"
rm -rf ~/.local/share/plasma/plasmoids/org.materialos.* ~/.local/share/plasma/desktoptheme/material \
       ~/.local/share/plasma/look-and-feel/org.materialos.desktop

echo "• Material You colors"
material-colors --apply || true

echo "• Fresh desktop layout + restart Plasma"
kwriteconfig6 --file kdeglobals --group KDE --key LookAndFeelPackage org.materialos.desktop
kwriteconfig6 --file plasmarc --group Theme --key name material
rm -f ~/.config/plasma-org.kde.plasma.desktop-appletsrc ~/.config/plasmashellrc
rm -rf ~/.cache/plasma* ~/.cache/qmlcache 2>/dev/null
kquitapp6 plasmashell 2>/dev/null || killall plasmashell 2>/dev/null
sleep 2
mkdir -p /mnt/logs
nohup plasmashell > /mnt/logs/plasmashell.log 2>&1 &
disown
echo "✓ Done — the VM now matches the next ISO"
