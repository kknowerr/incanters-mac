#!/bin/bash
# Make local shortcuts without copying any of the game's assets.
set -eu
cd "$(dirname "$0")/.."
mkdir -p .build
for mode in Launcher Direct; do
    name=Incanters
    script=launch
    if [[ "$mode" = Direct ]]; then
        name='Incanters Direct'
        script=launch-direct
    fi
    app=".build/$name.app"
    mkdir -p "$app/Contents/MacOS"
    cp "shortcuts/$mode.plist" "$app/Contents/Info.plist"
    install -m 755 "scripts/$script" "$app/Contents/MacOS/Incanters"
    codesign --force --sign - "$app"
    codesign --verify --strict "$app"
    printf 'Created %s\n' "$app"
done
