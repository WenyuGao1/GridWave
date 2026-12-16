#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mode=${1:-Release}
action=${2:-build}
xcodebuild -project GridWave.xcodeproj -scheme GridWave -destination 'platform=macOS' -configuration "$mode" -derivedDataPath "$PWD/.build/Xcode" -jobs 3 "$action"

