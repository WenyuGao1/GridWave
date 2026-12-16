#!/bin/bash
# Requires ds-store 1.3.1 and mac-alias 2.2.2 for Finder layout.
set -euo pipefail
cd "$(dirname "$0")/.."
app="$PWD/.build/Preview/Build/Products/Release/GridWave.app"
codesign --verify --strict --deep "$app"
[[ "$(plutil -extract CFBundleIdentifier raw "$app/Contents/Info.plist")" == com.wenyugao.GridWave ]]
version=$(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist")
work=$(mktemp -d "$PWD/.build/package.XXXXXXXX")
volume="$work/disk"
mkdir -p "$volume"
image="GridWave-$version-macOS-universal.dmg"
hdiutil create -quiet -size 64m -fs HFS+ -volname GridWave "$work/stage.dmg"
hdiutil attach -quiet -nobrowse -noautoopen -mountpoint "$volume" "$work/stage.dmg"
trap 'hdiutil detach -quiet "$volume"' EXIT
ditto --noextattr --noqtn --norsrc "$app" "$volume/GridWave.app"
ln -s /Applications "$volume/Applications"
mkdir "$volume/.background"
cp Distribution/Install.png "$volume/.background/Install.png"
python3 Distribution/layout.py "$volume"
codesign --verify --strict --deep "$volume/GridWave.app"
hdiutil detach -quiet "$volume"
trap - EXIT
hdiutil convert -quiet "$work/stage.dmg" -format UDZO -imagekey zlib-level=9 -o "$work/$image"
cd "$work"
hdiutil verify -quiet "$image"
shasum -a 256 "$image" > SHA256SUMS.txt
echo "$work/$image"
cat SHA256SUMS.txt
