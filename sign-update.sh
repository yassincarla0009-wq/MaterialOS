#!/bin/bash
# Signs update.sh. Run on the computer that holds the private signing key, after tools/make-update.py.
# Material OS refuses to run an update.sh without a valid update.sh.sig.
set -eu
cd "$(dirname "$0")"
FINGERPRINT=2273F31D5B379E07C1BECC915F0351138AFFD8A4

if grep -q $'\r' update.sh; then
  echo "update.sh has Windows line endings — run tools/make-update.py again. Not signed."; exit 1
fi
serial="$(sed -n '2s/^# material-os-update: \([0-9]\{1,9\}\)$/\1/p' update.sh)"
[ "$serial" = "$(tr -d '[:space:]' < version)" ] || { echo "update.sh and 'version' don't match — run tools/make-update.py again. Not signed."; exit 1; }

gpg --yes --local-user "$FINGERPRINT" --detach-sign --armor -o update.sh.sig update.sh
if gpg --status-fd 1 --verify update.sh.sig update.sh 2>/dev/null | grep -q "^\[GNUPG:\] VALIDSIG $FINGERPRINT "; then
  echo "Update $serial signed and verified. Next:"
  echo "  git add version update.sh update.sh.sig && git commit -m \"Material OS update $serial\" && git push"
else
  rm -f update.sh.sig
  echo "VERIFY FAILED — do not push."; exit 1
fi
