#!/bin/bash
# Tests material-update + update.sh as root inside a throwaway overlay of the built system (the real
# build is not modified), with a temporary signing key that is deleted afterwards.
#   sudo bash tools/test-update.sh          needs /root/mos-build/chroot (build the ISO first)
set -u
SRC="$(cd "$(dirname "$0")/.." && pwd)"
LOWER=/root/mos-build/chroot
T=/root/mos-updtest
PORT=8765
[ -e "$LOWER/usr/bin/material-update" ] || { echo "build the ISO first"; exit 1; }
pass=0; fail=0
srv=""
cleanup() {
  [ -n "$srv" ] && kill "$srv" 2>/dev/null
  GNUPGHOME=$T/gpg gpgconf --kill all 2>/dev/null
  umount "$T/root/proc" 2>/dev/null; umount "$T/root/dev/null" 2>/dev/null; umount "$T/root" 2>/dev/null
  mountpoint -q "$T/root" || rm -rf "$T"
}
trap cleanup EXIT
rm -rf "$T"; mkdir -p "$T"/{upper,work,root,www,gpg}; chmod 700 "$T/gpg"
mount -t overlay overlay -o "lowerdir=$LOWER,upperdir=$T/upper,workdir=$T/work" "$T/root" || exit 1
mount -t proc proc "$T/root/proc"
[ -e "$T/root/dev/null" ] || touch "$T/root/dev/null"
mount --bind /dev/null "$T/root/dev/null"
R="$T/root"

export GNUPGHOME=$T/gpg
newkey() { gpg --batch --quiet --passphrase '' --quick-gen-key "$1" ed25519 sign never 2>/dev/null; gpg --list-keys --with-colons "$1" | awk -F: '/^fpr/{print $10; exit}'; }
FPR=$(newkey good@test.invalid); OTHER=$(newkey other@test.invalid)
gpg --armor --export "$FPR" > "$R/usr/share/material-os/update-signing-key.asc"
sed -e "s#^REPO=.*#REPO=http://127.0.0.1:$PORT#" -e "s#^REFS=.*#REFS=http://127.0.0.1:$PORT/refs#" -e "s#^PROTO=.*#PROTO==http#" -e "s#^FINGERPRINT=.*#FINGERPRINT=$FPR#" \
    "$SRC/config/includes.chroot/usr/bin/material-update" > "$R/usr/bin/mu-test"
chmod 755 "$R/usr/bin/mu-test"
# apt and flatpak are not what is being tested: harmless stand-ins
mkdir -p "$R/stub"
for c in apt-get flatpak; do printf '#!/bin/sh\necho "[%s $*]" >> /stub/calls\nexit 0\n' "$c" > "$R/stub/$c"; chmod 755 "$R/stub/$c"; done
mkdir -p "$T/www/main"; SITE="$T/www"
( cd "$T/www" && exec python3 -m http.server $PORT --bind 127.0.0.1 >/dev/null 2>&1 ) & srv=$!
for _ in $(seq 1 50); do curl -s -o /dev/null "http://127.0.0.1:$PORT/" && break; sleep 0.1; done

sign() { gpg --batch --quiet --yes --local-user "$1" --detach-sign --armor -o "$T/www/main/update.sh.sig" "$T/www/main/update.sh"; }
run()  { out="$(env -i PATH=/stub:/usr/sbin:/usr/bin:/sbin:/bin HOME=/root LANG=C chroot "$R" /usr/bin/mu-test 2>&1)"; rc=$?; }
check() { # name, expected exit code, expected text
  if [ "$rc" = "$2" ] && printf '%s' "$out" | grep -q "$3"; then echo "PASS  $1"; pass=$((pass+1))
  else echo "FAIL  $1 (exit $rc, wanted $2 + '$3')"; printf '%s\n' "$out" | tail -6 | sed 's/^/        /'; fail=$((fail+1)); fi; }
yes_() { if eval "$2"; then echo "PASS  $1"; pass=$((pass+1)); else echo "FAIL  $1"; fail=$((fail+1)); fi; }
marker() { printf '#!/bin/bash\n# material-os-update: %s\n%s\n' "$1" "$2" > "$T/www/main/update.sh"; }
RAN="$R/RAN"; SER="$R/var/lib/material-os/update-serial"

rm -f "$T"/www/main/*;                                                        run; check "nothing published (404)" 0 "no signed Material OS update"
marker 5 'touch /RAN';                                                   run; check "update.sh without a signature" 0 "no signed Material OS update"
marker 5 'touch /RAN'; sign "$FPR"; echo 'echo evil' >> "$T/www/main/update.sh"; run; check "tampered after signing" 2 "signature is not valid"
marker 5 'touch /RAN'; sign "$OTHER";                                    run; check "signed by another key" 2 "signature is not valid"
printf '#!/bin/bash\n# Infinity OS update\ntouch /RAN\n' > "$T/www/main/update.sh"; sign "$FPR"; run; check "right key, but another project's update" 2 "isn't a Material OS update"
printf '#!/bin/bash\n#\n# material-os-update: 5\ntouch /RAN\n' > "$T/www/main/update.sh"; sign "$FPR"; run; check "marker on the wrong line" 2 "isn't a Material OS update"
yes_ "none of those ran anything" '[ ! -e "$RAN" ]'
marker 5 'exit 7'; sign "$FPR";                                          run; check "a failing update is reported" 1 "failed"
yes_ "a failed update isn't recorded as installed" '[ ! -e "$SER" ]'

# which commit: the files must come from the commit the server names, not from a lagging "main"
C1=1111111111111111111111111111111111111111; mkdir -p "$SITE/$C1" "$(dirname "$SER")"
refs() { printf '001e# service=git-upload-pack\n0000015%s HEAD\0multi_ack symref=HEAD:refs/heads/main\n003d%s refs/heads/main\n003e%s refs/heads/mainline\n0000' "$1" "$1" 2222222222222222222222222222222222222222 > "$SITE/refs"; }
marker 3 'touch /STALE'; sign "$FPR"
marker 4 'touch /FRESH; exit 7'; sign "$FPR"; mv "$T"/www/main/update.sh "$T"/www/main/update.sh.sig "$SITE/$C1/"
marker 3 'touch /STALE'; sign "$FPR"; refs "$C1";                        run; check "the newest commit is used, not the lagging address" 1 "update 4 failed"
yes_ "the lagging update was not run"        '[ -e "$R/FRESH" ] && [ ! -e "$R/STALE" ]'
refs "../../../../etc/x";                                                run; check "a bad commit name falls back safely" 0 "update 3 installed"
echo 2 > "$SER"; printf 'garbage\n' > "$SITE/refs"
marker 3 'true'; sign "$OTHER";                                          run; check "fallback address still needs the right signature" 2 "signature is not valid"
marker 9 'touch /CHECKRAN'; sign "$FPR"
chk() { out="$(env -i PATH=/stub:/usr/sbin:/usr/bin:/sbin:/bin HOME=/tmp LANG=C chroot --userspec=1500:1500 "$R" /usr/bin/mu-test --check 2>&1)"; rc=$?; }
chk;                                                                     check "--check works without root and sees the new one" 0 "^new 9$"
echo 9 > "$SER"; chk;                                                    check "--check knows when it's current" 0 "^current 9$"
echo 'echo evil' >> "$T/www/main/update.sh"; echo 2 > "$SER"; chk;       check "--check refuses a tampered update" 2 "signature is not valid"
yes_ "--check never runs anything"           '[ ! -e "$R/CHECKRAN" ]'
sed 's#^PROTO=.*#PROTO="=https"#' "$R/usr/bin/mu-test" > "$R/usr/bin/mu-https"; chmod 755 "$R/usr/bin/mu-https"; marker 9 'touch /HTTPRAN'; sign "$FPR"
out="$(env -i PATH=/stub:/usr/sbin:/usr/bin:/sbin:/bin HOME=/root LANG=C chroot "$R" /usr/bin/mu-https 2>&1)"; rc=$?; check "plain http is never used" 1 "reach the update server"
rm -f "$SITE/refs" "$SER" "$R/usr/bin/mu-https"; rm -rf "$SITE/$C1"

# a window that is closed mid-update must not stop it
marker 6 'echo started; sleep 4; touch /FINISHED'; sign "$FPR"
env -i PATH=/stub:/usr/sbin:/usr/bin:/sbin:/bin HOME=/root LANG=C chroot "$R" /usr/bin/mu-test 2>&1 | grep -m1 started > /dev/null
pkill -9 -f '^tail -n .1 -f --pid=.*material-update' 2>/dev/null
sleep 7
yes_ "closing the window doesn't stop an update" '[ -e "$R/FINISHED" ]'

# the real update.sh, on a system missing one of our apps and with an outdated file
rm -rf "$R/usr/lib/material-files"; echo "old" > "$R/usr/lib/material-settings/main.py"
before=$(stat -c '%a %u' "$R/usr" "$R/etc" "$R/usr/bin" | tr '\n' ' ')
keysum=$(sha256sum < "$R/usr/share/material-os/update-signing-key.asc")
# a system that has update 4's Magisk and Kvantum
MG=$R/var/lib/waydroid/overlay/system/etc/init/magisk; mkdir -p "$MG"
printf '  MAKEDEV=1 $MAGISKTMP/magisk --preinit-device\n  $MAGISKTMP/magisk --post-fs-data\n' > "$MG/material-magisk.sh"; chmod 755 "$MG/material-magisk.sh"
printf '[Desktop Entry]\nName=Kvantum Manager\nExec=kvantummanager\n' > "$R/usr/share/applications/kvantummanager.desktop"
cp "$SRC/update.sh" "$T/www/main/update.sh"; sign "$FPR"; V=$(tr -d '[:space:]' < "$SRC/version")
run; check "the real update.sh installs" 0 "update $V installed"
yes_ "missing app restored"                  '[ -s "$R/usr/lib/material-files/Main.qml" ]'
yes_ "outdated file replaced"                'grep -q "Material Settings" "$R/usr/lib/material-settings/main.py"'
yes_ "files owned by root, commands runnable" '[ "$(stat -c "%u %a" "$R/usr/bin/material-files")" = "0 755" ] && [ -x "$R/usr/lib/material-os/magisk-helper" ]'
yes_ "Wi-Fi passwords setting installed"   'grep -qx "SystemConnectionsByDefault=true" "$R/etc/xdg/plasma-nm"'
yes_ "KDE wallet off by default"            'grep -qx "Enabled=false" "$R/etc/xdg/kwalletrc"'
C=$R/usr/share/plasma/shells/org.kde.plasma.desktop/contents
yes_ "Material volume popup in, KDE's kept"  'grep -q "Material OS" "$C/osd/OsdItem.qml" && [ -s "$C/osd/OsdItem.qml.kde" ]'
yes_ "Material Terminal runnable, Konsole kept" '[ -x "$R/usr/bin/material-terminal" ] && [ -x "$R/usr/bin/konsole" ]'
yes_ "without its engine the terminal is Konsole" '[ -e "$R/usr/lib/x86_64-linux-gnu/girepository-1.0/Vte-3.91.typelib" ] || ! grep -q material-terminal "$R/usr/local/share/kglobalaccel/org.kde.konsole.desktop" 2>/dev/null'
yes_ "nine Material widgets"                 '[ "$(ls -d "$R"/usr/share/plasma/plasmoids/org.materialos.w.*/contents/ui/main.qml | wc -l)" = 9 ]'
yes_ "installed Magisk got the placeholder once" '[ "$(grep -c "mknod -m 000" "$MG/material-magisk.sh")" = 1 ] && [ "$(wc -l < "$MG/material-magisk.sh")" = 3 ] && [ -x "$MG/material-magisk.sh" ]'
yes_ "Kvantum Manager hidden, not removed"   'grep -q NoDisplay=true "$R/usr/local/share/applications/kvantummanager.desktop" && [ -e "$R/usr/share/applications/kvantummanager.desktop" ]'
yes_ "update check timer enabled"            '[ -L "$R/etc/systemd/user/timers.target.wants/material-update-check.timer" ] && [ -x "$R/usr/lib/material-os/update-notify" ]'
yes_ "files carry this update's date"        '[ "$(stat -c %Y "$R/usr/share/plasma/plasmoids/org.materialos.taskbar/contents/ui/main.qml")" = $((1767225600 + V)) ]'
yes_ "lock screen: only names of parts changed" 'diff <(sed -E "s/^( *| +initialItem: )Material(Clock|MainBlock|ActionButton) \{/\1\2 {/" "$C/lockscreen/LockScreenUi.qml") "$C/lockscreen/LockScreenUi.qml.kde" && [ "$(grep -cE "Material(Clock|MainBlock|ActionButton) \{" "$C/lockscreen/LockScreenUi.qml")" = 5 ] && diff <(sed "s/MaterialSessionScreen {/SessionManagementScreen {/" "$C/lockscreen/NoPasswordUnlock.qml") "$C/lockscreen/NoPasswordUnlock.qml.kde"'
yes_ "…and KDE's login code is still there"   'grep -q "authenticator.respond(password)" "$C/lockscreen/LockScreenUi.qml" && grep -q "passwordResult(password)" "$C/lockscreen/MaterialMainBlock.qml"'
yes_ "icons and cursors in, names linked"    '[ "$(ls "$R/usr/share/icons/Material/scalable" | wc -l)" -gt 1000 ] && [ "$(readlink "$R/usr/share/icons/Material-cursors/cursors/left_ptr")" = default ]'
yes_ "search keys open the Material Launcher" 'grep -q "^Exec=/usr/lib/material-os/open-launcher" "$R/usr/local/share/kglobalaccel/org.kde.krunner.desktop" && ! grep -q DBusActivatable "$R/usr/local/share/kglobalaccel/org.kde.krunner.desktop"'
yes_ "overrides can be undone"               'cp -a "$C/lockscreen" "$T/ls" && chroot "$R" /usr/lib/material-os/shell-overrides remove && cmp -s "$C/lockscreen/LockScreenUi.qml" "$T/ls/LockScreenUi.qml.kde" && cmp -s "$C/lockscreen/NoPasswordUnlock.qml" "$T/ls/NoPasswordUnlock.qml.kde" && [ -z "$(ls "$C"/lockscreen/Material*.qml 2>/dev/null)" ] && chroot "$R" /usr/lib/material-os/shell-overrides && grep -q MaterialClock "$C/lockscreen/LockScreenUi.qml"'
yes_ "the updater updated itself"            'cmp -s "$R/usr/bin/material-update" "$SRC/config/includes.chroot/usr/bin/material-update"'
yes_ "system folders' permissions unchanged" '[ "$(stat -c "%a %u" "$R/usr" "$R/etc" "$R/usr/bin" | tr "\n" " ")" = "$before" ]'
yes_ "trusted key untouched"                 '[ "$(sha256sum < "$R/usr/share/material-os/update-signing-key.asc")" = "$keysum" ]'
yes_ "replaced files were backed up"         'tar -xzOf "$R/var/lib/material-os/before-$V.tar.gz" usr/lib/material-settings/main.py | grep -qx old'
yes_ "update number readable without root"   '[ "$(stat -c %a "$SER" "$(dirname "$SER")" | tr "
" " ")" = "644 755 " ]'
yes_ "update number recorded"                '[ "$(cat "$SER")" = "$V" ]'
run; check "running again: already up to date" 0 "is up to date"
echo 0 > "$SER"; run; check "installing over itself works" 0 "update $V installed"
# an update that breaks halfway, after the files were already replaced
echo 0 > "$SER"; echo "mine, from before" > "$R/usr/lib/material-settings/main.py"; rm -f "$R/usr/lib/material-terminal/main.py"
sed 's#^/usr/lib/material-os/menu-cleanup$#false#' "$SRC/update.sh" > "$T/www/main/update.sh"; sign "$FPR"; run; check "an update that breaks halfway is reported" 1 "putting everything back"
yes_ "…the old file is back"                 'grep -qx "mine, from before" "$R/usr/lib/material-settings/main.py"'
yes_ "…the new file is gone again"           '[ ! -e "$R/usr/lib/material-terminal/main.py" ]'
yes_ "…and it isn't recorded as installed"   '[ "$(cat "$SER")" = 0 ]'
cp "$SRC/update.sh" "$T/www/main/update.sh"; sign "$FPR"; run; check "…and the next try installs it" 0 "update $V installed"
echo 99 > "$SER"; run; check "an older signed update is refused" 2 "it is older"
echo 0 > "$SER"; sed 's/^__PAYLOAD__$/&\nAAAA/' "$SRC/update.sh" > "$T/www/main/update.sh"; sign "$FPR"; run; check "damaged payload stops the update" 1 "failed"
cp "$R/etc/os-release" "$T/osr"; printf 'ID=debian\n' > "$R/etc/os-release"; cp "$SRC/update.sh" "$T/www/main/update.sh"; sign "$FPR"
run; check "refuses to touch a system that isn't Material OS" 1 "this is not Material OS"; cp "$T/osr" "$R/etc/os-release"
kill "$srv"; wait "$srv" 2>/dev/null; srv=""
run; check "server unreachable is not called 'up to date'" 1 "couldn't reach"
echo; echo "$pass passed, $fail failed"
[ "$fail" = 0 ]
