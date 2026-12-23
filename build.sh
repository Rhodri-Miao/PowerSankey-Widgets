#!/bin/bash
set -euo pipefail
if [[ $# -gt 2 || ( $# -eq 2 && "$2" != --classic ) || ( $# -gt 0 && "$1" == --classic ) ]]; then
  echo "Usage: ./build.sh  |  ./build.sh --fetch|SOURCE_ZIP [--classic]" >&2
  exit 2
fi
source_zip="${1:-}"
if [[ -n "$source_zip" && "$source_zip" != --fetch && "$source_zip" != /* ]]; then source_zip="$PWD/$source_zip"; fi
cd "$(dirname "$0")"
source scripts/toolchain.sh
if [[ -z "$source_zip" ]]; then
  sources=(Telemetry/Local.m)
  notice=THIRD-PARTY-NOTICES.txt
  provider=local
else
  python3 scripts/upstream.py "$source_zip"
  sources=(build/vendor/Sensors/{Sampler,PowerFlow,Localization}.m Source/Bridge.m)
  notice=build/vendor/THIRD-PARTY-NOTICES.txt
  provider=upstream
fi
mkdir -p build/obj build/Branches.iconset
# Package into a fresh directory so changing modes cannot leave an old executable behind.
dest="build/PowerSankey Widgets.app"
stage="$(mktemp -d build/package.XXXXXX)"
app="$stage/new.bundlebackup"
ext="$app/Contents/PlugIns/PowerFlowWidget.appex"
mode="${2:---linked}"
python3 scripts/metadata.py "$app" 3 "$mode"
for target_dir in "$app" "$ext"; do
  cp LICENSE CREDITS.md "$notice" "$target_dir/Contents/Resources/"
done

swiftc "${flags[@]}" Source/{Power,BranchTree,BranchInk}.swift scripts/Icon.swift -o build/icon
./build/icon
iconutil -c icns build/Branches.iconset -o "$app/Contents/Resources/Branches.icns"

objects=()
for src in "${sources[@]}"; do
  object="build/obj/$(basename "$src" .m).o"
  clang -target "$target" -isysroot "$sdk" -ISource -Ibuild/vendor -fobjc-arc -O2 -c "$src" -o "$object"
  objects+=("$object")
done
sensors=(-import-objc-header Source/Bridge.h -framework IOKit "${objects[@]}")
if [[ $provider == local ]]; then sensors+=(-lIOReport); fi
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
echo "$provider" > build/obj/provider
echo "Local build ready ($mode, $provider): $dest"
