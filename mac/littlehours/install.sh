#!/bin/sh
# Puts the screen saver that build.sh has made among one's own. An older one goes to the Trash.
set -e
cd "$(dirname "$0")"; own="${HOME:?}/Library/Screen Savers"; mkdir -p "$own"
[ -d "$own/Little Hours.saver" ] && mv "$own/Little Hours.saver" "$HOME/.Trash/Little Hours $(date +%Y-%m-%d\ %H.%M.%S).saver"
cp -Rc "build/Little Hours.saver" "$own/"                                          # (-c: a clone, that takes no room of its own)
echo "Installed. Choose Little Hours in System Settings, Wallpaper or Screen Saver."
