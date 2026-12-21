#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
source scripts/toolchain.sh
swiftc "${flags[@]}" -module-name WidgetGallery "${views[@]}" Tests/Sheet.swift -o build/gallery
./build/gallery
printf '%s\n' "build/PowerSankey-styles.png" "build/PowerSankey-layout.png"
