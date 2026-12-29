#!/bin/sh
# Builds openfortivpn-vyatta_<version>_mips.deb from pkg/ and the static binary in build/out/.
set -eu
cd "$(dirname "$0")/.."
VERSION="${VERSION:-0.1.3}"
BIN="${BIN:-build/out/openfortivpn}"
[ -x "$BIN" ] || { echo "missing $BIN: run build/build.sh first"; exit 1; }
ST=$(mktemp -d)
cp -a pkg/. "$ST/"
install -m 755 "$BIN" "$ST/opt/openfortivpn/bin/openfortivpn"
sed -i "s/@VERSION@/$VERSION/" "$ST/DEBIAN/control"
find "$ST" -name .gitkeep -delete
mkdir -p build/out
dpkg-deb --root-owner-group -Zgzip -b "$ST" "build/out/openfortivpn-vyatta_${VERSION}_mips.deb"
rm -rf "$ST"
ls -l "build/out/openfortivpn-vyatta_${VERSION}_mips.deb"
