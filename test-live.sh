#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
source scripts/toolchain.sh
if [[ ! -f build/obj/provider ]]; then
  echo "Run ./build.sh first." >&2
  exit 1
fi
if [[ "$(cat build/obj/provider)" == local ]]; then
  objects=(build/obj/Local.o -lIOReport)
else
  objects=(build/obj/{Bridge,Sampler,PowerFlow,Localization}.o)
  swiftc "${flags[@]}" -import-objc-header Source/Bridge.h -framework IOKit -module-name PowerFlowWidget \
    Source/{Power,Freshness,Configuration,Readings}.swift Tests/Live.swift \
    "${objects[@]}" -o build/test-live
  ./build/test-live
fi
swiftc "${flags[@]}" -import-objc-header Source/Bridge.h -framework IOKit -module-name LinkedSamplerTests \
  "${views[@]}" Live/{TileSize,Surface,Sampler}.swift Tests/LinkedSamplerTests.swift \
  "${objects[@]}" -o build/test-linked-sampler
./build/test-linked-sampler
