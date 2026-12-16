#!/bin/zsh
# Export review images only. Xcode compiles the .icon for the signed app.
set -eu
cd "$(dirname "$0")/.."
tool="$(xcode-select -p)/../Applications/Icon Composer.app/Contents/Executables/ictool"
out="$PWD/.build/IconStudy/composer"
mkdir -p "$out"
for appearance in Default Dark TintedLight TintedDark ClearLight ClearDark; do
    "$tool" "$PWD/Resources/AppIcon.icon" --export-preview macOS "$appearance" 256 256 1 -45 "$out/$appearance.png"
    test -s "$out/$appearance.png"
done
echo "Icon Composer previews saved under $out"
