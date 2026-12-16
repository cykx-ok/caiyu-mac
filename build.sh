#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
preview=0
case "${1:-}" in
    --pond-preview) preview=1 ;;
    '') ;;
    *) printf '用法：%s [--pond-preview]\n' "$0" >&2; exit 2 ;;
esac
arch="${CAIYU_ARCH:-$(uname -m)}"
case "$arch" in
    arm64|x86_64) ;;
    *) printf '不支持的架构：%s（可用 arm64 或 x86_64）\n' "$arch" >&2; exit 2 ;;
esac
out_dir="${CAIYU_OUT_DIR:-$PWD/build}"
mkdir -p "$out_dir"
if [[ $preview == 1 ]]; then
    app="$out_dir/菜鱼键盘记录预览.app"
else
    app="$out_dir/菜鱼 Mac 小助手.app"
fi
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
python3 artwork.py "$app/Contents/Resources"
cp Info.plist "$app/Contents/Info.plist"
if [[ $preview == 1 ]]; then
    plist="$app/Contents/Info.plist"
    plutil -replace CFBundleIdentifier -string io.github.cykx-ok.caiyu-mac.pond-preview "$plist"
    plutil -replace CFBundleName -string '菜鱼键盘记录预览' "$plist"
    plutil -replace CFBundleDisplayName -string '菜鱼键盘记录预览' "$plist"
    plutil -replace LSUIElement -bool NO "$plist"
    plutil -remove NSPasteboardUsageDescription "$plist"
else
    xcrun swiftc -target "$arch-apple-macosx13.0" -O Sources/FanSMC.swift Helper/main.swift -o "$app/Contents/MacOS/FanSession"
    codesign --force --sign - "$app/Contents/MacOS/FanSession"
fi
obj_dir="$out_dir/.obj-$arch"
mkdir -p "$obj_dir"
xcrun clang -fobjc-arc -target "$arch-apple-macosx13.0" -c Sources/MenuBarVisibilityShim.m -o "$obj_dir/MenuBarVisibilityShim.o"
xcrun swiftc -target "$arch-apple-macosx13.0" -O -parse-as-library -import-objc-header Sources/MenuBarVisibilityShim.h Sources/*.swift "$obj_dir/MenuBarVisibilityShim.o" -o "$app/Contents/MacOS/Caiyu"
codesign --force --sign - "$app"
codesign --verify --deep --strict "$app"
echo "$app"
