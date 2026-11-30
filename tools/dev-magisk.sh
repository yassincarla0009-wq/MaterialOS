#!/bin/bash
# Run INSIDE the VM: refresh Material Settings, add the live-USB polkit rule (as the next ISO does)
# and open the Magisk Installer app.
I=/mnt/config/includes.chroot
sudo rm -rf /usr/lib/material-settings
sudo cp -r "$I/usr/lib/material-settings" /usr/lib/
sudo find /usr/lib/material-settings -type f -exec sed -i 's/\r$//' {} +
sudo mkdir -p /usr/lib/material-os
sed 's/\r$//' "$I/usr/lib/material-os/magisk-helper" | sudo tee /usr/lib/material-os/magisk-helper >/dev/null
sudo chmod 755 /usr/lib/material-os/magisk-helper
sudo mkdir -p /etc/polkit-1/rules.d
printf 'polkit.addRule(function(action, subject) {\n    if (subject.user == "%s") { return polkit.Result.YES; }\n});\n' "$USER" \
  | sudo tee /etc/polkit-1/rules.d/49-material-live.rules >/dev/null
pkill -f material-settings/main.py
nohup material-settings --standalone magisk > /mnt/logs/magisk-app.log 2>&1 &
disown
echo "Magisk Installer opened"
