#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
app="$PWD/build/菜鱼小助手.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
python3 artwork.py "$app/Contents/Resources"
cp Info.plist "$app/Contents/Info.plist"
xcrun swiftc -target "$(uname -m)-apple-macosx13.0" -O Sources/FanSMC.swift Helper/main.swift -o "$app/Contents/MacOS/FanSession"
codesign --force --sign - "$app/Contents/MacOS/FanSession"
xcrun swiftc -target "$(uname -m)-apple-macosx13.0" -O -parse-as-library Sources/*.swift -o "$app/Contents/MacOS/Caiyu"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
echo "$app"
