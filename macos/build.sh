#!/bin/bash
# 仅依赖 macOS 命令行开发工具。固定官方 VLCKit 版本和校验值。
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p .build
archive=.build/VLCKit.tar.xz
package=".build/VLCKit - binary package"
lib="$package/VLCKit.xcframework/macos-arm64_x86_64"
url=https://download.videolan.org/pub/cocoapods/prod/VLCKit-3.7.3-319ed2c0-79128878.tar.xz
if [[ ! -f "$archive" ]]; then
    curl -fLS --retry 2 "$url" -o "$archive.part"
    mv "$archive.part" "$archive"
fi
echo "019afdae4e2e2d0f3ac325fac8f7ba0af25dca70b9d157df7d60db88e0be8e5d  $archive" | shasum -a 256 -c -
if [[ ! -f "$lib/VLCKit.framework/Headers/VLCKit.h" ]]; then
    tar -xf "$archive" -C .build
fi

bundle=.build/CamBar.app
app="$bundle/Contents"
kit="$app/Frameworks/VLCKit.framework"
mkdir -p "$app"/{MacOS,Resources,Frameworks}
cp Info.plist "$app/"
cp "$package/COPYING.txt" "$app/Resources/VLCKit-COPYING.txt"
mkdir -p "$kit/Versions/A"
cp -R "$lib/VLCKit.framework/Resources/" "$kit/Versions/A/Resources"
ln -sfn A "$kit/Versions/Current"
ln -sfn Versions/Current/Resources "$kit/Resources"
ln -sfn Versions/Current/VLCKit "$kit/VLCKit"
lipo "$lib/VLCKit.framework/VLCKit" -thin "$(uname -m)" -output "$kit/Versions/A/VLCKit"
codesign --force --sign - "$kit"

flags=(-module-cache-path .build/cache -target "$(uname -m)-apple-macos14.0")
clang -mmacosx-version-min=14 -O2 -fobjc-arc -fno-modules -F"$lib" -c Sources/Video.m -o .build/Video.o
swiftc "${flags[@]}" -O -import-objc-header Sources/Video.h Sources/*.swift .build/Video.o -o "$app/MacOS/CamBar"
swiftc "${flags[@]}" Icon.swift -o .build/icon
.build/icon
iconutil -c icns .build/CamBar.iconset -o "$app/Resources/CamBar.icns"
codesign --force --sign - "$bundle"
codesign --verify --deep --strict "$bundle"
target=../CamBar.app
if [[ -e "$target" ]]; then
    if [[ ! -f "$target/Contents/Info.plist" || "$(plutil -extract CFBundleIdentifier raw -o - "$target/Contents/Info.plist")" != local.cambar.viewer ]]; then
        echo "同名应用不是 CamBar，已保留。"
        exit 1
    fi
    mv "$target" ".build/previous-$$.app"
fi
mv "$bundle" "$target"
echo "构建完成：$(dirname "$PWD")/CamBar.app"
