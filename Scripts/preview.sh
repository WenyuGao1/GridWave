#!/bin/bash
# Build the public preview without a personal signing identity or shared app group.
set -euo pipefail
cd "$(dirname "$0")/.."
out="$PWD/.build/Preview"
xcodebuild -project GridWave.xcodeproj -scheme GridWave -destination 'platform=macOS' \
  -configuration Release -derivedDataPath "$out" -jobs 3 \
  GRIDWAVE_BUNDLE_ID=com.wenyugao.GridWave DEVELOPMENT_TEAM= CODE_SIGN_IDENTITY=- \
  CODE_SIGN_ENTITLEMENTS=Distribution/Preview.entitlements \
  CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO SWIFT_ACTIVE_COMPILATION_CONDITIONS=GRIDWAVE_PREVIEW \
  GCC_GENERATE_DEBUGGING_SYMBOLS=NO DEBUG_INFORMATION_FORMAT= OTHER_LDFLAGS="-Xlinker -S" \
  ARCHS="arm64 x86_64" ONLY_ACTIVE_ARCH=NO build
app="$out/Build/Products/Release/GridWave.app"
codesign --verify --deep --strict --verbose=2 "$app"
for bundle in "$app" "$app/Contents/PlugIns/GridWaveWidget.appex"; do
  archs=$(lipo -archs "$bundle/Contents/MacOS/$(plutil -extract CFBundleExecutable raw "$bundle/Contents/Info.plist")")
  [[ " $archs " == *" arm64 "* && " $archs " == *" x86_64 "* ]]
  codesign -d --entitlements :- "$bundle" 2>/dev/null | python3 -c 'import plistlib,sys; assert plistlib.loads(sys.stdin.buffer.read()) == plistlib.load(open("Distribution/Preview.entitlements","rb"))'
done
echo "$app"
