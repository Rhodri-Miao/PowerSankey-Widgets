# Sourced by the three entry points, from the repository root.
mkdir -p build
sdk="$(xcrun --sdk macosx --show-sdk-path)"
target="arm64-apple-macosx15.0"
flags=(-O -target "$target" -sdk "$sdk" -swift-version 5 -parse-as-library
       -framework SwiftUI -framework AppKit -framework WidgetKit -framework AppIntents)
# Work around duplicate SwiftBridging module declarations in some CLT builds.
# The overlay only applies to these compiler calls.
dir=/Library/Developer/CommandLineTools/usr/include/swift
if [[ -e "$dir/bridging.modulemap" ]] && grep -qs "module SwiftBridging" "$dir/module.modulemap"; then
  touch build/empty
  python3 - "$dir" <<'PY'
import json, pathlib, sys
build = pathlib.Path("build").resolve()
root = {"type": "file", "name": sys.argv[1] + "/module.modulemap",
        "external-contents": str(build / "empty")}
(build / "overlay.yaml").write_text(json.dumps({"version": 0, "roots": [root]}))
PY
  flags+=(-vfsoverlay "$PWD/build/overlay.yaml" -Xcc -ivfsoverlay -Xcc "$PWD/build/overlay.yaml")
fi
views=(Source/Power.swift Source/Freshness.swift Source/Face.swift Source/Diagram.swift
       Source/BranchTree.swift Source/BranchInk.swift)
