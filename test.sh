#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
source scripts/toolchain.sh
swiftc "${flags[@]}" -module-name WidgetTests "${views[@]}" \
  Source/Configuration.swift Tests/Preview.swift -o build/test-preview
./build/test-preview
