#!/bin/sh
# Builds "Little Hours.app" into build/. The village itself comes from the tool, once:
#   dotnet run -c Release tools/assets/examples/asm/littlehours/make_village.cs fine winter spring-bare spring summer autumn autumn-bare
set -e
cd "$(dirname "$0")"; app="build/Little Hours.app"; texts=../../HD/examples/asm/littlehours
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources/village"
swiftc -O -swift-version 5 -o "$app/Contents/MacOS/Little Hours" *.swift
[ -f build/winter.fine ] || { echo "make the village first: see above"; exit 1; }
cp Info.plist "$app/Contents/"; cp shaders.metal $texts/village.txt $texts/winter.txt $texts/spring.txt $texts/summer.txt $texts/autumn.txt "$app/Contents/Resources/village/"
for f in build/*.fine; do ln -f "$f" "$app/Contents/Resources/village/"; done
codesign --force -s - "$app" 2>/dev/null; echo "$app"
