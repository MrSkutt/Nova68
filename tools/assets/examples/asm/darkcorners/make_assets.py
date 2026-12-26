# Makes Dark Corners' graphics and tables:  python3 tools/assets/examples/asm/darkcorners/make_assets.py
#
#   palette.bin    256 colours, $AARRGGBB: 64 colours and three darker copies of them after (64 + c a little dark,
#                  128 + c dark, 192 + c almost black), so that the game darkens a pixel by adding 64 to it
#   floor.bin      the floor's tiles, 16 × 16 bytes each (FT_… in assets.i), all in the first 64 colours
#   sprites.bin    the player with the torch, a creature (two frames), the listener (two frames), a battery, a card,
#                  a box of bullets, a bottle, eyes in the dark, a log, a splinter of the ship, a fuse, the
#                  arrow that is you on the map, the aim's cross, a radio
#   sine.bin       1024 + 256 words, sin × 16384 (a turn is 1024; the cosine 256 words on)
#   atan.bin       257 words: atan(i / 256) in 65536ths of a turn
#   rays.bin       for each of 256 directions, 8 bytes: how far a ray goes for 16 pixels across (x.w) and down (y.w),
#                  in 1/16 pixels (65535: never), and its step across and down (−1, 0, 1) (bytes), 0.w
#   cells.bin      the light's grid: the corners of the 80 × 45 cells of 4 × 4 pixels over the screen (81 × 46 of
#                  them), each one's direction from the screen's middle (256ths of a turn, clockwise from the right)
#                  and its distance (pixels, at most 255), a byte each
#   dither.bin     the darkness of a cell from the light at its four corners: for each four (0 bright – 3 dark,
#                  top left + 4 × top right + 16 × bottom left + 64 × bottom right) four longs, a row of four
#                  pixels each, every byte 64 × its pixel's level, the corners' light blended across the cell and
#                  dithered (a 4 × 4 Bayer pattern), so the light's edges are soft
#   order.bin      the cells round the player, as (across, down) bytes, from the farthest to the nearest: the order
#                  the walls' sides are drawn in, so that the nearer cover the farther
#   assets.i       where everything is
#   preview.png    the sprites and the floor's tiles, bigger (not used by the game)
import os; os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', '..', '..', '..', 'HD', 'examples', 'asm', 'darkcorners'))  # writes beside the game
import math, random, struct, zlib

random.seed(1982)

# ── The palette: 64 colours, then the same three times darker ───────────────────
BASE = [(0, 0, 0)] * 64
NAME = {}
def col(name, index, rgb):
    BASE[index] = rgb
    NAME[name] = index

col('void', 0, (0, 0, 0))
# deck plates of steel
col('plate0', 1, (46, 52, 60)); col('plate1', 2, (56, 63, 72)); col('plate2', 3, (82, 92, 104)); col('seam', 4, (28, 32, 38))
# the laboratories' tiles
col('stone0', 5, (74, 84, 86)); col('stone1', 6, (84, 95, 97)); col('sseam', 7, (46, 54, 56)); col('stone2', 8, (98, 110, 112))
# linoleum, and what is in the creatures instead of blood
col('lino0', 9, (54, 68, 58)); col('lino1', 10, (66, 82, 70)); col('slime', 11, (150, 206, 70)); col('lino2', 12, (38, 48, 41))
# the rock they dug in
col('dirt0', 13, (62, 53, 46)); col('dirt1', 14, (78, 67, 58)); col('dirt2', 15, (45, 38, 34))
# blood
col('blood0', 16, (112, 10, 14)); col('blood1', 17, (70, 6, 9))
# the way out: a hatch in the floor, glowing a little
col('hatch0', 18, (30, 62, 40)); col('hatch1', 19, (70, 150, 88)); col('hatch2', 20, (18, 36, 24))
# stone walls: the top, its edge, the sides facing up and down, the sides facing left and right, the foot
col('st_top', 21, (66, 66, 74)); col('st_edge', 22, (96, 96, 106)); col('st_ns', 23, (104, 100, 98))
col('st_ew', 24, (82, 78, 78)); col('st_foot', 25, (48, 46, 46))
# steel walls
col('wd_top', 26, (42, 52, 66)); col('wd_edge', 27, (92, 112, 134)); col('wd_ns', 28, (102, 122, 142))
col('wd_ew', 29, (74, 90, 108))
# lockers, painted: the top and the sides facing left and right, the edge and the sides facing up and down
col('wr_top', 30, (38, 62, 66)); col('wr_ns', 60, (74, 118, 120))
# the player
col('coat', 32, (40, 48, 72)); col('coat2', 33, (66, 78, 108)); col('skin', 34, (210, 168, 128))
col('hair', 35, (58, 38, 24)); col('torch', 36, (150, 150, 162)); col('lens', 37, (255, 250, 214))
# a creature
col('cr0', 38, (14, 12, 16)); col('cr1', 39, (40, 34, 44)); col('eye', 40, (220, 255, 150)); col('eye2', 41, (96, 232, 64))
col('teeth', 42, (222, 222, 210))
# the listener: pale, and no eyes any more
col('pale', 31, (178, 170, 162)); col('pale2', 63, (118, 106, 104))
# a battery, a card
col('bat', 43, (44, 160, 64)); col('batcap', 44, (232, 212, 64)); col('batdark', 45, (24, 70, 32))
col('key', 46, (232, 192, 64)); col('key2', 47, (150, 110, 32))
# the words and bars over the picture (drawn after the darkness, so always as bright)
col('white', 48, (238, 238, 238)); col('grey', 49, (140, 140, 152)); col('red', 50, (222, 40, 40))
col('darkred', 51, (110, 18, 18)); col('yellow', 52, (240, 210, 80)); col('green', 53, (90, 200, 100))
col('ink', 54, (16, 16, 20)); col('blood_t', 55, (196, 18, 18))
# doors: their top, its edge, their sides facing up and down, left and right, the doorway's threshold
col('dr_top', 56, (64, 56, 38)); col('dr_edge', 57, (196, 152, 44)); col('dr_ns', 58, (176, 136, 42))
col('dr_ew', 59, (130, 100, 36)); col('sill', 61, (34, 36, 40)); col('sill2', 62, (150, 118, 40))

SHADES = [1.0, 0.48, 0.24, 0.07]
pal = []
for level, f in enumerate(SHADES):
    for r, g, b in BASE:
        lift = (0, 0, 3)[0] if level < 3 else 3                # the darkest a little blue, as the night is
        pal.append((255 << 24) | (min(255, round(r * f)) << 16) | (min(255, round(g * f)) << 8) | min(255, round(b * f) + lift))
pal[0] = 0                                                      # (0: see-through in sprites)
open('palette.bin', 'wb').write(b''.join(struct.pack('>I', v) for v in pal))

def C(name): return NAME[name]

# ── The floor's tiles ────────────────────────────────────────────────────────────
def tile(fill):
    t = [[fill] * 16 for _ in range(16)]
    return t

def deck(variant):
    # a steel plate a cell, its tread in little bars one way and the other, a rivet in each corner
    t = tile(C('plate1' if variant else 'plate0'))
    for y in range(16):
        for x in range(16):
            u, v = x % 8, y % 8
            if (u in (1, 2) and v == 2 and (x // 8 + y // 8) % 2 == 0) or (u == 5 and v in (5, 6)): t[y][x] = C('plate2')
            if x == 15 or y == 15: t[y][x] = C('seam')
    for y in (1, 13):
        for x in (1, 13): t[y][x] = C('plate2')
    if variant:                                                 # a worn one, scratched
        for k in range(6): t[4 + k][3 + k] = C('plate2')
    return t

def stone(cracked):
    rnd = random.Random(200 + cracked)
    t = tile(C('stone0'))
    for y in range(16):
        for x in range(16):
            v = rnd.random()
            t[y][x] = C('stone1') if v < 0.35 else C('stone2') if v < 0.42 else C('stone0')
            if x % 8 == 7 or y % 8 == 7: t[y][x] = C('sseam')
    if cracked:
        x, y = 2, 3
        while x < 14:
            t[y][x] = C('sseam'); x += 1; y += rnd.choice([0, 0, 1, -1]); y = max(1, min(14, y))
    return t

def lino():
    t = tile(C('lino0'))
    for y in range(16):
        for x in range(16):
            if (x // 8 + y // 8) % 2: t[y][x] = C('lino1')
            if x % 8 == 7 or y % 8 == 7: t[y][x] = C('lino2')
    return t

def dirt():
    rnd = random.Random(300)
    t = tile(C('dirt0'))
    for y in range(16):
        for x in range(16):
            v = rnd.random()
            t[y][x] = C('dirt1') if v < 0.3 else C('dirt2') if v < 0.55 else C('dirt0')
    return t

def blood():
    rnd = random.Random(400)
    t = deck(1)
    for _ in range(26):
        a, r = rnd.uniform(0, 2 * math.pi), abs(rnd.gauss(0, 3.2))
        x, y = int(8 + r * math.cos(a)), int(8 + r * math.sin(a))
        if 0 <= x < 16 and 0 <= y < 16: t[y][x] = C('blood0') if r < 2.5 else C('blood1')
    for x in range(10, 15): t[12 + (x % 2)][x] = C('blood1')   # a drag mark
    return t

def hatch():
    t = tile(C('hatch2'))
    for y in range(16):
        for x in range(16):
            edge = x in (1, 14) or y in (1, 14)
            if edge: t[y][x] = C('hatch1')
            elif 3 <= y <= 12 and y % 3 == 0 and 3 <= x <= 12: t[y][x] = C('hatch1')   # the steps down
            elif 2 <= x <= 13 and 2 <= y <= 13: t[y][x] = C('hatch0')
    return t

def doorway():
    t = deck(0)
    for y in range(16):
        for x in range(16):
            if 5 <= y <= 10: t[y][x] = C('sill2') if y in (5, 10) else C('sill')    # the threshold across
    return t

def stairs(up):
    # five steps across the cell: up, each lighter than the one before; down, each darker, the last black
    shades = ['stone0', 'stone1', 'stone2', 'st_edge', 'pale'] if up else ['st_edge', 'stone2', 'stone0', 'sseam', 'void']
    t = tile(C('sseam'))
    for y in range(16):
        for x in range(16):
            if y in (0, 15): t[y][x] = C('st_foot'); continue           # the rails
            step = x // 3 if x < 15 else 4
            t[y][x] = C(shades[step])
            if x % 3 == 0 and x < 15: t[y][x] = C('pale2') if up or step < 3 else C('sseam')   # each step's edge
    return t

def bed(foot):
    # a bed two cells long, its head to the left: pale sheets and a pillow, a blue blanket from the middle on
    t = tile(C('pale2'))
    for y in range(16):
        for x in range(16):
            along = x + 16 * foot
            if y in (0, 15) or along in (0, 31): c = 'st_top' if along < 30 else 'st_edge'  # its steel frame
            elif along >= 12: c = 'coat2' if along == 12 or y in (4, 11) and along % 4 else 'coat'   # the blanket
            elif 2 <= along <= 8 and 3 <= y <= 12: c = 'teeth' if 3 <= along <= 7 and 4 <= y <= 11 else 'pale'
            else: c = 'pale2'
            t[y][x] = C(c)
    return t

def tank(broken):
    # a tank from above: a steel ring, glass, a green liquid and what sleeps in it; or empty, its glass on the floor
    rnd = random.Random(500)
    t = deck(0)
    for y in range(16):
        for x in range(16):
            r = math.hypot(x - 7.5, y - 7.5)
            if r > 7.9: continue
            if r > 6.6: c = 'st_edge' if not broken or (x + 2 * y) % 7 else 'seam'
            elif broken: c = 'batdark' if r > 5 or rnd.random() < 0.3 else 'cr0'
            else: c = 'slime' if r > 5.4 else 'hatch1' if rnd.random() < 0.3 else 'bat'
            t[y][x] = C(c)
    if broken:
        for x, y in ((1, 14), (3, 15), (14, 2), (12, 12), (14, 13), (5, 11), (10, 4), (15, 9)): t[y][x] = C('teeth')
        for x, y in ((13, 14), (14, 14), (14, 15), (15, 14), (12, 15), (15, 12), (0, 13), (1, 15)): t[y][x] = C('slime')
    else:
        for x, y in ((6, 5), (7, 5), (8, 5), (9, 6), (10, 7), (10, 8), (9, 9), (8, 10), (7, 10), (6, 9), (7, 6), (8, 6), (9, 7),
                     (9, 8), (8, 9), (7, 9), (5, 6), (6, 6)): t[y][x] = C('cr0')           # curled up
        t[4][5] = t[9][4] = t[11][9] = C('teeth')               # bubbles
    return t

def console():
    # a desk with a screen, still on
    t = tile(C('wd_top'))
    for y in range(16):
        for x in range(16):
            if y in (0, 15) or x in (0, 15): t[y][x] = C('wd_edge')
            elif 2 <= x <= 13 and 2 <= y <= 7: t[y][x] = C('hatch2') if x in (2, 13) or y in (2, 7) else C('hatch0')
            elif 3 <= x <= 12 and 10 <= y <= 13: t[y][x] = C('pale2') if x % 2 and y != 12 else C('seam')
    for y, w in ((3, 7), (4, 4), (5, 8), (6, 3)):
        for x in range(4, 4 + w): t[y][x] = C('hatch1')         # what it says
    return t

def fusebox(on):
    # a cabinet, its door open: a row of fuses, the one place empty or filled, a lamp red or green
    t = tile(C('wd_edge'))
    for y in range(16):
        for x in range(16):
            if x in (0, 15) or y in (0, 15): t[y][x] = C('st_foot')
            elif 2 <= x <= 13 and 2 <= y <= 13: t[y][x] = C('seam')
    for k in range(4):                                          # the fuses
        if k == 2 and not on: continue
        x = 3 + k * 3
        for y in range(6, 12): t[y][x] = t[y][x + 1] = C('pale') if 7 <= y <= 10 else C('key2')
        t[8][x] = t[9][x] = C('lens') if on else C('pale2')
    if not on: t[6][9] = t[6][10] = t[11][9] = t[11][10] = C('key2')     # the empty one's clips
    for x in range(3, 13): t[4][x] = C('dr_edge') if x % 4 < 2 else C('cr0')    # a warning stripe
    t[3][12] = t[3][11] = C('hatch1') if on else C('blood0')
    return t

def ship():
    # the ship's floor: black scales, a green vein here and there
    rnd = random.Random(600)
    t = tile(C('cr0'))
    for y in range(16):
        for x in range(16):
            u, v = (x + (4 if (y // 4) % 2 else 0)) % 8, y % 4
            if v == 3 or (v == 2 and u in (0, 7)) or (v == 1 and u == 0): t[y][x] = C('cr1')
    x = 5
    for y in range(16):
        t[y][x % 16] = C('batdark') if rnd.random() < 0.8 else C('hatch1')
        x += rnd.choice([0, 0, 1, -1])
    return t

def core():
    # its heart: a black ring, and what beats in it
    t = ship()
    for y in range(16):
        for x in range(16):
            r = math.hypot(x - 7.5, y - 7.5)
            if r > 7.8: continue
            a = int((math.atan2(y - 7.5, x - 7.5) + math.pi) / (2 * math.pi) * 12)
            t[y][x] = C('cr1' if a % 2 else 'cr0') if r > 5.4 else C('batdark') if r > 4.4 else C('bat') if r > 3 else C('slime') if r > 1.3 else C('teeth')
    return t

FLOOR = [('FT_WOOD', deck(0)), ('FT_WOOD2', deck(1)), ('FT_STONE', stone(0)), ('FT_STONE2', stone(1)),
         ('FT_RUG', lino()), ('FT_DIRT', dirt()), ('FT_BLOOD', blood()), ('FT_HATCH', hatch()),
         ('FT_VOID', tile(C('void'))), ('FT_DOORWAY', doorway()), ('FT_UP', stairs(True)), ('FT_DOWN', stairs(False)),
         ('FT_SHIP', ship()),
         ('FT_TANK', tank(False)), ('FT_TANK2', tank(True)), ('FT_CONSOLE', console()), ('FT_CORE', core()), ('FT_BOX', fusebox(False)), ('FT_BOX2', fusebox(True)),
         ('FT_BED', bed(0)), ('FT_BED2', bed(1))]               # (from FT_TANK on: no one walks there)
open('floor.bin', 'wb').write(b''.join(bytes(v for row in t for v in row) for _, t in FLOOR))

# ── The sprites, each facing right ───────────────────────────────────────────────
def blank(w, h): return [[0] * w for _ in range(h)]

def disc(img, cx, cy, r, c, squash=1.0):
    for y in range(len(img)):
        for x in range(len(img[0])):
            if ((x + 0.5 - cx) ** 2 + ((y + 0.5 - cy) / squash) ** 2) <= r * r: img[y][x] = c

def player():
    p = blank(16, 16)
    disc(p, 7, 8, 6.2, C('coat'), 1.15)                         # the shoulders, seen from above
    disc(p, 6.5, 8, 4.6, C('coat2'), 1.2)
    for x in range(8, 13): p[11][x] = C('coat'); p[12][x] = C('coat')   # the arm, out to the right
    for x in range(12, 15): p[11][x] = C('torch'); p[12][x] = C('torch')
    p[11][15] = p[12][15] = C('lens')
    disc(p, 7, 8, 3.1, C('hair'))                               # the head
    disc(p, 8.2, 8, 1.6, C('skin'))
    return p

def creature(frame):
    c = blank(16, 16)
    disc(c, 7, 8, 5.2, C('cr0'), 0.8)
    disc(c, 6, 8, 3.2, C('cr1'), 0.8)
    legs = [(-1, -1), (-1, 1), (1, -1), (1, 1), (0, -1), (0, 1)]
    for i, (lx, ly) in enumerate(legs):                         # spidery legs, moving between frames
        swing = (1 if (i + frame) % 2 else -1)
        x, y = 7 + lx * 3 + swing, 8 + ly * 3
        for k in range(4):
            px, py = x + lx * k // 2, y + ly * k
            if 0 <= px < 16 and 0 <= py < 16: c[py][px] = C('cr0')
    c[6][11] = c[10][11] = C('eye'); c[6][12] = c[10][12] = C('eye2')   # its eyes, at the front
    for x in (12, 13): c[8][x] = C('teeth')
    return c

def listener(frame):
    l = blank(20, 20)
    disc(l, 7, 10, 5.6, C('pale2'), 1.25)                       # its back, hunched
    disc(l, 7, 10, 4.2, C('pale'), 1.25)
    for x in range(2, 12, 2): l[10][x] = C('pale2')             # the spine
    for side in (-1, 1):                                        # its arms, reaching in turn as it goes
        reach = 5 if (side > 0) == bool(frame) else 1
        y = 10 + side * 7
        for x in range(6, 12 + reach): l[y][x] = l[y + side][x] = C('pale2')
        for k in (-1, 0, 1): l[y + k][min(19, 12 + reach)] = C('teeth')     # long fingers
    disc(l, 13, 10, 3.6, C('pale'))                             # the head, bald
    for side in (-1, 1):                                        # ears, far too big
        for x in range(11, 15):
            l[10 + side * 4][x] = C('pale'); l[10 + side * 5][x] = C('pale') if x < 14 else 0
        l[10 + side * 4][12] = l[10 + side * 4][13] = C('blood1')
    l[3][11 + (1 if frame else 5) - 1] = C('key')               # (a ring, on one finger)
    for y in (9, 10, 11): l[y][15] = l[y][16] = C('cr0')        # the mouth, open
    l[8][15] = l[12][15] = C('blood0'); l[9][16] = l[11][16] = C('teeth')
    return l

def battery():
    b = blank(12, 7)
    for y in range(1, 6):
        for x in range(0, 10): b[y][x] = C('bat') if 1 < y < 5 else C('batdark')
    for y in range(2, 5): b[y][10] = b[y][11] = C('batcap')
    for y in range(2, 5): b[y][3] = C('batcap')
    return b

def key():
    k = blank(12, 7)
    for y in range(7):
        for x in range(12): k[y][x] = C('key2') if y in (0, 6) or x in (0, 11) else C('key')
    for x in range(1, 11): k[2][x] = C('cr0')                   # its magnetic stripe
    for x in range(2, 6): k[4][x] = C('teeth')
    return k

def ammo():
    b = blank(12, 9)
    for y in range(1, 9):
        for x in range(0, 12): b[y][x] = C('batdark') if y in (1, 8) or x in (0, 11) else C('bat')
    for x in (2, 5, 8):                                         # the bullets' brass tips over its edge
        b[0][x + 1] = C('key'); b[1][x + 1] = C('key2')
    for x in range(2, 10): b[4][x] = C('batcap')                # a stripe on its lid
    return b

def bottle():
    b = blank(13, 6)
    for y in range(6):
        for x in range(0, 8): b[y][x] = C('bat') if 0 < y < 5 and x else C('batdark')
    for x in range(1, 7): b[1][x] = C('hatch1')                 # the light in the glass
    for y in (2, 3):
        for x in range(8, 12): b[y][x] = C('bat')
        b[y][12] = C('key2')                                    # the cork
    for y in (1, 2, 3, 4): b[y][4] = C('teeth')                 # a label
    for y in (1, 2, 3, 4): b[y][5] = C('pale')
    return b

def eyes():
    e = blank(7, 2)
    for x in (0, 1, 5, 6): e[0][x] = e[1][x] = C('teeth')
    e[1][1] = e[1][5] = C('cr0')
    return e

def note():
    n = blank(9, 11)
    for y in range(11):
        for x in range(9): n[y][x] = C('st_top') if y in (0, 10) or x in (0, 8) else C('hatch2')
    for y, w in ((2, 5), (4, 6), (6, 4), (8, 5)):
        for x in range(1, 1 + w): n[y][x + 0] = C('slime')      # its words
    return n

def splinter():
    n = blank(12, 7)
    for x in range(12):                                         # a long black splinter, its edge alight
        h = 3 - abs(x - 4) * 3 // 8
        for y in range(3 - max(0, h), 4 + max(0, h) // 2):
            n[y][x] = C('cr1')
        n[3 - max(0, h)][x] = C('slime')
    n[3][4] = n[3][5] = C('teeth')
    return n

def fuse():
    f = blank(13, 6)
    for y in range(6):
        for x in range(13):
            if x < 3 or x > 9: f[y][x] = C('key') if 0 < y < 5 else C('key2')       # its caps
            elif 0 < y < 5: f[y][x] = C('lens') if y == 1 else C('pale')
    for x in range(3, 10): f[3 if x % 2 else 2][x] = C('st_foot')                   # the wire in the glass
    return f

def radio():
    # a field radio: a dark case, its speaker's grille, a lit dial and a rod aerial up from its corner
    r = blank(12, 10)
    for y in range(3, 10):
        for x in range(12): r[y][x] = C('batdark') if y in (3, 9) or x in (0, 11) else C('bat')
    for y in (5, 7):                                            # the grille
        for x in range(2, 6): r[y][x] = C('batdark')
    for x in range(7, 10): r[5][x] = C('lens')                  # the dial, alight
    r[7][8] = C('key')                                          # its knob
    for y in range(0, 3): r[y][10] = C('torch')                 # the aerial
    return r

def here():
    # you on the map: a red arrow
    h = blank(7, 7)
    for y, row in enumerate(['.#.....', '.##....', '.#R##..', '.#RRR##', '.#R##..', '.##....', '.#.....']):
        for x, ch in enumerate(row): h[y][x] = {'.': 0, '#': C('ink'), 'R': C('red')}[ch]
    for x, y in ((2, 2), (3, 3), (4, 3), (3, 2), (3, 4), (2, 4), (2, 3)): h[y][x] = C('red')
    return h

def aim():
    a = blank(7, 7)
    for i in range(7):
        if i != 3: a[3][i] = a[i][3] = C('white')
    return a

SPRITES = [('S_PLAYER', player()), ('S_CREATURE_0', creature(0)), ('S_CREATURE_1', creature(1)),
           ('S_LISTENER_0', listener(0)), ('S_LISTENER_1', listener(1)),
           ('S_BATTERY', battery()), ('S_KEY', key()), ('S_AMMO', ammo()), ('S_BOTTLE', bottle()),
           ('S_EYES', eyes()), ('S_NOTE', note()), ('S_SPLINTER', splinter()), ('S_FUSE', fuse()), ('S_HERE', here()), ('S_AIM', aim()), ('S_RADIO', radio())]
sprite_bytes, offsets = b'', {}
for name, img in SPRITES:
    offsets[name] = (len(sprite_bytes), len(img[0]), len(img))
    sprite_bytes += bytes(v for row in img for v in row)
open('sprites.bin', 'wb').write(sprite_bytes)

# ── Tables ───────────────────────────────────────────────────────────────────────
SINE = [round(math.sin(2 * math.pi * i / 1024) * 16384) for i in range(1024 + 256)]
ATAN = [round(math.atan(i / 256) / (2 * math.pi) * 65536) for i in range(257)]
open('sine.bin', 'wb').write(b''.join(struct.pack('>h', v) for v in SINE))
open('atan.bin', 'wb').write(b''.join(struct.pack('>H', v) for v in ATAN) + bytes(2))

rays = b''
for k in range(256):
    a = 2 * math.pi * k / 256
    dx, dy = math.cos(a), math.sin(a)
    def across(d):  # how far along the ray for 16 pixels this way, in 1/16 pixels (65535: never)
        return 65535 if abs(d) < 1e-6 else min(65535, round(16 * 16 / abs(d)))
    step = lambda d: 0 if abs(d) < 1e-6 else (1 if d > 0 else -1)
    rays += struct.pack('>HHbbH', across(dx), across(dy), step(dx), step(dy), 0)
open('rays.bin', 'wb').write(rays)

GW, GH = 80, 45
cells = b''
for j in range(GH + 1):
    for i in range(GW + 1):
        x, y = i * 4 - 160, j * 4 - 90
        ang = round(math.atan2(y, x) / (2 * math.pi) * 256) & 255
        cells += bytes([ang, min(255, round(math.hypot(x, y)))])
open('cells.bin', 'wb').write(cells)

BAYER = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]
dither = b''
for k in range(256):
    c00, c10, c01, c11 = k & 3, (k >> 2) & 3, (k >> 4) & 3, (k >> 6) & 3
    for py in range(4):
        row = []
        for px in range(4):
            u, v = (px + 0.5) / 4, (py + 0.5) / 4
            level = c00 * (1 - u) * (1 - v) + c10 * u * (1 - v) + c01 * (1 - u) * v + c11 * u * v
            row.append(min(3, int(level + (BAYER[py][px] + 0.5) / 16)) * 64)
        dither += bytes(row)
open('dither.bin', 'wb').write(dither)

ORDER_X, ORDER_Y = 12, 8
order = [(dx, dy) for dy in range(-ORDER_Y, ORDER_Y + 1) for dx in range(-ORDER_X, ORDER_X + 1)]
order.sort(key=lambda d: (-(d[0] ** 2 + d[1] ** 2), d[1], d[0]))
open('order.bin', 'wb').write(b''.join(struct.pack('>bb', dx, dy) for dx, dy in order))

with open('assets.i', 'w') as f:
    f.write('; Made by tools/assets/examples/asm/darkcorners/make_assets.py: do not edit\n\n')
    for i, (name, _) in enumerate(FLOOR):
        f.write(f'{name:<18}equ     {i}\n')
    f.write('\n')
    for name, (off, w, h) in offsets.items():
        f.write(f'{name:<18}equ     {off}\n{name + "_W":<18}equ     {w}\n{name + "_H":<18}equ     {h}\n')
    f.write(f'\nGRID_W            equ     {GW}\nGRID_H            equ     {GH}\n')
    f.write(f'ORDER_N           equ     {len(order)}\n')
    for name, index in NAME.items():
        f.write(f'C_{name.upper():<16}equ     {index}\n')

# ── A look at them (not used by the game) ────────────────────────────────────────
def png(name, w, h, rows):
    raw = b''.join(b'\x00' + bytes(v for px in row for v in px) for row in rows)
    def chunk(t, d): return struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d) & 0xFFFFFFFF)
    open(name, 'wb').write(b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, 2, 0, 0, 0))
                           + chunk(b'IDAT', zlib.compress(raw, 9)) + chunk(b'IEND', b''))

Z = 6
items = [t for _, t in FLOOR] + [img for _, img in SPRITES]
W = sum(len(t[0]) * Z + 4 for t in items)
H = 20 * Z
rows = [[(24, 24, 28)] * W for _ in range(H)]
x0 = 0
for t in items:
    for y in range(len(t)):
        for x in range(len(t[0])):
            r, g, b = BASE[t[y][x]] if t[y][x] else (24, 24, 28)
            for yy in range(Z):
                for xx in range(Z):
                    rows[y * Z + yy][x0 + x * Z + xx] = (r, g, b)
    x0 += len(t[0]) * Z + 4
png('preview.png', W, H, rows)
print('palette, floor, sprites, tables and assets.i written')
