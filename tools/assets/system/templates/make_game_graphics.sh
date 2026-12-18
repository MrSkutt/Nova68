#!/bin/sh
# The game template's pictures: drawn as PNG (Basic's), then each made a .n68i (the assembler's), its
# colours from a place of its own in the palette: the ship from 16, the star 32, the rock 48, the explosion 64.
cd "$(dirname "$0")/../../../.." || exit 1
python3 tools/assets/system/templates/make_game_graphics.py || exit 1
G=HD/system/templates/Game
for p in "ship 16" "star 32" "rock 48" "boom 64"; do
  set -- $p
  png=$(ls "$G"/"$1"_W16_H16_B*.png)
  dotnet run --project src/Nova68.Convert -- "$png" "$G/$1.n68i" --format 8 --first "$2" --frame 16x16 || exit 1
done
