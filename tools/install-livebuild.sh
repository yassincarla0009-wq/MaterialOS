#!/bin/bash
# Installs Debian 13's live-build (Ubuntu's own copy is a 2014 fork that can't build Debian 13).
set -e
cd /tmp
V=20250505+deb13u1
F=live-build_${V}_all.deb
curl -sSfL -o "$F" "https://deb.debian.org/debian/pool/main/l/live-build/$F"
# Expected SHA256 from Debian trixie's official package index
EXPECTED=$(curl -sSfL https://deb.debian.org/debian/dists/trixie/main/binary-all/Packages.xz | xz -dc \
  | awk -v v="1:$V" '/^Package: live-build$/{p=1} p&&/^Version:/{ok=($2==v)} p&&ok&&/^SHA256:/{print $2; exit} /^$/{p=0;ok=0}')
GOT=$(sha256sum "$F" | cut -d' ' -f1)
echo "expected: $EXPECTED"; echo "got:      $GOT"
[ -n "$EXPECTED" ] && [ "$EXPECTED" = "$GOT" ] || { echo "CHECKSUM MISMATCH - not installing"; exit 1; }
apt-get remove -y -q live-build >/dev/null 2>&1 || true
dpkg -i "$F" >/dev/null && echo "installed: $(dpkg -s live-build | grep ^Version)"
# Debian archive keys for debootstrap (trixie)
apt-get install -y -q debian-archive-keyring >/dev/null 2>&1 || true
ls /usr/share/keyrings | grep -E 'debian-archive-(keyring|trixie)' | head -3
lb --version
