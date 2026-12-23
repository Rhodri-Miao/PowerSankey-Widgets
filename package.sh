#!/bin/bash
# Build the independent Apple silicon release, then make a drag-and-drop disk image.
set -euo pipefail
cd "$(dirname "$0")"
source scripts/toolchain.sh
mkdir -p dist
if [[ ! -x build/packenv/bin/python ]]; then python3 -m venv build/packenv; fi
python=build/packenv/bin/python
"$python" -m pip --disable-pip-version-check install 'ds-store==1.3.1' 'mac-alias==2.2.2'

# Deliberately start a fresh, argument-free build even if a developer previously
# compiled an upstream variant into this location. Never package the vendor folder.
./build.sh
app="build/PowerSankey Widgets.app"
bin="$app/Contents/MacOS/PowerSankeyLive"
[[ "$(cat build/obj/provider)" == local ]]
version="$(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist")"
out="dist/PowerSankey-Widgets-$version-arm64.dmg"
nm "$bin" > build/binary-symbols.txt
grep -q 'OBJC_CLASS_.*EnergySampler' build/binary-symbols.txt
if grep -Eq 'PFSampler|PFCompute' build/binary-symbols.txt; then
  echo "Unexpected upstream code in distribution build" >&2; exit 1
fi
codesign --verify --deep --strict "$app"
swiftc "${flags[@]}" scripts/InstallArt.swift -o build/install-art

volume="PowerSankey Widgets"
work="$(mktemp -d "$PWD/build/image.XXXXXX")"
mount="$work/volume"
mkdir "$mount"
mounted=0
cleanup() {
  if [[ "$mounted" == 1 ]]; then hdiutil detach "$mount" >/dev/null || return; fi
  rm -f "$work/writable.dmg" "$work/final.dmg"
  rmdir "$mount" "$work" 2>/dev/null || true
}
trap cleanup EXIT
hdiutil create -size 24m -fs HFS+ -volname "$volume" "$work/writable.dmg"
hdiutil attach -mountpoint "$mount" -noautoopen -nobrowse "$work/writable.dmg"
mounted=1
mkdir "$mount/.background"
touch "$mount/.metadata_never_index"
build/install-art "$mount/.background/install.tiff"
ditto --norsrc "$app" "$mount/PowerSankey Widgets.app"
ln -s /Applications "$mount/Applications"
"$python" scripts/dmg-layout.py "$mount" "$volume"
codesign --verify --deep --strict "$mount/PowerSankey Widgets.app"
hdiutil detach "$mount" >/dev/null
mounted=0
hdiutil convert "$work/writable.dmg" -format UDZO -imagekey zlib-level=9 -o "$work/final.dmg"
hdiutil verify "$work/final.dmg"
mv "$work/final.dmg" "$out"
shasum -a 256 "$out"
