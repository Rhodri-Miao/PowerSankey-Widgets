#!/bin/bash
set -euo pipefail
if [[ $# -ne 1 ]]; then
  echo "Usage: ./build.sh --fetch  |  ./build.sh /path/to/PowerSankey-1.0.1-Source.zip" >&2
  exit 2
fi
source_zip="$1"
if [[ "$source_zip" != --fetch && "$source_zip" != /* ]]; then source_zip="$PWD/$source_zip"; fi
cd "$(dirname "$0")"
source scripts/toolchain.sh
python3 scripts/upstream.py "$source_zip"
mkdir -p build/obj build/Branches.iconset
app="build/PowerSankey Widgets.app"
ext="$app/Contents/PlugIns/PowerFlowWidget.appex"
python3 scripts/metadata.py "$app" 1
for target_dir in "$app" "$ext"; do
  cp LICENSE CREDITS.md build/vendor/THIRD-PARTY-NOTICES.txt "$target_dir/Contents/Resources/"
done

swiftc "${flags[@]}" Source/{Power,BranchTree,BranchInk}.swift scripts/Icon.swift -o build/icon
./build/icon
iconutil -c icns build/Branches.iconset -o "$app/Contents/Resources/Branches.icns"

objects=()
for src in build/vendor/Sensors/{Sampler,PowerFlow,Localization}.m Source/Bridge.m; do
  object="build/obj/$(basename "$src" .m).o"
  clang -target "$target" -isysroot "$sdk" -Ibuild/vendor -fobjc-arc -O2 -c "$src" -o "$object"
  objects+=("$object")
done
flags+=(-import-objc-header Source/Bridge.h -framework IOKit)
swiftc "${flags[@]}" -application-extension -module-name PowerFlowWidget "${views[@]}" \
  "${objects[@]}" Source/Configuration.swift Source/Widget.swift \
  -Xlinker -e -Xlinker _NSExtensionMain -o "$ext/Contents/MacOS/PowerFlowWidget"
swiftc "${flags[@]}" -module-name PowerSankeyWidgets "${views[@]}" \
  "${objects[@]}" Source/Host.swift -o "$app/Contents/MacOS/PowerSankeyWidgets"
codesign -f -s - --entitlements Widget.entitlements "$ext"
codesign -f -s - "$app"
codesign --verify --deep --strict "$app"
echo "Local build ready: $app"
