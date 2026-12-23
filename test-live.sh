#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
source scripts/toolchain.sh
if [[ ! -f build/obj/Sampler.o ]]; then
  echo "Run ./build.sh with the upstream source first." >&2
  exit 1
fi
swiftc "${flags[@]}" -import-objc-header Source/Bridge.h -framework IOKit -module-name PowerFlowWidget \
  Source/{Power,Freshness,Configuration,Readings}.swift Tests/Live.swift \
  build/obj/{Bridge,Sampler,PowerFlow,Localization}.o -o build/test-live
./build/test-live
swiftc "${flags[@]}" -import-objc-header Source/Bridge.h -framework IOKit -module-name LinkedSamplerTests \
  "${views[@]}" Live/{TileSize,Surface,Sampler}.swift Tests/LinkedSamplerTests.swift \
  build/obj/{Bridge,Sampler,PowerFlow,Localization}.o -o build/test-linked-sampler
./build/test-linked-sampler
