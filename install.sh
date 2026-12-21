#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
app="/Applications/PowerSankey Widgets.app"
src="build/PowerSankey Widgets.app"
ext="Contents/PlugIns/PowerFlowWidget.appex"
check_identity(){
  [[ ! -L "$1" && "$(plutil -extract CFBundleIdentifier raw "$1/Contents/Info.plist")" == io.github.rhodri-miao.PowerSankeyWidgets ]] || {
    echo "Unrecognized application at $1. Installation stopped." >&2
    exit 1
  }
}
check_identity "$src"
codesign --verify --deep --strict "$src"
if [[ -e "$app" || -L "$app" ]]; then check_identity "$app"; fi
prev=$(mktemp -d build/archive.XXXXXX)
ditto "$src" "$prev/new.bundlebackup"
if [[ -e "$app" ]];then
  pid="$(pgrep -f '^/Applications/PowerSankey Widgets.app/Contents/MacOS/PowerSankeyWidgets( --background)?$' || :)"
  if [[ -n "$pid" ]]; then kill -TERM "$pid"; sleep .45; fi
  mv "$app" "$prev/previous.bundlebackup"
fi
if ! mv "$prev/new.bundlebackup" "$app";then
  if [[ -d "$prev/previous.bundlebackup" && ! -e "$app" ]];then mv "$prev/previous.bundlebackup" "$app";fi
  exit 1
fi
codesign --verify --deep --strict "$app"
open "$app" --args --background
sleep 1
pluginkit -a "$app/$ext"
sleep 1
pluginkit -mAvvv -i io.github.rhodri-miao.PowerSankeyWidgets.Flow
