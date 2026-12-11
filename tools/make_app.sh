#!/bin/sh
# Turns a published folder (the editor, nova68-asm and nova68-convert for osx-arm64)
# into Nova68.app, with the icon. The drive, HD (NovaOS and the examples), goes beside the
# app: the editor and the machine look for it in the folders above their own.
#   tools/make_app.sh <published folder> <folder for Nova68.app> <version>
set -e
src="$1"; out="$2"; version="$3"
here="$(cd "$(dirname "$0")" && pwd)"
app="$out/Nova68.app"
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp -R "$src"/. "$app/Contents/MacOS/"
cp "$here/icon/Nova68.icns" "$app/Contents/Resources/"
cat > "$app/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>Nova 68</string>
  <key>CFBundleDisplayName</key><string>Nova 68</string>
  <key>CFBundleIdentifier</key><string>io.github.mrskutt.nova68</string>
  <key>CFBundleExecutable</key><string>Nova68</string>
  <key>CFBundleIconFile</key><string>Nova68</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$version</string>
  <key>CFBundleVersion</key><string>$version</string>
  <key>LSMinimumSystemVersion</key><string>12.0</string>
  <key>LSApplicationCategoryType</key><string>public.app-category.developer-tools</string>
  <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
PLIST
# The whole bundle signed again (ad hoc): the executable carries only .NET's signature,
# made for a lone file, and macOS calls such an app "damaged"
codesign --force --deep --sign - "$app"
codesign --verify --deep --strict "$app"
echo "$app made"
