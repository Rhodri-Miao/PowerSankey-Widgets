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
  pid="$(pgrep -f '^/Applications/PowerSankey Widgets[.]app/Contents/MacOS/PowerSankey(Widgets|Live)( |$)' || :)"
  if [[ -n "$pid" ]]; then
    if [[ "$pid" == *$'\n'* ]]; then echo "Quit the running copies of PowerSankey Widgets and try again." >&2; exit 1; fi
    kill -TERM "$pid"
    for i in {1..30}; do
      if ! kill -0 "$pid" 2>/dev/null; then break; fi
      sleep .1
    done
    if kill -0 "$pid" 2>/dev/null; then echo "Please quit the existing app and try again." >&2; exit 1; fi
  fi
  mv "$app" "$prev/previous.bundlebackup"
fi
if ! mv "$prev/new.bundlebackup" "$app";then
  if [[ -d "$prev/previous.bundlebackup" && ! -e "$app" ]];then mv "$prev/previous.bundlebackup" "$app";fi
  exit 1
fi
codesign --verify --deep --strict "$app"
open -g "$app" --args --background
sleep 1
pluginkit -a "$app/$ext"
sleep 1
pluginkit -mAvvv -i io.github.rhodri-miao.PowerSankeyWidgets.Flow
