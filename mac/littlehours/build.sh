#!/bin/sh
# Builds "Little Hours.app" and the screen saver "Little Hours.saver" into build/. The village itself comes from the tool, once:
#   dotnet run -c Release tools/assets/examples/asm/littlehours/make_village.cs fine winter spring-bare spring summer autumn autumn-bare
# What the tool writes (.fine) is packed here (.village), two thirds as large; the .fine files are not needed after that.
set -e
cd "$(dirname "$0")"; app="build/Little Hours.app"; saver="build/Little Hours.saver"; texts=../../HD/examples/asm/littlehours
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources/village" "$saver/Contents/MacOS" "$saver/Contents/Resources/village"
swiftc -O -swift-version 5 -o "$app/Contents/MacOS/Little Hours" village/*.swift app/*.swift
swiftc -O -swift-version 5 -module-name LittleHours -parse-as-library -emit-library -Xlinker -bundle -o "$saver/Contents/MacOS/Little Hours" village/*.swift saver/*.swift
for scene in winter spring-bare spring summer autumn autumn-bare; do
  if [ "build/$scene.fine" -nt "build/$scene.village" ]; then "$app/Contents/MacOS/Little Hours" --pack "build/$scene.fine" "build/$scene.village"; fi
done
[ -f build/winter.village ] || { echo "make the village first: see above"; exit 1; }
cp app/Info.plist "$app/Contents/"; cp "app/Little Hours.icns" "$app/Contents/Resources/"; cp saver/Info.plist "$saver/Contents/"; cp saver/thumbnail.png saver/thumbnail@2x.png "$saver/Contents/Resources/"
for to in "$app" "$saver"; do
  into="$to/Contents/Resources/village"; cp village/shaders.metal $texts/village.txt $texts/winter.txt $texts/spring.txt $texts/summer.txt $texts/autumn.txt "$into/"
  for f in build/*.village; do ln -f "$f" "$into/"; done; codesign --force -s - "$to" 2>/dev/null; echo "$to"
done
