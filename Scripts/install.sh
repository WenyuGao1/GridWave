#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ ${1:-} != "--built" ]]; then Scripts/build.sh Release; fi
bundle="$PWD/.build/Xcode/Build/Products/Release/GridWave.app"
target="$HOME/Applications/GridWave.app"
verify_gridwave() {
    local path="$1" extension="$1/Contents/PlugIns/${2:-GridWave}Widget.appex"
    codesign --verify --deep --strict --verbose=2 "$path" || return 1
    codesign --verify --strict "$extension" || return 1
    [[ $(plutil -extract CFBundleIdentifier raw "$path/Contents/Info.plist") == com.wenyugao.GridPulse ]] || return 1
    [[ $(plutil -extract CFBundleIdentifier raw "$extension/Contents/Info.plist") == com.wenyugao.GridPulse.Widget ]] || return 1
    [[ $(plutil -extract NSExtension.NSExtensionPointIdentifier raw "$extension/Contents/Info.plist") == com.apple.widgetkit-extension ]] || return 1
    for component in "$path" "$extension"; do
        codesign -d --entitlements - "$component" 2>&1 | grep 'MFT37D6L3R.com.wenyugao.GridPulse' || return 1
        codesign -dv "$component" 2>&1 | grep 'TeamIdentifier=MFT37D6L3R' || return 1
    done
}
verify_gridwave "$bundle"
mkdir -p "$HOME/Applications"
if pgrep -x GridPulse >/dev/null || pgrep -x GridWave >/dev/null; then
    echo 'Quit the running copy of GridPulse or GridWave first.'
    exit 1
fi
previous=GridWave
if [[ ! -e "$target" && -d "$HOME/Applications/GridPulse.app" ]]; then
    previous=GridPulse
fi
old="$HOME/Applications/$previous.app"
aliasPath="$HOME/Desktop/$previous"
newAlias="$HOME/Desktop/GridWave"
if [[ -L "$target" || -L "$newAlias" || -L "$old" || -L "$aliasPath" ]]; then
    echo 'Unexpected symbolic link at installation path.'
    exit 1
fi
if [[ -e "$newAlias" && ! -e "$target" ]]; then
    echo 'Existing desktop item kept. Cannot create GridWave alias.'
    exit 1
fi
if [[ -e "$old" ]]; then
    verify_gridwave "$old" "$previous"
    backup="$PWD/.build/Backup-$(date +%Y%m%d-%H%M%S)"
    mkdir "$backup"
    if [[ -e "$aliasPath" ]]; then
        if [[ "$previous" == GridPulse ]]; then
            xcrun swift Scripts/Alias.swift --verify-legacy
        else
            xcrun swift Scripts/Alias.swift
        fi
        mv "$aliasPath" "$backup/previous.alias"
    fi
    if ! mv "$old" "$backup/$previous.previous"; then
        if [[ -f "$backup/previous.alias" ]]; then mv "$backup/previous.alias" "$aliasPath"; fi
        exit 1
    fi
fi
# Refresh the directory timestamp so macOS re-reads the installed icon.
if ! ditto "$bundle" "$target" || ! touch -cm "$target" || ! verify_gridwave "$target" || ! xcrun swift Scripts/Alias.swift; then
    if [[ -e "$target" ]]; then mv "$target" "$PWD/.build/Failed-$(date +%s)"; fi
    if [[ -n ${backup:-} ]]; then mv "$backup/$previous.previous" "$old"; fi
    if [[ -n ${backup:-} && -f "$backup/previous.alias" && ! -e "$aliasPath" ]]; then mv "$backup/previous.alias" "$aliasPath"; fi
    exit 1
fi
open "$target"
pluginkit -m -A -D -v -i com.wenyugao.GridPulse.Widget
