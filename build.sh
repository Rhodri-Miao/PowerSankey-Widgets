#!/bin/bash
set -euo pipefail
if [[ $# -lt 1 || $# -gt 2 || ( $# -eq 2 && "$2" != --classic ) ]]; then
  echo "Usage: ./build.sh --fetch|SOURCE_ZIP [--classic]" >&2
  exit 2
fi
source_zip="$1"
if [[ "$source_zip" != --fetch && "$source_zip" != /* ]]; then source_zip="$PWD/$source_zip"; fi
cd "$(dirname "$0")"
source scripts/toolchain.sh
python3 scripts/upstream.py "$source_zip"
mkdir -p build/obj build/Branches.iconset
# Package into a fresh directory so changing modes cannot leave an old executable behind.
dest="build/PowerSankey Widgets.app"
stage="$(mktemp -d build/package.XXXXXX)"
app="$stage/new.bundlebackup"
ext="$app/Contents/PlugIns/PowerFlowWidget.appex"
mode="${2:---linked}"
python3 scripts/metadata.py "$app" 2 "$mode"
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
sensors=(-import-objc-header Source/Bridge.h -framework IOKit "${objects[@]}")
if [[ "$mode" == --linked ]]; then
  # Keep the configuration intent in the extension. The host receives display options only.
  swiftc "${flags[@]}" -application-extension -module-name PowerFlowWidget "${views[@]}" \
    Source/Configuration.swift Live/TileSize.swift Linked/Link.swift LiveWidget/Anchor.swift \
    -Xlinker -e -Xlinker _NSExtensionMain -o "$ext/Contents/MacOS/PowerFlowWidget"
  swiftc "${flags[@]}" -D HOST_ONLY -module-name PowerSankeyLive "${views[@]}" "${sensors[@]}" \
    Live/{Surface,TileSize,Plate,Sampler}.swift Linked/*.swift -o "$app/Contents/MacOS/PowerSankeyLive"
else
  swiftc "${flags[@]}" -application-extension -module-name PowerFlowWidget "${views[@]}" "${sensors[@]}" \
    Source/Configuration.swift Source/Readings.swift Source/Widget.swift \
    -Xlinker -e -Xlinker _NSExtensionMain -o "$ext/Contents/MacOS/PowerFlowWidget"
  swiftc "${flags[@]}" -module-name PowerSankeyWidgets "${views[@]}" "${sensors[@]}" \
    Source/RefreshHost.swift Source/Host.swift -o "$app/Contents/MacOS/PowerSankeyWidgets"
fi
codesign -f -s - --entitlements Widget.entitlements "$ext"
codesign -f -s - "$app"
codesign --verify --deep --strict "$app"
if [[ -e "$dest" || -L "$dest" ]]; then mv "$dest" "$stage/previous.bundlebackup"; fi
mv "$app" "$dest"
rmdir "$stage" 2>/dev/null || true
echo "Local build ready ($mode): $dest"
