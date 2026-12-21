#!/bin/zsh
set -euo pipefail
cd "${0:A:h}"
mkdir -p Spice.app/Contents/MacOS
mkdir -p Spice.app/Contents/Resources
cp Sources/Fonts/{Literata_18pt-Regular.ttf,OFL-Literata.md} Spice.app/Contents/Resources/
cp Sources/Info.plist Spice.app/Contents/Info.plist
swiftc -module-cache-path /tmp/spice-module-cache Sources/Spice.swift -o Spice.app/Contents/MacOS/Spice -framework Cocoa -framework SwiftUI -O
xattr -cr Spice.app
codesign --force --sign - Spice.app
