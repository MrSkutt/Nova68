# Graphics, sprites and tiles

## Screens and double buffering

| Command | Does |
|---|---|
| `SCREEN width, height` | The resolution: `320, 180`, `640, 360` (the start) or `1280, 720` in 16:9, or `320, 240` or `640, 480` in 4:3 for the old feel, all with 256 colours. The screen is cleared |
| `SCREEN WIDTH`, `SCREEN HEIGHT` | Functions: the resolution |
| `DOUBLE BUFFER` | Draws in a hidden screen from now on; `WAIT VBL` shows it and drawing goes on in the other one, so nothing flickers. That one holds the picture from two frames ago, so redraw everything each frame, for example with `CLSG` or a background first |
| `DOUBLE BUFFER OFF` | Back to drawing in the screen that is shown |

Basic prints its text itself, with the ROM's 8 × 8 font, in the screen being drawn: 40 × 22 characters in 320 × 180, 80 × 45 in 640 × 360 and 160 × 90 in 1280 × 720. So `PRINT` works in every resolution and with double buffering. With double buffering, `INPUT` and the end of the program show what has been drawn.

## Graphics

The drawing commands of AMOS Like Basic draw on the 640 × 360 screen, the same one the text is printed on, in the colour chosen with `INKG`. Colours are palette numbers 0–255: 0–15 are the text colours, 16–127 are yours to set with `PALETTE n, $RRGGBB`, and 128–255 hold the colours of the pictures (sprites and tiles). Everything is clipped at the edges. Drawing always goes to the bitmap (layer 0); a `#layer,` in front is accepted and ignored.

| Command | Does |
|---|---|
| `INKG c` | The drawing colour |
| `PLOT x, y` | A dot |
| `LINE x1, y1, x2, y2` | A line |
| `BOX x1, y1, x2, y2`, `BAR x1, y1, x2, y2` | The edge of a rectangle; a filled one (drawn by the blitter) |
| `CIRCLE x, y, r`, `ELLIPSE x, y, rx, ry` | Edges |
| `CIRCLEF x, y, r` or `CIRCLEF x, y, rx, ry` | A filled circle or ellipse |
| `FILL x, y` | Fills the area of one colour around x, y, like a paint bucket |
| `TEXT x, y, value` | Text with the ROM's 8 × 8 font (or the one `FONT` chose) at a pixel position, its letters' top at y; the background shows through |
| `CLSG` | Clears the screen to the `PAPER` colour |
| `POINT(x, y)` | The colour of a pixel, −1 outside the screen |

## Fonts

A font of your own is an `.n68f`, made with the editor's *Graphics → Font Editor* (see [the font editor](11-getting-started.md#the-font-editor)): 8 × 8, or proportional, each letter its own width, up to 16 × 32.

| Command | Does |
| --- | --- |
| `FONT LOAD n, "name.n68f"` | Font n (1–15) is the file's, read when the program is compiled, as `IMAGE LOAD`'s pictures are, so the program has it with it. An 8 × 8 font of 2048 bytes is read too |
| `FONT n` | `TEXT` draws with font n from now on, `PRINT` too if it is 8 × 8 (its letters, the ROM's for those it lacks). `FONT 0` is the ROM's again |
| `TEXT WIDTH(text$)` | A function: how wide the text is drawn with the font chosen, in pixels (to put it in the middle: `TEXT (SCREEN WIDTH - TEXT WIDTH(T$)) / 2, 40, T$`) |

A letter the font lacks is drawn as its `?` (a character past Latin-1 too). [fonts](../../HD/examples/basic/fonts.bas) has a title, a waving word and PRINT, each in a font of its own.

## Objects in three dimensions

Objects made in NovaOS's Solid (`.n68m`, see [Solid](11-getting-started.md)) are drawn in the bitmap, lit and with what is nearest in front, wherever they are and however they are turned. Solid writes a program that shows one: *Solid → Make a Program → In Basic*.

```basic
DOUBLE BUFFER ON
OBJECT LOAD 1, "ship.n68m"
REPEAT
  CLSG
  OBJECT SHOW 1, Turn, 25
  Turn = Turn + 1
  WAIT VBL
UNTIL INKEY$ = CHR$(27)
```

| Command | Does |
| --- | --- |
| `OBJECT LOAD n, "name.n68m"` | Object n (0–63) is the file's, read when the program is compiled, as `IMAGE LOAD`'s pictures are |
| `OBJECT SHOW n [, turn [, tilt [, roll]]]` | Draws it alone, as large as fits, as on a turntable: turned so many degrees, seen so much from above, and leaning on the screen |
| `OBJECT n, x, y, z [, turn [, tilt [, roll]]]` | Draws it at a place in the room, seen by the camera |
| `OBJECT CAMERA x, y, z [, turn [, tilt [, roll]]]` | Where one sees from, from now on. At first it is at 0, 0, 0 and looks along y |
| `OBJECT MIDDLE n` | The object turns round its own middle, not round Solid's 0, 0, 0 |
| `OBJECT PALETTE first, count` | The palette's colours that are the objects' and their lights', 16 to 255 unless told. The others are the program's |

The room is as Solid's, in steps of its grid: x to the right, y away and z up. What is as wide as it is far away is 720 pixels wide at 640 × 360, twice the screen's height. The angles are in degrees, and an object is rolled first, then tilted and then turned:

- *turn* goes round its upright, against the clock seen from above. At 0 one sees the front it has in Solid. For the camera: more than 0 looks to the left.
- *tilt* leans it towards its front: a ship whose nose is in front dives. The camera looks up with more than 0, and down with less.
- *roll* leans it to the side, against the clock seen from its front, as a ship does in a turn.

`CLSG` or `WAIT VBL` begins a new picture. Until then every object is in the same room: which is drawn first does not matter, and they may go through each other. Lines, texts and pictures are on top of what is drawn before them, and under what is drawn after. Sprites and tile layers are over all of it.

How quick it is depends on the faces and how much of the screen they fill. The ship in `/examples/models` (612 faces) alone goes 60 times a second at 640 × 360. [rings](../../HD/examples/basic/rings.bas), two of it round three rings, 2,900 faces together, goes 20 times a second there, and 30 at 320 × 180. Objects draw on a screen of their own, not in an app's window.

## Bobs and images

Bobs are pictures the blitter draws into the screen, as on the Amiga: any size and any number of colours, but they are part of the bitmap, so they are behind the tile layers and the sprites. They are drawn at `WAIT VBL`, and what was under them is kept and put back before the next frame, so they move over a drawn picture without wiping it out. With `DOUBLE BUFFER` each screen keeps its own.

| Command | Does |
|---|---|
| `BOB n, x, y, image [, picture]` | Bob 0–63 at x, y (its top left corner), with a picture from an image bank (`IMAGE LOAD` or `GET IMAGE`), from 0. A higher number is drawn over a lower one |
| `BOB OFF [n]` | Takes a bob away, or all of them |
| `PASTE IMAGE x, y, image [, picture]` | Draws a picture into the screen for good. `PASTE BOB` is the same |
| `GET IMAGE image, x1, y1, x2, y2` | Makes the part of the screen from x1, y1 up to (not including) x2, y2 a picture in that image bank. `GET BOB` and AMOS's `x1, y1 TO x2, y2` work too |

Colour 0 is see-through. `CLS` and `CLSG` forget what was under the bobs, as the screen is cleared anyway. Every `GET IMAGE` takes new memory, so make pictures with it at the start, not in every frame.

## Tile layers

Levels are built from tiles in the video chip's two tile layers, which it draws by itself and which scroll without any drawing. The layers, from the back:

| Layer | Is |
|---|---|
| 0 | The bitmap: drawing and text |
| 1 | Tile layer, behind |
| 2 | Tile layer, in front |

Sprites are in front of them all (see `SPRITE PRIORITY` for other orders).

| Command | Does |
|---|---|
| `SCREEN SELECT layer` | The layer the `TILE` commands work on (1 or 2) |
| `TILE LOAD "tiles.png", size [, size]` | The tileset: square tiles of 8 to 128 pixels, numbered from 0, row by row. Read when the program is compiled |
| `TILE LOAD "level.tmx" [, "layer"]` | The tileset a layer of a Tiled map uses (the first layer when none is named), its tile size and its cut (margin, spacing, a colour to see through) as Tiled has it |
| `TILE MAP width, height` | An empty map, in tiles |
| `TILE SET x, y, tile` | A tile in a cell; −1 empties it |
| `TILE DRAW x, y` | Shows the layer with the map's top left corner at x, y |
| `SCROLL layer, x, y` | Shows the point x, y of the layer at the screen's top left corner. The map repeats in every direction, so a level can scroll forever |
| `SCREEN ON layer`, `SCREEN OFF layer` | Shows or hides a layer, also the bitmap (0) |
| `SCREEN CRT on [, scanlines, curvature, mask, vignette, brightness, softness]` | The picture as on a picture tube, as in AMOS Like Basic: 1 on, 0 off; the rest in percent (brightness 50–200, 100 = as it is). Left out they are the *Standard* look, 55, 50, 50, 50, 122, 100. The program's wish wins over the user's choice until the user presses Cmd+T; the editor's **View → CRT Settings…** finds a look and gives its line |
| `SCREEN FRAME "name"`, `SCREEN FRAME OFF` | A monitor round the picture, as in AMOS Like Basic: `"C64"`, `"Atari"`, `"TV"` or `"VGA"`, drawn at the window's size; OFF takes it away. As with `SCREEN CRT`, the program's wish wins until the user presses Cmd+B |
| `MAP LOAD "level.amosmap"` | A map made in a map editor (the editor's Graphics → Map Editor, NovaOS's Map Editor app, or AMOS Like Basic's), into the selected layer. Read when the program is compiled |
| `MAP LOAD "level.tmx" [, "layer"]` | A layer of a map made in [Tiled](https://www.mapeditor.org) (`.tmx` or `.tmj`; the first layer when none is named), into the selected layer. Its tiles are those of `TILE LOAD` with the same file and layer |
| `MAP OBJECTS tile, X(), Y() [, count [, KEEP]]` | Finds every cell with that tile: their places in pixels (top left corner) go into the arrays, which are made or made bigger, and how many into `count`. The cells are emptied, so marker tiles can become sprites; with `KEEP` they stay |
| `MAP OBJECTS "level.tmx", "name", X(), Y() [, count]` | The objects of a Tiled map with that name or type, or in an object layer of that name: their places in pixels (top left corner) into the arrays, as above. Read when the program is compiled |
| `TILE(layer, x, y)` | The tile at the point x, y of the level, −1 if the cell is empty or outside the map: the basis of collisions |

The chip's tiles are 8 × 8 or 16 × 16 pixels; bigger tiles (32 × 32 is common) are made of several of them, which the compiler and the runtime look after. A map can be up to 256 of the chip's tiles in each direction: 256 tiles of 16, or 128 of 32.

## Sprites

Sprites are Nova 68's hardware sprites, numbered 0–255; a higher number is in front of a lower one. Their pictures are PNG files (or `.n68i`, or Aseprite's `.aseprite` and `.ase`: its frames, each its visible layers put together; or a sprite sheet's `.json`, as Aseprite's *Export Sprite Sheet* and TexturePacker write it beside the PNG: its frames, put back where they were trimmed from, and its tags; or a Calamus vector picture, `.cvg`, as NovaOS's symbols in `/system/symbols` are: drawn then at the width and height `SPRITE LOAD` gives, or 64 across and as high as its shape, its greys as dark as it says, its edges smooth), read **when the program is compiled**, so the file name must be written in quotation marks. A name that begins with `/` is from the drive's top: `IMAGE LOAD 1, "/system/symbols/Shapes/heart.cvg", 32, 32, 1`. All the pictures (sprites and tiles) share one palette, colours 128–255 (128 colours; more are reduced with median cut), and see-through pixels stay see-through. A sprite picture is at most 64 × 64 pixels; `SPRITE ZOOM` makes it bigger.

| Command | Does |
|---|---|
| `SPRITE LOAD no, "file.png" [, width, height, count]` | The picture, or a sheet cut into pictures of width × height; a name like `hero_W32_H48_B8.png` gives the size and count. An Aseprite file gives its frames, in order, and its tags for `SPRITE ANIM` |
| `IMAGE LOAD bank, "file.png" [, …]` | Loads into an image bank that many sprites can share |
| `SPRITE IMAGE no, bank [, picture]` | Takes a picture from a bank |
| `SPRITE no, x, y, bank` | The bank's first picture at x, y, and on |
| `SPRITE POS no, x, y`, `SPRITE MOVE no, dx, dy` | Places or moves it, and turns it on. Decimals move it smoothly |
| `SPRITE ON no`, `SPRITE OFF no` | Shows or hides it |
| `SPRITE FRAME no, picture` | The picture from the sheet, from 0 |
| `SPRITE ANIM no, "tag"` | Plays a tag of the sprite's Aseprite picture, as Aseprite plays it (see below). The tag it plays already plays on, so it can be given every frame. `SPRITE ANIM no` stops it, at the picture it shows |
| `SPRITE ZOOM no, percent [, percentY]` | Size, 100 = normal; negative mirrors |
| `SPRITE ROTATE no, degrees` | Turns it clockwise around its centre |
| `SPRITE ALPHA no, value` | 0 invisible – 255 solid |
| `SPRITE HANDLE no, x, y` | The point of the picture that `SPRITE POS` puts at x, y, zoomed and turned over too (`SPRITE ROTATE` turns the picture about its middle) |
| `SPRITE PRIORITY no, 0–3` | In front of or behind the layers: 3 (the default) is in front of everything, 1 in front of the text screen, 0 behind it |
| `SPRITE#X(no)`, `SPRITE#Y`, `SPRITE#WIDTH`, `SPRITE#HEIGHT`, `SPRITE#FRAME`, `SPRITE#VISIBLE` | Its values |
| `SPRITE#ANIM(no)` | 1 while it plays a tag, 0 when the tag has played as often as it should, or was stopped |
| `HITBOX(a, b)` | 1 if the rectangles of two sprites that are on overlap, with their zoom (the fastest) |
| `HITCIRCLE(a, b)` | 1 if their circles overlap: around the picture's middle, as wide as its shorter side (good for round things) |
| `HIT(a, b)` | 1 if visible pixels of them overlap on the screen (the most exact). The video chip tests it as it draws them, so zoom, rotation and mirroring count |
| `SPRITE GROUP no, "group"`, `SPRITE UNGROUP no, "group"` | Puts a sprite in a group, or takes it out (up to 32 groups) |
| `SPRITE CLEARGROUP "group"` | Empties the group |
| `HITGROUP(no, "group")`, `HITBOXGROUP`, `HITCIRCLEGROUP` | The first sprite in the group (by number) that sprite no touches, or 0. As 0 means none, give groups sprites from 1 |

**Animations from Aseprite.** An Aseprite picture's tags are its animations: `SPRITE ANIM 1, "walk"` plays the frames the tag *walk* names, each as long as it was drawn to be shown (100 ms is six frames), in its direction: forward, reverse, or ping-pong (there and back, the ends once). A tag with a repeat count plays that many times and keeps its last frame; one without plays for ever. The sprites move on at each `WAIT VBL` (and `WAIT`, and after the program's end), by the frames that went by, so they keep their time in a slow loop too. `SPRITE FRAME`, `SPRITE IMAGE` and `SPRITE LOAD` stop the animation. A tag's name in quotation marks is checked when the program is compiled; a string in a variable is looked for among the tags of the sprite's picture as it runs (none such: it stops). A sprite sheet's `.json` has the same tags (Aseprite writes them in it as `frameTags`), so `SPRITE LOAD 1, "hero.json"` plays them too, for the many packs that come as a PNG and its JSON. `examples/basic/walk.bas` walks and jumps Bean, from `pictures/bean.aseprite`:

```basic
SPRITE LOAD 1, "pictures/bean.aseprite"
DO
  WAIT VBL
  IF KEYSTATE("Right") THEN X = X + 2 : SPRITE ANIM 1, "walk" ELSE SPRITE ANIM 1, "idle"
  SPRITE POS 1, X, 300
LOOP
```

**Maps from Tiled.** [Tiled](https://www.mapeditor.org) is a free map editor that many games and asset packs use. Basic reads its maps, `.tmx` (XML) and `.tmj` (JSON), with their tilesets in them or beside them (`.tsx`, `.tsj`), when the program is compiled. A Tiled map has layers, Nova 68 two tile layers, so a layer of the map goes into each:

```basic
SCREEN SELECT 1 : TILE LOAD "level.tmx", "Back" : MAP LOAD "level.tmx", "Back" : TILE DRAW 0, 0
SCREEN SELECT 2 : TILE LOAD "level.tmx", "Front" : MAP LOAD "level.tmx", "Front" : TILE DRAW 0, 0
```

The cells may be kept as CSV, as Base64 (with zlib or gzip, not zstd) or as XML; an infinite map becomes one map as big as its chunks reach. A layer's tiles must come from one tileset, in one picture, and be square. Tiles flipped in Tiled are turned over on the screen too, by the video chip; one also turned a quarter (Tiled's rotation) is only turned over, as the chip cannot turn tiles. `TILE()` gives a turned-over cell as its tile + 4096 (left to right) and + 8192 (top to bottom). The objects of its object layers, where a coin or an enemy starts, come with `MAP OBJECTS "level.tmx", "coin", X(), Y(), Coins`. Only orthogonal maps: isometric and hexagonal ones do not fit Nova 68's square tile layers. `examples/basic/meadow.bas` walks Bean over a meadow made so (`maps/meadow.tmx`): its Back layer behind him, its Front layer before him (`SPRITE PRIORITY 1, 2`), its trees and bushes halves of tiles turned over, and its objects where he starts and where the coins are.
