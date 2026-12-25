#!/bin/sh
# Puts the screen saver and the app that build.sh has made among one's own. Older ones go to the Trash.
set -e
cd "$(dirname "$0")"; then=$(date +%Y-%m-%d\ %H.%M.%S)
put() {                                                                             # (what, where)
  mkdir -p "$2"; if [ -d "$2/$1" ]; then mv "$2/$1" "${HOME:?}/.Trash/${1%.*} $then.${1##*.}"; fi
  cp -Rc "build/$1" "$2/"; echo "$2/$1"                                              # (-c: a clone, that takes no room of its own)
}
put "Little Hours.saver" "${HOME:?}/Library/Screen Savers"; put "Little Hours.app" "${HOME:?}/Applications"
echo "The screen saver is chosen in System Settings. The app has the village in a window; Cmd-D puts it on the desktop."
