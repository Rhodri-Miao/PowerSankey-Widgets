#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
source scripts/toolchain.sh
swiftc "${flags[@]}" -module-name WidgetTests "${views[@]}" \
  Source/Configuration.swift Tests/FreshnessTests.swift Tests/Preview.swift -o build/test-preview
./build/test-preview
swiftc "${flags[@]}" -module-name DesktopTests "${views[@]}" \
  -D HOST_ONLY Live/TileSize.swift Linked/Link.swift Live/Plate.swift Live/Surface.swift Tests/DesktopTests.swift -o build/test-desktop
./build/test-desktop
swiftc "${flags[@]}" -module-name LinkTests Source/{Power,Freshness,Configuration}.swift Live/TileSize.swift \
  Live/Plate.swift Linked/Link.swift Linked/Target.swift Tests/LinkTests.swift -o build/test-link
./build/test-link
clang -target "$target" -isysroot "$sdk" -ISource -fobjc-arc -Wall -Werror -O2 \
  -framework Foundation -framework IOKit -lIOReport Tests/TelemetryTests.m -o build/test-telemetry
./build/test-telemetry
