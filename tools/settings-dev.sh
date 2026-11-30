#!/bin/bash
# Run INSIDE the Material OS VM to try Material Settings from the shared project folder:
#   bash /mnt/tools/settings-dev.sh [page]
# (the shared folder must be mounted at /mnt, see tools/shell-dev.sh)
I=/mnt/config/includes.chroot
T=/tmp/material-settings
rm -rf "$T"; cp -r "$I/usr/lib/material-settings" "$T"
find "$T" -type f -exec sed -i 's/\r$//' {} +

# what the ISO installs: material-colors on PATH and the wallpaper collection
sed 's/\r$//' "$I/usr/lib/material-os/material-colors.py" > /tmp/material-colors.py
printf '#!/bin/sh\nexec python3 /tmp/material-colors.py "$@"\n' | sudo tee /usr/local/bin/material-colors >/dev/null
sudo chmod +x /usr/local/bin/material-colors
[ -d /usr/share/wallpapers/MaterialWaves ] || sudo python3 /mnt/tools/make-wallpapers.py /usr/share/wallpapers >/dev/null

python3 "$T/main.py" "${1:-wallpaper}" > /mnt/logs/settings.log 2>&1 &
disown
echo "Material Settings started"
