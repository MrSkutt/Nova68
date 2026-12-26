#!/usr/bin/env python3
"""The meadow of examples/basic/meadow.bas, as Tiled would have saved it:

  HD/examples/basic/pictures/meadow_tiles.png   the tileset, 16 x 16 tiles, 8 across
  HD/examples/basic/pictures/coin_W12_H12_B4.png a coin turning, 4 frames
  HD/examples/basic/maps/meadow.tmx             the map: Back (ground, hills, clouds), Front (grass and bushes
                                                 before Bean), and the objects (where Bean starts, the coins)

Tiles that are the same turned over are in the tileset once: the map turns them (Tiled's flip bits), as Tiled
does when you press X. Run: python3 tools/assets/examples/basic/meadow/make_meadow.py
"""
import os, struct, zlib, random

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "../../../../.."))
OUT = os.path.join(ROOT, "HD/examples/basic")
T = 16

def png(path, w, h, px):
    raw = b"".join(b"\0" + b"".join(struct.pack(">I", p)[1:] + struct.pack(">I", p)[:1] for p in px[y * w:(y + 1) * w]) for y in range(h))
    def chunk(kind, data): return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data) & 0xFFFFFFFF)
    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))

def rgb(c, a=255): return (a << 24) | c          # $AARRGGBB

# The palette of the meadow
GRASS, GRASS_LIGHT, GRASS_DARK = rgb(0x5DBB4A), rgb(0x8FDB5E), rgb(0x3A8A3A)
DIRT, DIRT_DARK, DIRT_LIGHT = rgb(0x9A6234), rgb(0x6E4224), rgb(0xB57A44)
STONE, STONE_DARK, STONE_LIGHT = rgb(0x8A8FA0), rgb(0x5E6272), rgb(0xB4B9C8)
LEAF, LEAF_DARK, LEAF_LIGHT = rgb(0x3F9E46), rgb(0x2A6E36), rgb(0x6CC45A)
BARK, BARK_DARK = rgb(0x7A4E2A), rgb(0x553418)
HILL, HILL_LIGHT = rgb(0x7CC6A0), rgb(0x9AD8B4)
CLOUD, CLOUD_SHADE = rgb(0xFFFFFF), rgb(0xDDE6F2)
WOOD, WOOD_DARK = rgb(0xC9925A), rgb(0x8E5E32)
PETAL, PETAL2, MIDDLE = rgb(0xF2F2F2), rgb(0xF27AA0), rgb(0xF2C94C)

tiles = {}                     # number: 16 x 16 pixels
def tile(n):
    tiles[n] = [0] * (T * T)
    return tiles[n]

def put(t, x, y, c):
    if 0 <= x < T and 0 <= y < T: t[y * T + x] = c

rnd = random.Random(68)

# 0 grass on dirt; 1 dirt; 2 the grass's left end (turned over: its right end); 3 the dirt's left side (turned: right)
for n in (0, 1, 2, 3):
    t = tile(n)
    for y in range(T):
        for x in range(T):
            c = DIRT
            if rnd.random() < 0.12: c = DIRT_DARK
            elif rnd.random() < 0.06: c = DIRT_LIGHT
            put(t, x, y, c)
    if n in (0, 2):
        for x in range(T):
            depth = 4 + (1 if (x * 7) % 5 == 0 else 0)
            for y in range(depth): put(t, x, y, GRASS_LIGHT if y == 0 else GRASS if y < depth - 1 else GRASS_DARK)
    if n in (2, 3):                 # a rounded edge at the left
        for y in range(T):
            cut = 2 if n == 2 and y < 2 else 0
            for x in range(cut): put(t, x, y, 0)
            put(t, cut, y, DIRT_DARK if y >= 4 or n == 3 else GRASS_DARK)

# 4 a stone block
t = tile(4)
for y in range(T):
    for x in range(T):
        edge = x in (0, T - 1) or y in (0, T - 1)
        put(t, x, y, STONE_DARK if edge else STONE_LIGHT if (x < 3 or y < 3) else STONE)
for x in range(1, T - 1): put(t, x, 8, STONE_DARK)
for y in range(1, 8): put(t, 8, y, STONE_DARK)

# 5 a bush's left half (turned over: its right half); 6 a tuft of grass; 7 a flower
t = tile(5)
for y in range(T):
    for x in range(T):
        dx, dy = (x - 15.5) / 15, (y - 16) / 13
        if dx * dx + dy * dy <= 1:
            put(t, x, y, LEAF_DARK if dx * dx + dy * dy > 0.82 else LEAF_LIGHT if dy < -0.5 and dx < -0.2 else LEAF)
for (x, y) in [(6, 8), (10, 6), (4, 12), (12, 10)]: put(t, x, y, LEAF_LIGHT)
t = tile(6)
for (x0, h) in [(3, 6), (5, 9), (7, 7), (9, 10), (11, 6), (13, 8)]:
    for y in range(h): put(t, x0 + (y // 4) * (1 if x0 > 8 else -1 if x0 < 6 else 0), T - 1 - y, GRASS_LIGHT if y > h - 3 else GRASS)
t = tile(7)
for y in range(8, T): put(t, 8, y, GRASS_DARK)
put(t, 9, 12, GRASS); put(t, 10, 11, GRASS)
for (x, y) in [(8, 4), (6, 6), (10, 6), (7, 8), (9, 8)]:
    for dy in (0, 1):
        for dx in (0, 1): put(t, x + dx - 1, y + dy - 1, PETAL2)
put(t, 8, 6, MIDDLE); put(t, 7, 6, MIDDLE)

# 8 a fence's post; 9 its rail; 10 a tree's trunk; 11 its crown's top left (turned: top right); 12 its crown's lower left
t = tile(8)
for y in range(3, T):
    for x in range(6, 10): put(t, x, y, WOOD_DARK if x == 9 or y == 3 else WOOD)
t = tile(9)
for y in (5, 6, 10, 11):
    for x in range(T): put(t, x, y, WOOD_DARK if y in (6, 11) else WOOD)
t = tile(10)
for y in range(T):
    for x in range(5, 11): put(t, x, y, BARK_DARK if x in (5, 10) or (y * 3 + x) % 7 == 0 else BARK)
for n, (cx, cy) in ((11, (16, 16)), (12, (16, 0))):
    t = tile(n)
    for y in range(T):
        for x in range(T):
            dx, dy = (x - cx) / 15.5, (y - cy) / 15.5
            d = dx * dx + dy * dy
            if d <= 1: put(t, x, y, LEAF_DARK if d > 0.85 else LEAF_LIGHT if n == 11 and d < 0.5 and dx < -0.3 else LEAF)
    for _ in range(10): put(t, rnd.randrange(4, 15), rnd.randrange(4 if n == 11 else 0, 15 if n == 11 else 11), LEAF_LIGHT if n == 11 else LEAF_DARK)

# 13 a cloud's left half (turned: right half); 14 a hill's left side (turned: right side); 15 a hill's inside
t = tile(13)
for y in range(T):
    for x in range(T):
        for (cx, cy, r) in [(9, 10, 6), (16, 7, 7.5), (14, 12, 5)]:
            if (x - cx) ** 2 + (y - cy) ** 2 <= r * r: put(t, x, y, CLOUD_SHADE if y > 12 else CLOUD)
t = tile(14)
for y in range(T):
    for x in range(T):
        if x + y >= T - 1: put(t, x, y, HILL_LIGHT if x + y < T + 1 else HILL)
t = tile(15)
for i in range(T * T): t[i] = HILL

sheet_w, sheet_h = 8 * T, 2 * T
sheet = [0] * (sheet_w * sheet_h)
for n, t in tiles.items():
    ox, oy = n % 8 * T, n // 8 * T
    for y in range(T):
        for x in range(T): sheet[(oy + y) * sheet_w + ox + x] = t[y * T + x]
os.makedirs(os.path.join(OUT, "pictures"), exist_ok=True)
png(os.path.join(OUT, "pictures/meadow_tiles.png"), sheet_w, sheet_h, sheet)

# The coin: four frames of 12 x 12, turning (as wide as it shows of itself)
GOLD, GOLD_LIGHT, GOLD_DARK = rgb(0xF2C94C), rgb(0xFFF0A0), rgb(0xB8862A)
C = 12
coin = [0] * (C * 4 * C)
for f, half in enumerate([5.5, 3.5, 1.2, 3.5]):
    for y in range(C):
        for x in range(C):
            dx, dy = (x - 5.5) / half, (y - 5.5) / 5.5
            d = dx * dx + dy * dy
            if d <= 1:
                c = GOLD_DARK if d > 0.7 else GOLD_LIGHT if dx < -0.2 and dy < -0.2 else GOLD
                coin[y * C * 4 + f * C + x] = c
png(os.path.join(OUT, "pictures/coin_W12_H12_B4.png"), C * 4, C, coin)

# The map: 80 x 23 cells (1,280 x 368 pixels)
W, H = 80, 23
X_FLIP, Y_FLIP = 0x80000000, 0x40000000
back = [[0] * W for _ in range(H)]
front = [[0] * W for _ in range(H)]
def gid(n, flip=0): return (n + 1) | flip            # Tiled counts the tiles from firstgid 1; 0 is an empty cell

GROUND = 19                                          # the row of the ground's grass
gaps = [(24, 26), (49, 51)]                          # where there is no ground: jump over them
for x in range(W):
    if any(a <= x <= b for a, b in gaps): continue
    left = x == 0 or any(x == b + 1 for a, b in gaps)
    right = x == W - 1 or any(x == a - 1 for a, b in gaps)
    back[GROUND][x] = gid(2, X_FLIP if right else 0) if (left or right) else gid(0)
    for y in range(GROUND + 1, H): back[y][x] = gid(3, X_FLIP if right else 0) if (left or right) else gid(1)

# Hills far behind (the same slope turned over for its other side), clouds (their halves the same, turned)
for (x0, h) in [(4, 4), (30, 3), (56, 5)]:
    for i in range(h):
        y = GROUND - 1 - i
        back[y][x0 + i] = gid(14)
        back[y][x0 + 2 * h - 1 - i] = gid(14, X_FLIP)
        for x in range(x0 + i + 1, x0 + 2 * h - 1 - i): back[y][x] = gid(15)
for (x, y) in [(6, 3), (19, 5), (35, 2), (47, 4), (63, 3), (74, 6)]:
    back[y][x] = gid(13); back[y][x + 1] = gid(13, X_FLIP)

# Stone platforms to jump onto, and coins over them
platforms = [(14, 16, 3), (21, 13, 3), (37, 15, 4), (44, 12, 2), (60, 14, 3), (66, 11, 3)]
for (x0, y, n) in platforms:
    for x in range(x0, x0 + n): back[y][x] = gid(4)

# Trees: a trunk, and a crown of four quarters from two tiles (turned over left to right, and top to bottom)
for x0 in (10, 41, 70):
    for y in range(GROUND - 3, GROUND): back[y][x0] = gid(10)
    back[GROUND - 5][x0 - 1] = gid(11); back[GROUND - 5][x0] = gid(11, X_FLIP)
    back[GROUND - 4][x0 - 1] = gid(12); back[GROUND - 4][x0] = gid(12, X_FLIP)

# Before Bean: bushes (a half turned over for the other), grass, flowers, a fence
for x0 in (7, 33, 57, 76):
    front[GROUND - 1][x0] = gid(5); front[GROUND - 1][x0 + 1] = gid(5, X_FLIP)
for x in range(W):
    if back[GROUND][x] and not front[GROUND - 1][x] and rnd.random() < 0.3:
        front[GROUND - 1][x] = gid(rnd.choice((6, 6, 7)), X_FLIP if rnd.random() < 0.5 else 0)
for x in range(17, 22): front[GROUND - 1][x] = gid(8 if x in (17, 21) else 9)

coins = []
for (x0, y, n) in platforms:
    for i in range(n): coins.append(((x0 + i) * T + 2, (y - 2) * T + 4))
for x in (24, 25, 26, 49, 50, 51):                   # over the gaps, where a jump takes Bean
    coins.append((x * T + 2, (GROUND - 4) * T))
for x in (6, 7, 8, 28, 29, 54, 55, 78):
    coins.append((x * T + 2, (GROUND - 1) * T + 2))

def csv(rows): return ",\n".join(",".join(str(c) for c in row) for row in rows)
objects = [f'  <object id="1" name="bean" x="{2 * T + 8}" y="{GROUND * T}"><point/></object>']
for i, (x, y) in enumerate(coins):
    objects.append(f'  <object id="{i + 2}" name="coin" type="coin" x="{x}" y="{y}" width="12" height="12"/>')
tmx = f'''<?xml version="1.0" encoding="UTF-8"?>
<map version="1.10" tiledversion="1.11.0" orientation="orthogonal" renderorder="right-down" width="{W}" height="{H}" tilewidth="{T}" tileheight="{T}" infinite="0" nextlayerid="5" nextobjectid="{len(coins) + 2}">
 <tileset firstgid="1" name="meadow" tilewidth="{T}" tileheight="{T}" tilecount="16" columns="8">
  <image source="../pictures/meadow_tiles.png" width="{sheet_w}" height="{sheet_h}"/>
 </tileset>
 <layer id="1" name="Back" width="{W}" height="{H}">
  <data encoding="csv">
{csv(back)}
</data>
 </layer>
 <layer id="2" name="Front" width="{W}" height="{H}">
  <data encoding="csv">
{csv(front)}
</data>
 </layer>
 <objectgroup id="3" name="Things">
{chr(10).join(objects)}
 </objectgroup>
</map>
'''
os.makedirs(os.path.join(OUT, "maps"), exist_ok=True)
with open(os.path.join(OUT, "maps/meadow.tmx"), "w") as f: f.write(tmx)
print(f"{len(tiles)} tiles, {len(coins)} coins")
