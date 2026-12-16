#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
preview=0
case "${1:-}" in
    --pond-preview) preview=1 ;;
    '') ;;
    *) printf '用法：%s [--pond-preview]\n' "$0" >&2; exit 2 ;;
esac
if [[ $preview == 1 ]]; then
    app="$PWD/build/菜鱼键盘工作台预览.app"
else
    app="$PWD/build/菜鱼 Mac 小助手.app"
fi
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
python3 artwork.py "$app/Contents/Resources"
cp Info.plist "$app/Contents/Info.plist"
if [[ $preview == 1 ]]; then
    plist="$app/Contents/Info.plist"
    plutil -replace CFBundleIdentifier -string io.github.cykx-ok.caiyu-mac.pond-preview "$plist"
    plutil -replace CFBundleName -string '菜鱼键盘工作台预览' "$plist"
    plutil -replace CFBundleDisplayName -string '菜鱼键盘工作台预览' "$plist"
    plutil -replace LSUIElement -bool NO "$plist"
    plutil -remove NSPasteboardUsageDescription "$plist"
else
    xcrun swiftc -target "$(uname -m)-apple-macosx13.0" -O Sources/FanSMC.swift Helper/main.swift -o "$app/Contents/MacOS/FanSession"
    codesign --force --sign - "$app/Contents/MacOS/FanSession"
fi
xcrun swiftc -target "$(uname -m)-apple-macosx13.0" -O -parse-as-library Sources/*.swift -o "$app/Contents/MacOS/Caiyu"
codesign --force --sign - "$app"
codesign --verify --deep --strict "$app"
echo "$app"
