# Makes Grand Slide's graphics, tracks and tables:  python3 tools/assets/examples/asm/grandslide/make_assets.py
#
#   palette.bin          256 colours, $AARRGGBB
#   track<n>_tiles.bin   the track's ground in 16 × 16 tiles, track<n>_map.bin their map (a word a tile)
#   track<n>_over.bin    the tiles over the cars: a bridge, the trees' crowns and the shadows they throw,
#                        track<n>_omap.bin their map (tile 0 is empty)
#   track<n>_coll.bin    what the ground is, a byte for each 8 × 8 pixels: 0 road, 1 grass, 2 sand, 3 a wall,
#                        4 a jump's ramp, 5 a big jump's ramp, 6 water or a chasm (a car there falls in), 7 ice,
#                        8 oil, 9 a puddle;
#                        track<n>_collup.bin the same for a stretch raised over the way (its road,
#                        the rest walls), which the cars on it meet instead
#   track<n>_way.bin     the way round, a point every 16 pixels from the start line on, 8 bytes each: x.w, y.w,
#                        the normal (to the right of the way) × 100 in x.b and y.b, the speed to take it at
#                        (0–255 of the top speed) and the way's direction (in 256ths of a turn)
#   track<n>_grid.bin    the four places on the grid: x.w, y.w, the direction.w (65536ths of a turn), 0.w
#   track<n>_mini.bin    the track small (a pixel for 24 × 24), for the corner of the screen
#   sprites.bin          the cars and their shadow, smoke, the start lights, the minimap's dots, the title's
#                        letters and the font; sine.bin, atan.bin the tables
#   assets.i             where everything is, and each track's sizes
#   preview.png          a look at the tracks (not used by the game)
#
# Where the way crosses itself, the stretch over the crossing is raised (up='cross'): drawn on the layer over the
# cars, with ramps, railings and a shadow as far off as it is high; the ground is drawn from the rest of the way.
# A track's jumps are ramps across the road (yellow and black): where it says, or so many on its straightest
# stretches (straights()), where a car has room to land; its tunnel a see-through roof with lamps; patches of oil
# and puddles (of mud on gravel) on the road here and there, off its middle to one side or the other. A big jump
# (leaps) is a bigger ramp before a gap across the way, water or (in the desert) a chasm, the road on a causeway
# through it before and after: too slow and a car falls in, off straight and it lands beside the road. A river
# (river) winds across a track's land: wherever the way crosses it there is no bridge, a big ramp before it.
#
# A track is drawn from its middle line: a closed curve through a few points, and each pixel is what its
# distance from that line makes it (the road, a kerb in the corners, grass or a sand trap, the wall), with the
# land beyond the wall the track's own (the docks, a pine forest, a red desert, fields, snow). Its ground is
# tarmac, gravel (the fields: no kerbs, hay bales for walls) or snow (snowbanks, deep snow beside the road, ice
# on it here and there): the game gives each its grip, and the way's corner speeds are slower on the loose ones. Ground that repeats is drawn
# with patterns that repeat every 32 pixels, so most of its tiles are the same few.
import os; os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', '..', '..', '..', 'HD', 'examples', 'asm', 'grandslide'))  # writes beside the game, in HD/examples/asm/grandslide
import math, random, struct, zlib

random.seed(1986)

# ── The palette ──────────────────────────────────────────────────────────────────
PAL = [(0, 0, 0, 0)] * 256
NAME = {}
def col(name, index, rgb, alpha=255):
    PAL[index] = (*rgb, alpha)
    NAME[name] = index

for i, c in enumerate([(84, 86, 92), (78, 80, 86), (72, 74, 80), (92, 94, 100), (66, 68, 74), (58, 60, 66)]):
    col(f'asp{i}', 1 + i, c)
col('line', 8, (236, 236, 228)); col('black', 9, (26, 26, 30))
col('kerbr', 10, (206, 48, 40)); col('kerbw', 11, (240, 240, 234)); col('kerbr2', 12, (168, 34, 30))
for i, c in enumerate([(98, 164, 66), (88, 152, 60), (106, 172, 72), (80, 142, 54), (114, 180, 78), (70, 128, 48)]):
    col(f'g{i}', 16 + i, c)
for i, c in enumerate([(224, 200, 146), (210, 184, 130), (236, 214, 160), (196, 170, 116)]):
    col(f'sand{i}', 24 + i, c)
col('wall0', 32, (214, 214, 208)); col('wall1', 33, (176, 176, 170)); col('wall2', 34, (120, 120, 116))
col('wall3', 35, (70, 72, 70)); col('tyre0', 36, (38, 38, 42)); col('tyre1', 37, (74, 74, 80)); col('tyre2', 38, (230, 230, 226))
# the docks
col('con0', 40, (178, 176, 168)); col('con1', 41, (166, 164, 156)); col('con2', 42, (144, 142, 134)); col('con3', 43, (186, 184, 176))
col('sea0', 44, (38, 94, 148)); col('sea1', 45, (48, 108, 164)); col('sea2', 46, (64, 128, 182)); col('foam', 47, (206, 228, 242))
for i, (a, b) in enumerate([((182, 62, 50), (140, 44, 36)), ((52, 96, 166), (36, 70, 126)), ((224, 134, 42), (178, 102, 28)),
                            ((64, 136, 94), (46, 102, 70)), ((210, 210, 204), (164, 164, 158))]):
    col(f'box{i}', 48 + 2 * i, a); col(f'box{i}d', 49 + 2 * i, b)
# the pine forest
col('fl0', 58, (66, 94, 50)); col('fl1', 59, (58, 84, 44)); col('fl2', 60, (74, 102, 56)); col('fl3', 61, (52, 76, 40))
col('pine0', 62, (48, 110, 62)); col('pine1', 63, (36, 90, 50)); col('pine2', 64, (26, 70, 40)); col('pine3', 65, (68, 136, 80))
col('pine4', 66, (18, 54, 32))
# the red desert
col('ds0', 68, (216, 158, 96)); col('ds1', 69, (204, 146, 86)); col('ds2', 70, (226, 172, 108)); col('ds3', 71, (192, 134, 78))
col('rock0', 72, (158, 92, 58)); col('rock1', 73, (128, 70, 44)); col('rock2', 74, (186, 120, 80)); col('rock3', 75, (98, 52, 34))
col('cact0', 76, (82, 140, 66)); col('cact1', 77, (58, 108, 48))
# the grandstand
col('roof0', 80, (196, 64, 52)); col('roof1', 81, (156, 46, 38)); col('seat', 82, (84, 88, 100))
for i, c in enumerate([(232, 70, 64), (70, 130, 230), (244, 206, 70), (246, 246, 240), (70, 190, 100), (246, 150, 50), (200, 120, 220)]):
    col(f'fan{i}', 84 + i, c)
# the bridges: a crane's steel, planks, a rock arch (the rocks' colours)
col('steel0', 92, (236, 186, 44)); col('steel1', 93, (196, 146, 26)); col('steel2', 94, (146, 104, 18)); col('steel3', 95, (60, 50, 30))
col('wood0', 96, (160, 110, 64)); col('wood1', 97, (130, 86, 48)); col('wood2', 98, (98, 62, 34))
col('shade', 100, (0, 0, 0), 96)                         # what a bridge or a tree throws, over the cars too
col('shade2', 101, (0, 0, 0), 60)
# a jump's ramp, a tunnel's roof (the cars seen dimly under it), its lamps and its mouths
col('kick0', 102, (244, 204, 44)); col('kick1', 103, (44, 40, 34)); col('kick2', 104, (255, 244, 170))
col('roof', 105, (54, 36, 28), 190); col('roof_lamp', 106, (255, 214, 140), 230); col('portal', 107, (66, 42, 30), 245)
col('deck0', 108, (98, 100, 106)); col('deck1', 109, (90, 92, 98))
col('abyss0', 110, (30, 18, 14)); col('abyss1', 111, (58, 34, 24))
# gravel and the fields round it, hay bales
for i, c in enumerate([(170, 150, 118), (156, 136, 106), (184, 164, 132), (138, 120, 92), (120, 104, 80)]):
    col(f'gv{i}', 112 + i, c)
for i, c in enumerate([(206, 180, 96), (192, 166, 84), (218, 194, 112), (176, 150, 72)]):
    col(f'fd{i}', 117 + i, c)
col('hay0', 121, (232, 200, 112)); col('hay1', 122, (198, 164, 78)); col('hay2', 123, (138, 106, 44))
# snow: the packed road, deep snow, ice, a snowbank's shade
for i, c in enumerate([(200, 207, 220), (188, 196, 210), (212, 218, 230), (168, 178, 196)]):
    col(f'sn{i}', 124 + i, c)
col('snw0', 183, (244, 247, 252)); col('snw1', 184, (230, 236, 246)); col('snw2', 185, (255, 255, 255))
col('ice0', 186, (172, 212, 238)); col('ice1', 187, (146, 192, 226)); col('ice2', 188, (222, 242, 252))
col('snb0', 189, (184, 198, 222)); col('snb1', 190, (150, 168, 200))
# oil (its sheen), water, mud
col('oil0', 215, (22, 20, 26)); col('oil1', 216, (40, 36, 46)); col('oil2', 217, (96, 72, 128)); col('oil3', 218, (58, 112, 118))
col('wet0', 219, (66, 104, 146)); col('wet1', 220, (96, 136, 176)); col('wet2', 221, (196, 220, 238))
col('mud0', 222, (92, 78, 60)); col('mud1', 223, (116, 100, 78))
for i, c in enumerate([(116, 164, 70), (104, 152, 62), (128, 174, 80), (94, 138, 56)]):
    col(f'md{i}', 227 + i, c)                     # a meadow
col('rain0', 224, (190, 210, 240), 185); col('rain1', 225, (230, 240, 255), 235); col('flake', 226, (255, 255, 255), 230)
# the cars: four colours, dark to light, and what they share
CARS = [((112, 18, 18), (186, 34, 30), (232, 72, 56), (255, 156, 126)),
        ((18, 40, 116), (40, 82, 204), (84, 134, 244), (170, 206, 255)),
        ((146, 106, 8), (222, 170, 18), (252, 212, 64), (255, 244, 170)),
        ((18, 88, 40), (38, 150, 70), (82, 204, 104), (176, 244, 176))]
for k, cs in enumerate(CARS):
    for j, c in enumerate(cs): col(f'car{k}_{j}', 128 + 8 * k + j, c)
col('glass', 160, (36, 52, 76)); col('glass2', 161, (112, 144, 176)); col('wheel', 162, (22, 22, 24)); col('lamp', 163, (255, 240, 150))
col('ol', 164, (14, 14, 18)); col('stripe', 165, (246, 246, 240)); col('carshade', 166, (0, 0, 0), 110); col('rear', 167, (200, 30, 30))
col('smoke0', 170, (214, 214, 214), 170); col('smoke1', 171, (226, 226, 226), 120); col('smoke2', 172, (236, 236, 236), 70)
col('dust0', 173, (210, 170, 120), 160); col('dust1', 174, (222, 186, 140), 100)
col('lamp_off', 176, (52, 30, 30)); col('lamp_r', 177, (255, 48, 36)); col('lamp_r2', 178, (255, 140, 110))
col('lamp_g', 179, (40, 230, 90)); col('lamp_g2', 180, (170, 255, 190)); col('housing', 181, (28, 28, 32)); col('lamp_goff', 182, (24, 52, 32))
# the font, the HUD and the minimap
col('hud', 192, (250, 250, 244)); col('hud2', 193, (16, 16, 28)); col('hudy', 194, (255, 222, 70)); col('hudy2', 195, (70, 40, 0))
col('panel', 196, (0, 0, 0), 130)
col('map_road', 200, (226, 226, 226), 235); col('map_edge', 201, (24, 24, 24), 200); col('map_bg', 202, (0, 0, 0), 110)
col('map_start', 203, (255, 70, 60))
# the title's letters
for i, c in enumerate([(255, 244, 150), (255, 220, 80), (255, 186, 50), (250, 146, 34), (236, 104, 28), (206, 64, 24)]):
    col(f'ti{i}', 208 + i, c)
col('tiol', 214, (40, 10, 4))

def rgb(i): return PAL[i][:3]

# ── Tables ───────────────────────────────────────────────────────────────────────
SINE = [round(math.sin(2 * math.pi * i / 1024) * 16384) for i in range(1024 + 256)]
ATAN = [round(math.atan(i / 256) / (2 * math.pi) * 65536) for i in range(257)]

# ── Pictures ─────────────────────────────────────────────────────────────────────
class Pic:
    def __init__(self, w, h, fill=0): self.w, self.h, self.p = w, h, bytearray([fill]) * (w * h)
    def get(self, x, y): return self.p[y * self.w + x] if 0 <= x < self.w and 0 <= y < self.h else 0
    def put(self, x, y, c):
        x, y = int(round(x)), int(round(y))
        if 0 <= x < self.w and 0 <= y < self.h: self.p[y * self.w + x] = NAME[c] if isinstance(c, str) else c
    def rect(self, x, y, w, h, c):
        for j in range(y, y + h):
            for i in range(x, x + w): self.put(i, j, c)
    def disc(self, cx, cy, r, c):
        for j in range(int(cy - r) - 1, int(cy + r) + 2):
            for i in range(int(cx - r) - 1, int(cx + r) + 2):
                if (i - cx) ** 2 + (j - cy) ** 2 <= r * r: self.put(i, j, c)
    def outline(self, c='ol'):
        out = bytearray(self.p)
        for y in range(self.h):
            for x in range(self.w):
                if self.p[y * self.w + x] == 0 and any(self.get(x + dx, y + dy) not in (0, NAME[c])
                                                       for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                    out[y * self.w + x] = NAME[c]
        self.p = out
        return self
    def flat(self): return bytes(self.p)

def hashed(seed, choices):
    # a 32 × 32 pattern of the colours given (weighted by repeats), the same wherever it is drawn
    r = random.Random(seed)
    return [NAME[r.choice(choices)] for _ in range(32 * 32)]

ASPHALT = hashed(1, ['asp0'] * 7 + ['asp1'] * 5 + ['asp2'] * 3 + ['asp3'] * 2 + ['asp4'])
GRASS_A = hashed(2, ['g0'] * 6 + ['g2'] * 2 + ['g3'])
GRASS_B = hashed(3, ['g1'] * 6 + ['g3'] * 2 + ['g4'])
SAND = hashed(4, ['sand0'] * 5 + ['sand1'] * 3 + ['sand2'] * 2 + ['sand3'])
CONCRETE = hashed(5, ['con0'] * 6 + ['con1'] * 3 + ['con3'])
FLOOR = hashed(6, ['fl0'] * 5 + ['fl1'] * 4 + ['fl2'] * 2 + ['fl3'])
DESERT = hashed(7, ['ds0'] * 6 + ['ds1'] * 3 + ['ds2'] * 2 + ['ds3'])
SEA = hashed(8, ['sea0'] * 5 + ['sea1'] * 4 + ['sea2'])
GRAVEL = hashed(9, ['gv0'] * 6 + ['gv1'] * 4 + ['gv2'] * 3 + ['gv3'] * 2 + ['gv4'])
GRAVEL_DEEP = hashed(10, ['gv3'] * 5 + ['gv1'] * 3 + ['gv4'] * 3 + ['gv2'])
FIELD = hashed(11, ['fd0'] * 6 + ['fd1'] * 3 + ['fd2'] * 3 + ['fd3'])
SNOW_ROAD = hashed(12, ['sn0'] * 6 + ['sn1'] * 4 + ['sn2'] * 3 + ['sn3'])
SNOW_DEEP = hashed(13, ['snw0'] * 6 + ['snw1'] * 3 + ['snw2'] * 3)
ICE = hashed(14, ['ice0'] * 6 + ['ice1'] * 3 + ['ice2'] * 2)
MEADOW = hashed(15, ['md0'] * 6 + ['md1'] * 4 + ['md2'] * 3 + ['md3'] * 2)
GROUND = {'docks': 'tarmac', 'forest': 'tarmac', 'desert': 'tarmac', 'fields': 'gravel', 'snow': 'snow', 'meadow': 'tarmac'}

# ── The tracks ───────────────────────────────────────────────────────────────────
R = 30                  # half the road's width
G = 22                  # the grass beside it, to the wall
WALL = 6
OUT = R + G + WALL      # beyond: the land around

TRACKS = [
    dict(name='DOCKSIDE', oil=2, puddles=1, theme='docks', w=60, h=40, bridge=1500, stand=(150, -1), jumps=1, leaps=1,
         pts=[(470, 556), (740, 548), (850, 540), (884, 480), (884, 180), (860, 118), (790, 104),
              (716, 140), (712, 250), (650, 330), (520, 330), (420, 270), (380, 170), (290, 106), (170, 120),
              (112, 220), (110, 380), (126, 480), (160, 540), (230, 558)],
         sea=[(0, 600, 960, 640), (0, 0, 60, 640)]),
    dict(name='PINE RIDGE', oil=1, puddles=2, theme='forest', w=64, h=44, bridge=1200, stand=(120, -1), jumps=1, leaps=1,
         pts=[(112, 430), (128, 250), (196, 140), (320, 104), (440, 150), (480, 270), (556, 352),
              (680, 318), (750, 200), (870, 128), (950, 220), (944, 420), (912, 530), (840, 596), (700, 612),
              (540, 612), (440, 600), (350, 606), (220, 634), (150, 612), (118, 540)],
         sea=[(560, 450, 820, 520)]),
    dict(name='RED MESA', oil=2, theme='desert', w=56, h=56, bridge=1300, stand=(130, 1), jumps=1, leaps=1,
         pts=[(560, 796), (290, 786), (150, 724), (118, 610), (196, 508), (420, 480), (528, 404),
              (480, 300), (300, 262), (160, 206), (150, 112), (300, 88), (600, 96), (764, 140), (796, 262),
              (700, 344), (640, 456), (704, 566), (790, 650), (796, 746), (700, 792)],
         sea=[]),
    dict(name='CROSSWAYS', oil=2, puddles=1, theme='docks', w=64, h=44, up='cross', jumps=[0.37], stand=(150, -1),
         pts=[(900, 420), (860, 540), (700, 590), (560, 460), (400, 300), (260, 165), (110, 215), (92, 365),
              (115, 520), (260, 575), (400, 445), (560, 285), (700, 155), (860, 200), (905, 330)],
         sea=[]),
    dict(name='CANYON RUN', oil=2, theme='desert', w=64, h=48, tunnel=(0.11, 0.21), jumps=[0.47], leaps=1, stand=(110, 1),
         pts=[(150, 480), (150, 360), (200, 190), (340, 110), (520, 100), (700, 110), (860, 150), (930, 290),
              (920, 460), (850, 600), (700, 660), (560, 600), (480, 470), (380, 420), (300, 520), (260, 650),
              (180, 670), (148, 590)],
         sea=[]),
    dict(name='HAYFIELDS', puddles=3, theme='fields', w=64, h=48, jumps=2, stand=(130, 1),
         pts=[(560, 690), (300, 688), (160, 640), (110, 520), (130, 380), (230, 300), (360, 300), (440, 220),
              (400, 120), (520, 80), (700, 96), (860, 150), (930, 270), (880, 380), (760, 420), (720, 520),
              (800, 610), (720, 680)],
         sea=[]),
    dict(name='FROSTBITE', theme='snow', w=60, h=44, jumps=1, ice=3, stand=(130, 1),
         pts=[(460, 630), (250, 630), (130, 560), (110, 420), (170, 290), (300, 240), (400, 170), (530, 100),
              (700, 90), (840, 150), (880, 290), (800, 400), (690, 430), (640, 520), (580, 610)],
         sea=[(270, 340, 560, 520)]),
    dict(name='RIVERSIDE', theme='meadow', w=64, h=48, oil=1, puddles=1, stand=(130, 1),
         pts=[(560, 700), (300, 700), (150, 660), (100, 560), (100, 420), (100, 260), (130, 140), (220, 90),
              (320, 110), (370, 200), (380, 320), (385, 440), (410, 520), (480, 565), (550, 545), (600, 470),
              (610, 350), (615, 230), (650, 140), (730, 95), (830, 100), (900, 160), (922, 280), (922, 430),
              (905, 570), (850, 660), (730, 700)],
         river=[(-20, 330), (250, 372), (500, 344), (760, 384), (1050, 352)], sea=[]),
]

def catmull(pts):
    out = []
    n = len(pts)
    for i in range(n):
        p0, p1, p2, p3 = pts[i - 1], pts[i], pts[(i + 1) % n], pts[(i + 2) % n]
        k = max(4, int(math.dist(p1, p2) / 2))
        for j in range(k):
            t = j / k
            t2, t3 = t * t, t * t * t
            out.append(tuple(0.5 * (2 * p1[a] + (-p0[a] + p2[a]) * t + (2 * p0[a] - 5 * p1[a] + 4 * p2[a] - p3[a]) * t2
                                    + (-p0[a] + 3 * p1[a] - 3 * p2[a] + p3[a]) * t3) for a in (0, 1)))
    return out

def resample(poly, step):
    # the closed line, a point every `step` pixels along it from its first
    pts = poly + [poly[0]]
    out, carry = [pts[0]], 0.0
    for a, b in zip(pts, pts[1:]):
        seg = math.dist(a, b)
        d = step - carry
        while d <= seg:
            t = d / seg
            out.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t))
            d += step
        carry = seg - (d - step)
    if math.dist(out[-1], out[0]) < step * 0.5: out.pop()
    return out

STEP = 4                # the middle line, a point every 4 pixels
LEAP_RAMP = 24          # a big jump: its ramp …
LEAP_GAP = 72           # … the gap after it (a car flies fwd / 16 frames off it, fwd² / 4096 pixels: over the gap
                        # at 4/5 of the top speed, 160 pixels at the most)
LEAP_LEAD = 48          # … water beside the road before the ramp, and after the gap (a car flying fast lands
LEAP_LAND = 40          # beyond it; one only just fast enough on it, and off it if it was not going straight)
LEAP_WIDE = OUT + 12    # … how far from the middle line the water reaches
LEAP_RUN = 22           # points of the way (16 pixels) before the ramp where a car that fell in starts again
SPAN = 150              # a stretch raised over the way: so far each way from where it crosses
RAMP = 90               # its ramps up and down
HIGH = 12               # how high it is at the top: its shadow so far off

def build(tr):
    # (tr is the track: its points, its size)
    W, H = tr['w'] * 16, tr['h'] * 16
    P = resample(catmull(tr['pts']), STEP)
    n = len(P)
    L = n * STEP
    # directions and how sharply the way turns (signed: + to the right), smoothed
    ang = []
    for i in range(n):
        a, b = P[i - 1], P[(i + 1) % n]
        ang.append(math.atan2(b[1] - a[1], b[0] - a[0]))
    curv = []
    for i in range(n):
        d = ang[(i + 1) % n] - ang[i - 1]
        d = (d + math.pi) % (2 * math.pi) - math.pi
        curv.append(d / (2 * STEP))
    def smooth(v, k):
        return [sum(v[(i + j) % n] for j in range(-k, k + 1)) / (2 * k + 1) for i in range(n)]
    curv = smooth(curv, 3)
    sharp = smooth([abs(c) for c in curv], 8)
    # a stretch raised over the rest (where the way crosses itself): its points, from where it is nearest
    # another part of the way, SPAN each way along it (its ramps RAMP of that)
    E = None
    if tr.get('up') == 'cross':
        best = (1e9, 0)
        for i in range(0, n, 2):
            for j in range(i + 100, n, 2):
                if n - (j - i) < 100: continue
                d = math.dist(P[i], P[j])
                if d < best[0]: best = (d, i)
        c = best[1]
        E = (c - SPAN // STEP, c + SPAN // STEP)
    def raised(i): return E is not None and E[0] <= i <= E[1]
    ground = field(P, n, W, H, lambda i: not raised(i))
    upper = field(P, n, W, H, raised) if E else None
    DIST, SIDE, ALONG, NEAR = ground
    # parts of the way far apart along it must be far apart on the map too, with a wall between them (but where
    # it is raised over itself)
    for i in range(0, n, 4):
        for j in range(i + 60, n, 4):
            if n - (j - i) < 60: continue
            if E and (E[0] - 40 <= i <= E[1] + 40 or E[0] - 40 <= j <= E[1] + 40): continue
            d = math.dist(P[i], P[j])
            if d < 2 * (R + G) + 4: print(f'  {tr["name"]}: {P[i]} and {P[j]} only {d:.0f} apart')
    return dict(W=W, H=H, P=P, n=n, L=L, ang=ang, curv=curv, sharp=sharp, DIST=DIST, SIDE=SIDE, ALONG=ALONG,
                NEAR=NEAR, E=E, UP=upper)

FAR = OUT + 40

def field(P, n, W, H, keep):
    # each pixel's distance from the middle line (only its points keep allows), its side and how far round the
    # way it is: coarsely for each 4 × 4 cell first, then exactly near the line
    CW, CH = W // 4, H // 4
    cd = [1e9] * (CW * CH)
    ci = [0] * (CW * CH)
    for i in range(0, n, 2):
        if not (keep(i) and keep((i + 2) % n)): continue
        ax, ay = P[i]
        bx, by = P[(i + 2) % n]
        dx, dy = bx - ax, by - ay
        l2 = dx * dx + dy * dy or 1
        x0, x1 = max(0, int((min(ax, bx) - FAR) // 4)), min(CW - 1, int((max(ax, bx) + FAR) // 4))
        y0, y1 = max(0, int((min(ay, by) - FAR) // 4)), min(CH - 1, int((max(ay, by) + FAR) // 4))
        for cy in range(y0, y1 + 1):
            py = cy * 4 + 2
            row = cy * CW
            for cx in range(x0, x1 + 1):
                px = cx * 4 + 2
                t = ((px - ax) * dx + (py - ay) * dy) / l2
                t = 0 if t < 0 else 1 if t > 1 else t
                qx, qy = px - ax - dx * t, py - ay - dy * t
                d = qx * qx + qy * qy
                k = row + cx
                if d < cd[k]:
                    cd[k] = d
                    ci[k] = i
    cd = [math.sqrt(v) for v in cd]
    DIST = [FAR] * (W * H)
    SIDE = [0] * (W * H)
    ALONG = [0.0] * (W * H)
    NEAR = [0] * (W * H)
    seg = [(P[i][0], P[i][1], P[(i + 1) % n][0] - P[i][0], P[(i + 1) % n][1] - P[i][1]) for i in range(n)]
    ok = [keep(i) and keep((i + 1) % n) for i in range(n)]
    for y in range(H):
        crow = (y // 4) * CW
        for x in range(W):
            c = crow + x // 4
            k = y * W + x
            if cd[c] > OUT + 14:
                DIST[k] = max(cd[c], OUT + 14)
                continue
            best, bs, bt, bi = 1e9, 0, 0.0, 0
            j0 = ci[c]
            for j in range(j0 - 4, j0 + 5):
                j %= n
                if not ok[j]: continue
                ax, ay, dx, dy = seg[j]
                l2 = dx * dx + dy * dy or 1
                t = ((x - ax) * dx + (y - ay) * dy) / l2
                t = 0 if t < 0 else 1 if t > 1 else t
                qx, qy = x - ax - dx * t, y - ay - dy * t
                d = qx * qx + qy * qy
                if d < best: best, bs, bt, bi = d, dx * (y - ay) - dy * (x - ax), (j + t) * STEP, j
            DIST[k] = math.sqrt(best)
            SIDE[k] = 1 if bs > 0 else -1
            ALONG[k] = bt
            NEAR[k] = bi
    return DIST, SIDE, ALONG, NEAR

# What a pixel of the ground is
ROAD, KERB, LINE, START, GRASS, SANDY, WALLC, TYRE, LAND, RAMPC, PIT, BIGRAMP, ICY, OILY, WET = range(15)

def classify(g, k):
    d = g['DIST'][k]
    if d >= OUT: return LAND
    i = g['NEAR'][k]
    sharp = g['sharp'][i]
    if d >= R + G: return TYRE if sharp > 1 / 120 else WALLC
    if d >= R:
        outside = g['SIDE'][k] * g['curv'][i] < 0
        return SANDY if outside and sharp > 1 / 100 and d > R + 3 else GRASS
    along = g['ALONG'][k]
    if along < 6 or along > g['L'] - 6: return START
    if d >= R - 5 and sharp > 1 / 160: return KERB
    if R - 3 <= d < R - 1: return LINE
    return ROAD

def paint(tr, g):
    W, H = g['W'], g['H']
    img = bytearray(W * H)
    cls = bytearray(W * H)
    D, S, A = g['DIST'], g['SIDE'], g['ALONG']
    theme = tr['theme']
    ground = GROUND[theme]
    land = {'docks': CONCRETE, 'forest': FLOOR, 'desert': DESERT, 'fields': FIELD, 'snow': SNOW_DEEP, 'meadow': MEADOW}[theme]
    road = {'tarmac': ASPHALT, 'gravel': GRAVEL, 'snow': SNOW_ROAD}[ground]
    for y in range(H):
        for x in range(W):
            k = y * W + x
            c = classify(g, k)
            cls[k] = c
            p = (y & 31) * 32 + (x & 31)
            if c == ROAD:
                v = road[p]
                if ground != 'tarmac' and abs(abs(S[k] * D[k]) - 12) < 3 and (x * 5 + y * 3) % 7:   # the ruts
                    v = NAME['gv3' if ground == 'gravel' else 'sn3']
            elif c == START:
                lat = int((S[k] * D[k] + 64) // 6)
                v = NAME['kerbw'] if (lat + int(A[k] // 6)) % 2 else NAME['black']
            elif c == KERB:                     # (gravel, snow: no kerbs, the road to its edge)
                v = (NAME['kerbr'] if int(A[k] // 8) % 2 else NAME['kerbw']) if ground == 'tarmac' else road[p]
            elif c == LINE: v = NAME['line' if ground == 'tarmac' else 'gv3' if ground == 'gravel' else 'sn3']
            elif c == GRASS:
                v = SNOW_DEEP[p] if ground == 'snow' else (GRASS_A if ((x + y) >> 4) & 1 else GRASS_B)[p]
            elif c == SANDY: v = {'tarmac': SAND, 'gravel': GRAVEL_DEEP, 'snow': SNOW_DEEP}[ground][p]
            elif c in (WALLC, TYRE) and ground == 'gravel':      # a row of round hay bales
                d = D[k] - R - G
                u = A[k] % 7
                r2 = (u - 3.5) ** 2 + (d - 3) ** 2
                v = NAME['hay1' if r2 < 2 or 5 < r2 < 7 else 'hay0' if r2 < 10 else 'hay2']
            elif c in (WALLC, TYRE) and ground == 'snow':        # a snowbank, lit from the top left
                d = D[k] - R - G
                v = NAME['snb1' if d < 1 else 'snb0' if d < 2.5 else 'snw2' if d < 4.5 else 'snw1']
            elif c == WALLC:
                d = D[k] - R - G
                v = NAME['wall3' if d < 1 else 'wall0' if d < 3 else 'wall1' if d < 5 else 'wall2']
            elif c == TYRE:
                d = D[k] - R - G
                u = A[k] % 6
                v = NAME['tyre1' if (u - 3) ** 2 + (d - 3) ** 2 < 4 else 'tyre0']
                if int(A[k] // 6) % 4 == 0 and (u - 3) ** 2 + (d - 3) ** 2 < 5: v = NAME['tyre2']
            else:
                v = land[p]
                if theme == 'docks' and (x % 64 == 0 or y % 64 == 0): v = NAME['con2']
                if theme == 'fields' and (x + 2 * y) % 9 < 2: v = NAME['fd3']    # (its rows, mown)
            img[k] = v
    # the big jumps, on the longest straight stretches; then the jumps' ramps across the road: where the track
    # says, or as many as it says on its straightest stretches
    leaps = tr.get('leaps', [])
    if isinstance(leaps, int): leaps = leap_spots(tr, g, leaps)
    g['leaps'] = [f * g['L'] for f in leaps]
    for at_s in g['leaps']:
        leap(tr, g, img, cls, at_s)
    if tr.get('river'):                         # a river, jumped wherever the way crosses it
        g['leaps'] += river(tr, g, img, cls)
        leaps = [x / g['L'] for x in g['leaps']]
    jumps = tr.get('jumps', [])
    if isinstance(jumps, int): jumps = straights(tr, g, jumps, taken=leaps)
    for f in jumps:
        kicker(g, img, cls, f * g['L'])
    ices = []
    if tr.get('ice'):                           # ice on the road, on stretches straight enough to slide along
        ices = straights(tr, g, tr['ice'], 20, 30, taken=jumps, lo=0.1, hi=0.9)
        for f in ices:
            ice(tr, g, img, cls, f * g['L'])
    taken = list(jumps) + ices + [f + d for f in leaps for d in (0, 0.04, 0.08)]
    for kind in ('oil', 'water'):               # oil and puddles, anywhere but on the others
        taken += patches(tr, g, img, cls, kind, tr.get('oil' if kind == 'oil' else 'puddles', 0), taken)
    g['cls'] = cls
    # the grid's boxes behind the line
    L = g['L']
    for row in range(2):
        for lane in (-1, 1):
            s = L - 22 - 30 * row - (8 if lane > 0 else 0)
            mark(g, img, s, lane * 13)
    return img, cls

def straights(tr, g, count, before=10, after=60, taken=(), lo=0.12, hi=0.85):
    # places for jumps: where the way is straight a little before and long after (the car lands on the straight),
    # far from the start, from each other (and from those taken), from a raised stretch, a tunnel or a bridge;
    # as fractions of the way round
    n, sharp = g['n'], g['sharp']
    score = [max(sharp[(i + j) % n] for j in range(-before, after, 2)) for i in range(n)]
    avoid = []
    if g['E']: avoid.append((g['E'][0] - 40, g['E'][1] + 40))
    if 'tunnel' in tr: avoid.append((tr['tunnel'][0] * n - 40, tr['tunnel'][1] * n + 40))
    if tr.get('bridge') and before > 10: avoid.append((tr['bridge'] // STEP - 30, tr['bridge'] // STEP + 30))
    picked = [round(f * n) for f in taken]
    for i in sorted(range(n), key=lambda i: score[i]):
        if not lo * n < i < hi * n: continue
        if any(a <= i + j <= b for a, b in avoid for j in range(-before, after + 1, 4)): continue
        if any(min(abs(i - j), n - abs(i - j)) < n // 4 for j in picked): continue
        picked.append(i)
        if len(picked) == count + len(taken): break
    return sorted(i / n for i in picked[len(taken):])

def reach_speed(g):
    if 'reach' not in g: g['reach'] = reach(g)
    return g['reach']

def reach(g):
    # how fast a car can be at each point of the middle line, pixels a frame: no faster than its corners let it
    # (as the way's speeds say), speeding up out of them as the game's gas does (18/256 a frame², less a drag of
    # 90/4096 of the speed: 3.2 at the most)
    n = g['n']
    cap = [min(TOP, TURN * g['grip'] / (abs(c) or 1e-6)) for c in g['curv']]
    out, v = [0.0] * n, min(cap)
    for _ in range(2):                          # (round twice: from the start the second time)
        for i in range(n):
            v = min(cap[i], v + (18 / 256 - v * 90 / 4096) * STEP / max(v, 0.3))
            out[i] = v
    return out

def leap_spots(tr, g, count):
    # places for big jumps: where a car can be going 6/7 of its top speed at the ramp, and the way is straight from a
    # little before it to well past where it lands; far from the start, each other, a bridge, a tunnel; as fractions
    n, sharp = g['n'], g['sharp']
    v = reach(g)
    before, after = 120 // STEP, 180 // STEP    # straight from a little before (out of a corner a car needs a while
                                                # to go straight) to beyond where the fastest lands
    straight = [max(sharp[(i + j) % n] for j in range(-before, after, 2)) for i in range(n)]
    lake = range((-LEAP_LEAD - 24) // STEP, (LEAP_RAMP + LEAP_GAP + LEAP_LAND + 24) // STEP + 1, 4)
    avoid = []
    if g['E']: avoid.append((g['E'][0] - 30, g['E'][1] + 30))
    if 'tunnel' in tr: avoid.append((tr['tunnel'][0] * n - 8, tr['tunnel'][1] * n + 8))
    if tr.get('bridge'): avoid.append((tr['bridge'] // STEP - 30, tr['bridge'] // STEP + 30))
    picked = []
    for i in sorted(range(n), key=lambda i: straight[i]):
        if not 0.2 * n < i < 0.8 * n or v[i] < TOP * 6 / 7: continue
        if any(a <= i + j <= b for a, b in avoid for j in lake): continue
        if any(min(abs(i - j), n - abs(i - j)) < n // 4 for j in picked): continue
        picked.append(i)
        print(f'  {tr["name"]}: a big jump at {i / n:.2f} round, {v[i] / TOP:.0%} of the top speed there, '
              f'straight to {1 / max(straight[i], 1e-6):.0f} pixels round')
        if len(picked) == count: break
    return sorted(i / n for i in picked)

def open_curve(pts):
    # a curve through the points, not closed: its ends where the first and the last are
    q = [pts[0]] + pts + [pts[-1]]
    out = []
    for i in range(1, len(q) - 2):
        p0, p1, p2, p3 = q[i - 1], q[i], q[i + 1], q[i + 2]
        k = max(4, int(math.dist(p1, p2) / 2))
        for j in range(k):
            t = j / k
            t2, t3 = t * t, t * t * t
            out.append(tuple(0.5 * (2 * p1[a] + (-p0[a] + p2[a]) * t + (2 * p0[a] - 5 * p1[a] + 4 * p2[a] - p3[a]) * t2
                                    + (-p0[a] + 3 * p1[a] - 3 * p2[a] + p3[a]) * t3) for a in (0, 1)))
    return out + [pts[-1]]

RIVER = 28              # half a river's width of water …
BANK = 6                # … and its banks

def river(tr, g, img, cls):
    # the river along its points (an open curve), water between sandy banks over all it crosses (the road too,
    # the walls): where the way crosses it a big ramp just before, a lip just after → where each ramp begins
    W, H, L, n, P = g['W'], g['H'], g['L'], g['n'], g['P']
    D, A, S = g['DIST'], g['ALONG'], g['SIDE']
    pts = tr['river']
    line = open_curve(pts)
    near = [1e9] * (W * H)                      # each pixel's distance from the river's middle
    reach = RIVER + BANK + 1
    for qx, qy in line:
        for y in range(max(0, int(qy) - reach), min(H, int(qy) + reach + 1)):
            for x in range(max(0, int(qx) - reach), min(W, int(qx) + reach + 1)):
                d = math.hypot(x - qx, y - qy)
                if d < near[y * W + x]: near[y * W + x] = d
    for k in range(W * H):
        d = near[k]
        if d >= RIVER + BANK: continue
        y, x = divmod(k, W)
        p = (y & 31) * 32 + (x & 31)
        if d < RIVER:
            cls[k] = PIT
            e = RIVER - d
            img[k] = NAME['foam'] if e < 3 and (x + y) % 3 == 0 else NAME['sea2'] if e < 5 else SEA[p]
        elif cls[k] not in (ROAD, KERB, LINE, START):
            img[k] = SAND[p] if d < RIVER + BANK - 1 else NAME['sand3']
    # the crossings: from the first point of the way in the water to the last
    def wet(i):
        x, y = P[i % n]
        return near[int(y) * W + int(x)] < RIVER
    starts = []
    i = 0
    while i < n:
        if wet(i) and not wet(i - 1):
            j = i
            while wet(j + 1): j += 1
            s_in, s_out = i * STEP, (j + 1) * STEP
            at_s = s_in - LEAP_RAMP - 4
            starts.append(at_s)
            x, y, tx, ty = at(g, s_in)
            for py in range(max(0, int(y) - 60), min(H, int(y) + 61)):
                for px in range(max(0, int(x) - 60), min(W, int(x) + 61)):
                    k = py * W + px
                    if D[k] >= R - 3 or cls[k] == PIT: continue
                    a = (A[k] - at_s + L / 2) % L - L / 2
                    v = S[k] * D[k]
                    if 0 <= a < LEAP_RAMP:
                        cls[k] = BIGRAMP
                        img[k] = NAME['kick2' if a >= LEAP_RAMP - 3 else 'kick0' if int((a + abs(v) * 0.7) // 6) % 2 else 'kick1']
                    elif 0 <= (A[k] - s_out + L / 2) % L - L / 2 < 4:
                        img[k] = NAME['kick0' if int((v + 64) // 6) % 2 else 'kick1']
            v = reach_speed(g)[i]
            need = math.sqrt(4096 * (LEAP_RAMP + 4 + s_out - s_in + 8)) / 256
            print(f'  {tr["name"]}: over the river at {i / n:.2f} round, {s_out - s_in} pixels of water, '
                  f'{v / TOP:.0%} of the top speed there ({need / TOP:.0%} wanted)')
            i = j + 1
        i += 1
    return starts

def leap(tr, g, img, cls, s):
    # a big jump at s: its ramp, then a gap across the way, water or a chasm, the road on a causeway through it
    # before and after (water beside it), its shore rounded
    W, H, L = g['W'], g['H'], g['L']
    D, A, S = g['DIST'], g['ALONG'], g['SIDE']
    a0, a1 = -LEAP_LEAD, LEAP_RAMP + LEAP_GAP + LEAP_LAND
    mid, half = (a0 + a1) / 2, (a1 - a0) / 2 + 10
    g0, g1 = LEAP_RAMP, LEAP_RAMP + LEAP_GAP
    chasm = tr['theme'] == 'desert'
    x, y, tx, ty = at(g, s + mid)
    reach = int(half + LEAP_WIDE + 8)
    for py in range(max(0, int(y) - reach), min(H, int(y) + reach + 1)):
        for px in range(max(0, int(x) - reach), min(W, int(x) + reach + 1)):
            k = py * W + px
            d = D[k]
            if d >= LEAP_WIDE: continue
            a = (A[k] - s + L / 2) % L - L / 2
            e = ((a - mid) / half) ** 4 + (d / LEAP_WIDE) ** 4
            if e > 1: continue
            gap = g0 <= a < g1
            if d < R and not gap:                    # the causeway: the road, the big ramp on it, a lip after the gap
                v = S[k] * d
                if 0 <= a < LEAP_RAMP and d < R - 3:
                    cls[k] = BIGRAMP
                    img[k] = NAME['kick2' if a >= LEAP_RAMP - 3 else 'kick0' if int((a + abs(v) * 0.7) // 6) % 2 else 'kick1']
                elif g1 <= a < g1 + 4 and d < R - 3:
                    img[k] = NAME['kick0' if int((v + 64) // 6) % 2 else 'kick1']
                continue
            # in it: how far from its edge (the causeway's two ends, the shore)
            near = min(math.hypot(max(0, a - g0), max(0, d - R)), math.hypot(max(0, g1 - a), max(0, d - R)))
            shore = (1 - e ** 0.25) * 40
            edge = min(near, shore)
            cls[k] = PIT
            p = (py & 31) * 32 + (px & 31)
            if chasm:
                img[k] = NAME['rock2' if edge < 2 else 'rock1' if edge < 5 else 'rock3' if edge < 9 else 'abyss1' if edge < 15 else 'abyss0']
            elif near < 2:
                img[k] = NAME['wall2']
            else:
                img[k] = NAME['foam'] if edge < 5 and (px + py) % 3 == 0 else SEA[p]

def ice(tr, g, img, cls, s):
    # a patch of ice across the road at s, longer than wide, its edge ragged, a shine on it
    W, H, L = g['W'], g['H'], g['L']
    D, A, S = g['DIST'], g['ALONG'], g['SIDE']
    r = random.Random(round(s))
    bumps = [(r.uniform(0, 2 * math.pi), r.uniform(0.8, 1.15)) for _ in range(4)]
    x, y, tx, ty = at(g, s)
    for py in range(max(0, int(y) - 80), min(H, int(y) + 81)):
        for px in range(max(0, int(x) - 80), min(W, int(x) + 81)):
            k = py * W + px
            if cls[k] not in (ROAD, KERB, LINE): continue
            a = (A[k] - s + L / 2) % L - L / 2
            v = S[k] * D[k]
            ang = math.atan2(v / 26, a / 60)
            m = sum(f * max(0, math.cos(ang - b)) ** 3 for b, f in bumps) * 0.25 + 0.85
            e = (a / (60 * m)) ** 2 + (v / (26 * m)) ** 2
            if e > 1: continue
            cls[k] = ICY
            img[k] = NAME['ice2'] if abs((a - v * 0.6) % 23) < 1.2 and e < 0.7 else ICE[(py & 31) * 32 + (px & 31)]

def patches(tr, g, img, cls, kind, count, taken):
    # count patches of oil or water at places round the way not near those taken, each to one side of the middle
    r = random.Random(zlib.crc32((tr['name'] + kind).encode()))
    n, L = g['n'], g['L']
    placed = []
    for _ in range(400):
        if len(placed) == count: break
        f = r.uniform(0.08, 0.92)
        if any(min(abs(f - t) % 1, 1 - abs(f - t) % 1) < 0.05 for t in list(taken) + placed): continue
        if g['E'] and g['E'][0] - 30 <= f * n <= g['E'][1] + 30: continue
        if 'tunnel' in tr and tr['tunnel'][0] - 0.03 <= f <= tr['tunnel'][1] + 0.03: continue
        placed.append(f)
        slick(tr, g, img, cls, kind, f * L, r.uniform(-14, 14), r)
    return placed

def slick(tr, g, img, cls, kind, s, lat, r):
    # a patch of oil (its sheen in bands) or a puddle (mud on gravel; the sky in it) at s, lat pixels across the road
    W, H, L = g['W'], g['H'], g['L']
    D, A, S = g['DIST'], g['ALONG'], g['SIDE']
    la, lv = (12, 8) if kind == 'oil' else (17, 10)
    mud = GROUND[tr['theme']] == 'gravel'
    bumps = [(r.uniform(0, 2 * math.pi), r.uniform(0.8, 1.2)) for _ in range(5)]
    x, y, tx, ty = at(g, s)
    for py in range(max(0, int(y) - 32), min(H, int(y) + 33)):
        for px in range(max(0, int(x) - 32), min(W, int(x) + 33)):
            k = py * W + px
            if cls[k] not in (ROAD, KERB, LINE): continue
            a = (A[k] - s + L / 2) % L - L / 2
            v = S[k] * D[k] - lat
            ang = math.atan2(v / lv, a / la)
            m = sum(f * max(0, math.cos(ang - b)) ** 3 for b, f in bumps) * 0.25 + 0.8
            e = (a / (la * m)) ** 2 + (v / (lv * m)) ** 2
            if e > 1: continue
            if kind == 'oil':
                cls[k] = OILY
                band = (a * 0.7 + v * 1.3) % 9
                img[k] = NAME['oil0' if e > 0.75 else 'oil2' if 3 < band < 4.2 and e < 0.5 else 'oil3' if 5 < band < 6 and e < 0.5 else 'oil1']
            else:
                cls[k] = WET
                if e < 0.35 and abs((a - v) % 11) < 1.2: img[k] = NAME['wet2']
                else: img[k] = NAME[('mud0' if e < 0.6 else 'mud1') if mud else ('wet0' if e < 0.6 else 'wet1')]

def kicker(g, img, cls, s):
    # a ramp across the road at s: yellow and black, its top edge light; a car over it fast flies
    x, y, tx, ty = at(g, s)
    nx, ny = -ty, tx
    W, H = g['W'], g['H']
    for py in range(int(y) - 40, int(y) + 41):
        for px in range(int(x) - 40, int(x) + 41):
            if not (0 <= px < W and 0 <= py < H): continue
            u = (px - x) * tx + (py - y) * ty
            v = (px - x) * nx + (py - y) * ny
            if -7 <= u < 7 and abs(v) < R - 3:
                k = py * W + px
                img[k] = NAME['kick2' if u >= 5 else 'kick0' if int((v + 64) // 6) % 2 else 'kick1']
                cls[k] = RAMPC

def raised_deck(tr, g, over):
    # the stretch raised over the way, on the layer over the cars: its road and railings, and its shadow on the
    # ground further off the higher it is
    if not g['E']: return
    D, S, A, N = g['UP']
    W, H = g['W'], g['H']
    s0, s1 = g['E'][0] * STEP, g['E'][1] * STEP
    def height(a): return HIGH * max(0.0, min(1.0, (a - s0) / RAMP, (s1 - a) / RAMP))
    on = [k for k in range(W * H) if D[k] < R + 4 and s0 + 1 < A[k] < s1 - 1]     # (its ends cut square: open to the road)
    deck = set(on)
    for k in on:
        y, x = divmod(k, W)
        h = height(A[k])
        tx, ty = x + round(h * 0.5), y + round(h * 0.8)
        if 0 <= tx < W and 0 <= ty < H:
            t = ty * W + tx
            if t not in deck and over[t] in (0, NAME['shade']): over[t] = NAME['shade']
    for k in on:
        d = D[k]
        y, x = divmod(k, W)
        p = (y & 31) * 32 + (x & 31)
        over[k] = (ASPHALT[p] if d < R - 3 else NAME['line'] if d < R - 1 else NAME['wall0'] if d < R + 2 else NAME['wall2'])

def tunnel(tr, g, over):
    # a roof over the way from f0 to f1 round it, the cars seen dimly under it; lamps along it, darker mouths
    if 'tunnel' not in tr: return
    f0, f1 = tr['tunnel']
    s0, s1 = f0 * g['L'], f1 * g['L']
    D, A, S = g['DIST'], g['ALONG'], g['SIDE']
    for k in range(g['W'] * g['H']):
        if D[k] >= OUT + 6 or not s0 <= A[k] <= s1: continue
        a = A[k]
        if a - s0 < 8 or s1 - a < 8: over[k] = NAME['portal']
        elif D[k] < 2 and (a - s0) % 48 < 4: over[k] = NAME['roof_lamp']
        else: over[k] = NAME['roof']

def at(g, s):
    # the point at s pixels along the way, the direction there and the normal
    n, P = g['n'], g['P']
    f = (s % g['L']) / STEP
    i = int(f) % n
    t = f - int(f)
    a, b = P[i], P[(i + 1) % n]
    x, y = a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t
    an = g['ang'][i]
    return x, y, math.cos(an), math.sin(an)

def mark(g, img, s, lat):
    # a grid box: a white bracket behind the car's place
    x, y, tx, ty = at(g, s)
    nx, ny = -ty, tx
    W = g['W']
    for u in range(-1, 2):
        for v in range(-9, 10):
            for (uu, vv) in ((u - 12, v), ):
                px, py = x + tx * uu + nx * (lat + vv), y + ty * uu + ny * (lat + vv)
                img[int(py) * W + int(px)] = NAME['line']
    for v in (-9, 9):
        for u in range(-12, -4):
            px, py = x + tx * u + nx * (lat + v), y + ty * u + ny * (lat + v)
            img[int(py) * W + int(px)] = NAME['line']

def framed(g, s, u0, u1, v0, v1, fn, on, where=None):
    # fn(u, v) for every pixel of `on` within the box u0–u1 along the way at s, v0–v1 across it (+ to the right)
    x, y, tx, ty = at(g, s)
    nx, ny = -ty, tx
    W, H = g['W'], g['H']
    corners = [(x + tx * u + nx * v, y + ty * u + ny * v) for u in (u0, u1) for v in (v0, v1)]
    for py in range(max(0, int(min(c[1] for c in corners)) - 1), min(H, int(max(c[1] for c in corners)) + 2)):
        for px in range(max(0, int(min(c[0] for c in corners)) - 1), min(W, int(max(c[0] for c in corners)) + 2)):
            u = (px - x) * tx + (py - y) * ty
            v = (px - x) * nx + (py - y) * ny
            if u0 <= u < u1 and v0 <= v < v1 and (where is None or where(py * W + px)):
                c = fn(u - u0, v - v0)
                if c: on[py * W + px] = NAME[c] if isinstance(c, str) else c

def wet_near(g, x, y, r):
    # water or a chasm of a big jump within r of x, y
    W, H, cls = g['W'], g['H'], g['cls']
    for dx, dy in ((0, 0), (r, 0), (-r, 0), (0, r), (0, -r), (r * 0.7, r * 0.7), (-r * 0.7, r * 0.7), (r * 0.7, -r * 0.7), (-r * 0.7, -r * 0.7)):
        xx, yy = int(x + dx), int(y + dy)
        if 0 <= xx < W and 0 <= yy < H and cls[yy * W + xx] == PIT: return True
    return False

def scenery(tr, g, img, over):
    W, H, D = g['W'], g['H'], g['DIST']
    def wet(x, y): return g['cls'][y * W + x] == PIT
    theme = tr['theme']
    r = random.Random(zlib.crc32(tr['name'].encode()))
    def free(x0, y0, w, h, gap=6):
        for yy in range(y0, y0 + h, 3):
            for xx in range(x0, x0 + w, 3):
                if not (0 <= xx < W and 0 <= yy < H) or D[yy * W + xx] < OUT + gap or wet(xx, yy): return False
        return True
    # the sea, where the track says
    for (x0, y0, x1, y1) in tr['sea']:
        for y in range(max(0, y0), min(H, y1)):
            for x in range(max(0, x0), min(W, x1)):
                k = y * W + x
                if D[k] >= OUT + 4 and theme == 'snow':          # (frozen: ice, snow blown on its edge)
                    e = min(x - x0, x1 - 1 - x, y - y0, y1 - 1 - y, D[k] - OUT - 4)
                    img[k] = SNOW_DEEP[(y & 31) * 32 + (x & 31)] if e < 3 + (x * 7 + y * 3) % 4 else ICE[(y & 31) * 32 + (x & 31)]
                elif D[k] >= OUT + 4:
                    e = D[k] - OUT
                    img[k] = NAME['foam'] if e < 6 and (x + y) % 3 == 0 else SEA[(y & 31) * 32 + (x & 31)]
    # the grandstand, beside the start on the outside of the track
    stand(tr, g, img)
    if theme == 'docks':
        for _ in range(600):
            w, h = r.choice([(32, 12), (32, 12), (48, 12), (12, 32), (12, 48)])
            x, y = r.randrange(0, W - w), r.randrange(0, H - h)
            if not free(x, y, w, h, 8) or any(img[(y + h // 2) * W + x + w // 2] == NAME[s] for s in ('sea0', 'sea1', 'sea2')): continue
            kind = r.randrange(5)
            a, b = NAME[f'box{kind}'], NAME[f'box{kind}d']
            for yy in range(y, y + h):
                for xx in range(x, x + w):
                    edge = yy in (y, y + h - 1) or xx in (x, x + w - 1)
                    ridge = ((xx - x) % 3 == 0) if w > h else ((yy - y) % 3 == 0)
                    img[yy * W + xx] = b if edge or ridge else a
            for yy in range(y + 2, y + h + 3):          # their shadow
                for xx in range(x + 3, x + w + 3):
                    k = yy * W + xx
                    if 0 <= xx < W and 0 <= yy < H and (yy >= y + h or xx >= x + w) and img[k] in CONCRETE: img[k] = NAME['con2']
    elif theme == 'forest':
        trees(g, img, over, r, 2600, (8, 15), ('pine0', 'pine1', 'pine2', 'pine3', 'pine4'))
    elif theme == 'meadow':                     # flowers in the grass, trees along the river and the fields' edges
        for _ in range(1400):
            x, y = r.randrange(2, W - 2), r.randrange(2, H - 2)
            k = y * W + x
            if g['cls'][k] != LAND or D[k] < OUT + 3: continue
            c = NAME[r.choice(['fan3', 'fan3', 'fan2', 'fan6', 'fan0'])]
            for dx, dy in ((0, 0), (1, 0), (0, 1)): img[(y + dy) * W + x + dx] = c
        trees(g, img, over, r, 700, (7, 13), ('g2', 'g1', 'g5', 'g4', 'pine2'))
    elif theme == 'snow':                       # pines with snow on their lit side
        trees(g, img, over, r, 1800, (8, 15), ('snw1', 'pine1', 'pine2', 'snw2', 'pine4'))
    elif theme == 'fields':                     # hay bales lying about, a few trees at the edges of the fields
        for _ in range(160):
            rr = r.uniform(4.5, 6.5)
            x, y = r.uniform(8, W - 8), r.uniform(8, H - 8)
            if not free(int(x - rr - 3), int(y - rr - 3), int(2 * rr + 8), int(2 * rr + 8), 6): continue
            for yy in range(int(y - rr) - 1, int(y + rr) + 5):
                for xx in range(int(x - rr) - 1, int(x + rr) + 5):
                    if not (0 <= xx < W and 0 <= yy < H): continue
                    d = math.hypot(xx - x, yy - y)
                    if d <= rr: img[yy * W + xx] = NAME['hay1' if abs(d - rr * 0.55) < 0.8 else 'hay2' if d > rr - 1 else 'hay0']
                    elif math.hypot(xx - x - 2.5, yy - y - 3) <= rr and img[yy * W + xx] in FIELD: img[yy * W + xx] = NAME['fd3']
        trees(g, img, over, r, 260, (7, 12), ('g4', 'g1', 'pine1', 'g2', 'pine2'))
    else:
        for _ in range(500):
            rr = r.uniform(5, 16)
            x, y = r.uniform(0, W), r.uniform(0, H)
            if not free(int(x - rr), int(y - rr), int(2 * rr), int(2 * rr), 4): continue
            blob(img, W, H, x, y, rr, r, ('rock2', 'rock0', 'rock1', 'rock3'))
        for _ in range(260):
            x, y = r.uniform(0, W), r.uniform(0, H)
            if not free(int(x) - 4, int(y) - 4, 8, 8, 2): continue
            for dx, dy in ((0, -3), (0, -2), (0, -1), (0, 0), (0, 1), (0, 2), (-2, -1), (-2, 0), (2, 0), (2, 1), (-1, 0), (1, 1)):
                over[int(y + dy) * W + int(x + dx)] = NAME['cact0' if dx <= 0 else 'cact1']
        trees(g, img, over, r, 120, (5, 8), ('cact0', 'cact1', 'cact1', 'cact0', 'pine2'))
    if tr.get('bridge'): bridge(tr, g, over)
    tunnel(tr, g, over)
    raised_deck(tr, g, over)

def blob(img, W, H, cx, cy, rr, r, shades):
    bumps = [(r.uniform(0, 2 * math.pi), r.uniform(0.75, 1.1)) for _ in range(5)]
    for y in range(int(cy - rr - 2), int(cy + rr + 3)):
        for x in range(int(cx - rr - 2), int(cx + rr + 3)):
            if not (0 <= x < W and 0 <= y < H): continue
            dx, dy = x - cx, y - cy
            a = math.atan2(dy, dx)
            k = sum(m * max(0, math.cos(a - b)) ** 4 for b, m in bumps) * 0.2 + 0.85
            d = math.hypot(dx, dy) / (rr * k)
            if d <= 1:
                light = (-dx - dy) / (rr * 1.4)
                img[y * W + x] = NAME[shades[0] if light > 0.35 else shades[1] if light > -0.1 else shades[2] if d < 0.9 else shades[3]]

def trees(g, img, over, r, tries, size, shades):
    W, H, D = g['W'], g['H'], g['DIST']
    placed = []
    for _ in range(tries):
        rr = r.uniform(*size)
        x, y = r.uniform(4, W - 4), r.uniform(4, H - 4)
        k = int(y) * W + int(x)
        if D[k] < OUT + 4 or wet_near(g, x, y, rr + 3): continue
        if img[k] in SEA or img[k] in ICE or any((x - a) ** 2 + (y - b) ** 2 < (rr + c - 4) ** 2 for a, b, c in placed): continue
        placed.append((x, y, rr))
    for x, y, rr in placed:          # the shadows first, then the crowns over them
        for yy in range(int(y - rr + 4), int(y + rr + 8)):
            for xx in range(int(x - rr + 3), int(x + rr + 7)):
                if 0 <= xx < W and 0 <= yy < H and (xx - x - 5) ** 2 + (yy - y - 6) ** 2 <= rr * rr and over[yy * W + xx] == 0:
                    over[yy * W + xx] = NAME['shade']
    for x, y, rr in placed:
        for yy in range(int(y - rr - 1), int(y + rr + 2)):
            for xx in range(int(x - rr - 1), int(x + rr + 2)):
                if not (0 <= xx < W and 0 <= yy < H): continue
                dx, dy = xx - x, yy - y
                d2 = dx * dx + dy * dy
                if d2 > rr * rr: continue
                a = math.atan2(dy, dx)
                spike = 0.86 + 0.14 * math.cos(a * 9)          # a pine's crown, its tips round it
                if d2 > (rr * spike) ** 2: continue
                light = (-dx - dy) / (rr * 1.4)
                ring = math.sqrt(d2) / rr
                c = shades[3] if light > 0.4 and ring > 0.3 else shades[0] if light > 0 else shades[1] if light > -0.45 else shades[2]
                if ring > 0.9 and light < 0: c = shades[4]
                over[yy * W + xx] = NAME[c]

def stand(tr, g, img):
    # the grandstand: along the way at the track's place for it, on its side (+ the right), on the land only
    at_s, side = tr['stand']
    r = random.Random(7)
    D, W = g['DIST'], g['W']
    v0, v1 = (OUT + 8, OUT + 42) if side > 0 else (-OUT - 42, -OUT - 8)
    def seats(u, v):
        vv = v if side > 0 else 34 - v
        if vv > 28: return 'roof1' if int(u) % 8 < 1 else 'roof0'
        if int(vv) % 4 == 3: return 'seat'
        return f'fan{r.randrange(7)}' if r.random() < 0.8 else 'seat'
    framed(g, at_s, -80, 80, v0, v1, seats, img, lambda k: D[k] >= OUT + 4)

def bridge(tr, g, over):
    theme = tr['theme']
    span = OUT + 16
    if theme == 'docks':                 # a gantry crane across the road
        def deck(u, v):
            if u < 3 or u >= 15: return 'steel2' if (int(u) + int(v)) % 2 == 0 else 'steel1'
            if int(v) % 10 < 2: return 'steel3'
            return 'steel0' if u < 9 else 'steel1'
        framed(g, tr['bridge'], -9 + 6, 9 + 6, -span + 6, span + 6, lambda u, v: 'shade', over)
        framed(g, tr['bridge'], -9, 9, -span, span, deck, over)
    elif theme == 'forest':              # a footbridge of planks
        def deck(u, v):
            if u < 2 or u >= 12: return 'wood2'
            return 'wood1' if int(v) % 5 == 0 else 'wood0'
        framed(g, tr['bridge'], -7 + 5, 7 + 5, -span + 5, span + 5, lambda u, v: 'shade', over)
        framed(g, tr['bridge'], -7, 7, -span, span, deck, over)
    else:                                # an arch of rock
        def arch(u, v):
            m = abs(v - span) / span
            wide = 14 + 10 * m * m
            if abs(u - 18) > wide: return 0
            e = abs(u - 18) / wide
            return 'rock3' if e > 0.85 else 'rock1' if (u - 18) > 4 else 'rock2' if (u - 18) < -6 else 'rock0'
        framed(g, tr['bridge'], -18 + 6, 18 + 6, -span + 6, span + 6, lambda u, v: 'shade' if arch(u, v) else 0, over)
        framed(g, tr['bridge'], -18, 18, -span, span, arch, over)

def tiles_of(img, W, H, empty_first):
    # the picture cut into 16 × 16 tiles, those the same kept once; with empty_first tile 0 is the empty one
    tiles, index, mp = [], {}, []
    if empty_first:
        tiles.append(bytes(256)); index[bytes(256)] = 0
    for ty in range(H // 16):
        for tx in range(W // 16):
            t = bytes(img[(ty * 16 + j) * W + tx * 16 + i] for j in range(16) for i in range(16))
            if t not in index:
                index[t] = len(tiles)
                tiles.append(t)
            mp.append(index[t])
    return tiles, mp

def collision(cls, W, H):
    out = bytearray()
    for cy in range(H // 8):
        for cx in range(W // 8):
            c = cls[(cy * 8 + 4) * W + cx * 8 + 4]
            out.append(0 if c in (ROAD, KERB, LINE, START) else 1 if c == GRASS else 2 if c == SANDY else 4 if c == RAMPC
                       else 5 if c == BIGRAMP else 6 if c == PIT else 7 if c == ICY else 8 if c == OILY else 9 if c == WET
                       else 3)
    return out

def collision_up(g):
    # on the raised stretch: its road, all else a wall (all a wall where the track has none)
    W, H = g['W'], g['H']
    out = bytearray([3]) * ((W // 8) * (H // 8))
    if g['E']:
        D = g['UP'][0]
        for cy in range(H // 8):
            for cx in range(W // 8):
                if D[(cy * 8 + 4) * W + cx * 8 + 4] < R: out[cy * (W // 8) + cx] = 0       # (its ends round: on to the road)
    return out

TOP = 3.2               # the top speed on the road, pixels a frame (the game's: TOP_SPEED / 256)
TURN = 560 / 65536 * 2 * math.pi
BRAKE = 0.1

GRIP = {'tarmac': 0.62, 'gravel': 0.52, 'snow': 0.42}     # how fast the computer takes a corner on each

def ways(g):
    # a point every 16 pixels; the speed to take each at: what the corners ahead allow, braking for them
    n, P = g['n'], g['P']
    k = 16 // STEP
    out = []
    for w in range(n // k):
        i = w * k
        x, y = P[i]
        an = g['ang'][i]
        nx, ny = -math.sin(an), math.cos(an)
        best = TOP
        for j in range(0, 48):
            c = abs(g['curv'][(i + j) % n]) or 1e-6
            corner = min(TOP, TURN * g['grip'] / c)
            best = min(best, math.sqrt(corner * corner + 2 * BRAKE * j * STEP))
        spd = max(60, min(255, round(255 * best / TOP)))
        for at_s in g['leaps']:                 # a big jump: as fast as it goes, from well before it until over
            if -160 <= (i * STEP - at_s + g['L'] / 2) % g['L'] - g['L'] / 2 <= LEAP_RAMP + LEAP_GAP + 16: spd = 255
        out.append(struct.pack('>hhbbBB', round(x), round(y), round(nx * 100), round(ny * 100), spd,
                               round(an / (2 * math.pi) * 256) & 255))
    return out

def grid(g):
    out = []
    L = g['L']
    for row in range(2):
        for lane in (-1, 1):
            s = L - 22 - 30 * row - (8 if lane > 0 else 0)
            x, y, tx, ty = at(g, s)
            out.append(struct.pack('>hhHH', round(x - ty * lane * 13), round(y + tx * lane * 13),
                                   round(math.atan2(ty, tx) / (2 * math.pi) * 65536) & 0xFFFF, 0))
    return out

def minimap(cls, W, H, g):
    mw, mh = W // 24 + 3, H // 24 + 3
    m = Pic(mw, mh, NAME['map_bg'])
    road = set()
    for y in range(H // 24):
        for x in range(W // 24):
            k = (y * 24 + 12) * W + x * 24 + 12
            if cls[k] in (ROAD, KERB, LINE, START, RAMPC, BIGRAMP, ICY, OILY, WET) or (g['E'] and g['UP'][0][k] < R) or \
               (cls[k] == PIT and g['DIST'][k] < R): road.add((x, y))
    for (x, y) in road:
        for dx in (-1, 0, 1):
            for dy in (-1, 0, 1):
                if m.get(x + 1 + dx, y + 1 + dy) == NAME['map_bg']: m.put(x + 1 + dx, y + 1 + dy, 'map_edge')
    for (x, y) in road: m.put(x + 1, y + 1, 'map_road')
    return m, mw, mh

# ── Sprites ──────────────────────────────────────────────────────────────────────
sprites = []
def sprite(name, pic): sprites.append((name, pic))

CAR_W, CAR_H = 28, 16
def car(k):
    p = Pic(CAR_W, CAR_H)
    c0, c1, c2, c3 = (f'car{k}_{j}' for j in range(4))
    for x, y in ((5, 1), (19, 1), (5, 12), (19, 12)):              # the wheels, out at the corners
        p.rect(x, y, 5, 3, 'wheel')
    for y in range(2, 14):                                          # the body, round at its ends
        w0 = 2 if 4 <= y <= 11 else 3
        w1 = 25 if 4 <= y <= 11 else 24
        for x in range(w0, w1 + 1):
            light = (y - 2) / 11
            p.put(x, y, c2 if light < 0.25 else c1 if light < 0.8 else c0)
    p.rect(2, 3, 2, 10, c0)                                         # the spoiler behind
    p.rect(1, 2, 1, 12, 'ol')
    p.rect(15, 4, 4, 8, 'glass'); p.rect(16, 5, 2, 2, 'glass2')     # the windscreen …
    p.rect(8, 4, 3, 8, 'glass')                                     # … the rear window
    p.rect(11, 4, 4, 8, c3 if k != 2 else c2)                       # the roof
    p.rect(11, 5, 4, 1, c3)
    for x in range(3, 26):                                          # a stripe, nose to tail
        if not (8 <= x <= 18): p.put(x, 7, 'stripe'); p.put(x, 8, 'stripe')
    p.put(25, 3, 'lamp'); p.put(25, 12, 'lamp'); p.put(25, 4, 'lamp'); p.put(25, 11, 'lamp')
    p.put(2, 4, 'rear'); p.put(2, 11, 'rear')
    return p.outline()

def car_shadow():
    p = Pic(CAR_W, CAR_H)
    p.rect(2, 1, 24, 14, 'carshade')
    for x, y in ((2, 1), (25, 1), (2, 14), (25, 14)): p.put(x, y, 0)
    return p

for k in range(4): sprite(f'CAR_{k}', car(k))
sprite('CARSHADE', car_shadow())
for i, (r, c) in enumerate([(2.5, 'smoke0'), (3.5, 'smoke1'), (4.5, 'smoke2')]):
    p = Pic(10, 10); p.disc(4.5, 4.5, r, c); sprite(f'SMOKE_{i}', p)
for i, (r, c) in enumerate([(2.5, 'dust0'), (3.5, 'dust1'), (4.5, 'dust1')]):
    p = Pic(10, 10); p.disc(4.5, 4.5, r, c); sprite(f'DUST_{i}', p)
for name, a, b in (('OFF', 'lamp_off', 'lamp_off'), ('RED', 'lamp_r', 'lamp_r2'), ('GREEN', 'lamp_g', 'lamp_g2'), ('GOFF', 'lamp_goff', 'lamp_goff')):
    p = Pic(16, 16); p.disc(7.5, 7.5, 7.5, 'housing'); p.disc(7.5, 7.5, 5.5, a); p.disc(6, 6, 2, b)
    sprite(f'LIGHT_{name}', p)
sprite('PANEL', Pic(8, 8, NAME['panel']))           # behind words: scaled to the size wanted
sprite('BAR', Pic(8, 8, NAME['hud2']))              # two players: the bar between the halves
rain = Pic(4, 10)                                   # a streak of rain, falling a little to the left
for j in range(10): rain.put(3 - j * 3 // 10, j, 'rain1' if j > 6 else 'rain0')
sprite('RAIN', rain)
flake = Pic(3, 3)                                   # a snowflake
for x, y in ((1, 0), (0, 1), (1, 1), (2, 1), (1, 2)): flake.put(x, y, 'flake')
sprite('FLAKE', flake)
for k in range(4):
    p = Pic(4, 4); p.rect(0, 0, 4, 4, 'ol'); p.rect(1, 1, 2, 2, f'car{k}_2')
    if k == 0: p.rect(0, 0, 4, 4, 'hud'); p.rect(1, 1, 2, 2, f'car{k}_1')
    sprite(f'DOT_{k}', p)

# the little font: 5 × 7 letters on 7 × 9 with a shadow, white and yellow
GLYPHS = {
    '#': "00000 11111 11111 11111 11111 11111 00000", '%': "11001 11010 00010 00100 01000 01011 10011", '+': "00000 00100 00100 11111 00100 00100 00000",
    '0': "01110 10001 10011 10101 11001 10001 01110", '1': "00100 01100 00100 00100 00100 00100 01110",
    '2': "01110 10001 00001 00110 01000 10000 11111", '3': "11110 00001 00001 01110 00001 00001 11110",
    '4': "00010 00110 01010 10010 11111 00010 00010", '5': "11111 10000 11110 00001 00001 10001 01110",
    '6': "00110 01000 10000 11110 10001 10001 01110", '7': "11111 00001 00010 00100 01000 01000 01000",
    '8': "01110 10001 10001 01110 10001 10001 01110", '9': "01110 10001 10001 01111 00001 00010 01100",
    'A': "01110 10001 10001 11111 10001 10001 10001", 'B': "11110 10001 10001 11110 10001 10001 11110",
    'C': "01110 10001 10000 10000 10000 10001 01110", 'D': "11100 10010 10001 10001 10001 10010 11100",
    'E': "11111 10000 10000 11110 10000 10000 11111", 'F': "11111 10000 10000 11110 10000 10000 10000",
    'G': "01110 10001 10000 10111 10001 10001 01111", 'H': "10001 10001 10001 11111 10001 10001 10001",
    'I': "01110 00100 00100 00100 00100 00100 01110", 'J': "00111 00010 00010 00010 00010 10010 01100",
    'K': "10001 10010 10100 11000 10100 10010 10001", 'L': "10000 10000 10000 10000 10000 10000 11111",
    'M': "10001 11011 10101 10101 10001 10001 10001", 'N': "10001 10001 11001 10101 10011 10001 10001",
    'O': "01110 10001 10001 10001 10001 10001 01110", 'P': "11110 10001 10001 11110 10000 10000 10000",
    'Q': "01110 10001 10001 10001 10101 10010 01101", 'R': "11110 10001 10001 11110 10100 10010 10001",
    'S': "01111 10000 10000 01110 00001 00001 11110", 'T': "11111 00100 00100 00100 00100 00100 00100",
    'U': "10001 10001 10001 10001 10001 10001 01110", 'V': "10001 10001 10001 10001 10001 01010 00100",
    'W': "10001 10001 10001 10101 10101 10101 01010", 'X': "10001 10001 01010 00100 01010 10001 10001",
    'Y': "10001 10001 01010 00100 00100 00100 00100", 'Z': "11111 00001 00010 00100 01000 10000 11111",
    '!': "00100 00100 00100 00100 00100 00000 00100", '.': "00000 00000 00000 00000 00000 00000 00100",
    '-': "00000 00000 00000 01110 00000 00000 00000", ':': "00000 00100 00000 00000 00000 00100 00000",
    '/': "00001 00010 00010 00100 01000 01000 10000", "'": "00100 00100 01000 00000 00000 00000 00000",
    '<': "00010 00100 01000 10000 01000 00100 00010", '>': "01000 00100 00010 00001 00010 00100 01000",
}
FONT_CHARS = ''.join(sorted(GLYPHS))
def glyph(ch, c, shadow):
    p = Pic(7, 9)
    rows = GLYPHS[ch].split()
    for y, row in enumerate(rows):
        for x, b in enumerate(row):
            if b == '1': p.put(x + 1, y + 1, shadow)
    for y, row in enumerate(rows):
        for x, b in enumerate(row):
            if b == '1': p.put(x, y, c)
    return p
font = [glyph(ch, 'hud', 'hud2') for ch in FONT_CHARS] + [glyph(ch, 'hudy', 'hudy2') for ch in FONT_CHARS]

# the title's letters: the font's, four times as big, warm from the top down, outlined
TITLE = 'GRAND SLIDE'
def big(ch):
    p = Pic(22, 30)
    if ch == ' ': return p
    rows = GLYPHS[ch].split()
    for y, row in enumerate(rows):
        for x, b in enumerate(row):
            if b == '1':
                for j in range(4):
                    for i in range(4):
                        yy = y * 4 + j
                        p.put(1 + x * 4 + i, 1 + yy, f'ti{min(5, yy * 6 // 28)}')
    return p.outline('tiol')
for i, ch in enumerate(TITLE): sprite(f'TITLE_{i}', big(ch))

# ── The tracks, made ─────────────────────────────────────────────────────────────
info = []
previews = []
for t, tr in enumerate(TRACKS, 1):
    g = build(tr)
    g['grip'] = GRIP[GROUND[tr['theme']]]
    img, cls = paint(tr, g)
    over = bytearray(g['W'] * g['H'])
    scenery(tr, g, img, over)
    W, H = g['W'], g['H']
    tiles, mp = tiles_of(img, W, H, False)
    otiles, omp = tiles_of(over, W, H, True)
    assert len(tiles) <= 4096 and len(otiles) <= 4096
    open(f'track{t}_tiles.bin', 'wb').write(b''.join(tiles))
    open(f'track{t}_map.bin', 'wb').write(b''.join(struct.pack('>H', v) for v in mp))
    open(f'track{t}_over.bin', 'wb').write(b''.join(otiles))
    open(f'track{t}_omap.bin', 'wb').write(b''.join(struct.pack('>H', v) for v in omp))
    open(f'track{t}_coll.bin', 'wb').write(collision(cls, W, H))
    open(f'track{t}_collup.bin', 'wb').write(collision_up(g))
    wp = ways(g)
    open(f'track{t}_way.bin', 'wb').write(b''.join(wp))
    open(f'track{t}_grid.bin', 'wb').write(b''.join(grid(g)))
    mini, mw, mh = minimap(cls, W, H, g)
    open(f'track{t}_mini.bin', 'wb').write(mini.flat() + bytes(-(mw * mh) % 4))
    info.append((t, tr, g, len(wp), mw, mh, len(tiles), len(otiles)))
    previews.append((img, over, W, H))
    print(f'track {t} {tr["name"]}: {W}×{H}, {g["L"]} pixels round, {len(tiles)} tiles + {len(otiles)} over, {len(wp)} points')

# ── Writing it out ───────────────────────────────────────────────────────────────
def u32(v): return struct.pack('>I', v)
open('palette.bin', 'wb').write(b''.join(u32(a << 24 | r << 16 | g << 8 | b) for r, g, b, a in PAL))
open('sine.bin', 'wb').write(b''.join(struct.pack('>h', v) for v in SINE))
open('atan.bin', 'wb').write(b''.join(struct.pack('>H', v) for v in ATAN) + bytes(2))
blob_ = bytearray()
offsets = []
for name, pic in sprites:
    offsets.append((name, len(blob_), pic.w, pic.h))
    blob_ += pic.flat()
    blob_ += bytes(-len(blob_) % 4)
font_at = len(blob_)
for p in font: blob_ += p.flat()
blob_ += bytes(-len(blob_) % 4)
open('sprites.bin', 'wb').write(bytes(blob_))
open('fontmap.bin', 'wb').write(bytes(FONT_CHARS.index(chr(c)) if chr(c) in FONT_CHARS else 255 for c in range(32, 128)))
with open('assets.i', 'w') as f:
    f.write('; Made by tools/assets/examples/asm/grandslide/make_assets.py: do not edit\n\n')
    for name, at_, w, h in offsets:
        f.write(f'S_{name:<16}equ     {at_}\nS_{name}_W{"":<{max(0, 14 - len(name))}}equ     {w}\nS_{name}_H{"":<{max(0, 14 - len(name))}}equ     {h}\n')
    f.write(f'S_FONT          equ     {font_at}\nFONT_CHARS      equ     {len(FONT_CHARS)}\n')
    f.write(f'TITLE_LETTERS   equ     {len(TITLE)}\nTOP_SPEED       equ     {round(TOP * 256)}\n')
    f.write(f'LEAP_RUN        equ     {LEAP_RUN}\n\n')
    for t, tr, g, nw, mw, mh, nt, no in info:
        f.write(f'T{t}_W            equ     {tr["w"]}\nT{t}_H            equ     {tr["h"]}\n')
        f.write(f'T{t}_WAYS         equ     {nw}\nT{t}_MINI_W       equ     {mw}\nT{t}_MINI_H       equ     {mh}\n')
        e = g['E']                                  # the raised stretch's points of the way (−1: none)
        f.write(f'T{t}_UP0          equ     {-1 if not e else (e[0] * STEP + 15) // 16}\n'
                f'T{t}_UP1          equ     {-1 if not e else (e[1] * STEP) // 16}\n')
        lp = [round(x) // 16 for x in g['leaps']] + [-1] * 4           # the big jumps' ramps, points of the way
        assert len(g['leaps']) <= 4
        f.write(''.join(f'T{t}_LEAP{j}        equ     {lp[j]}\n' for j in range(4)))
        f.write(f'T{t}_GROUND       equ     {["tarmac", "gravel", "snow"].index(GROUND[tr["theme"]])}\n')   # 0 tarmac, 1 gravel, 2 snow

def png(name, w, h, rows):
    raw = b''.join(b'\x00' + bytes(v for px in row for v in px) for row in rows)
    def chunk(t, d): return struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d))
    open(name, 'wb').write(b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, 2, 0, 0, 0))
                           + chunk(b'IDAT', zlib.compress(raw, 9)) + chunk(b'IEND', b''))

def look(img, over, W, H, k=2):
    # the track at half size, the crowns and bridges over it
    rows = []
    for y in range(0, H, k):
        row = []
        for x in range(0, W, k):
            i = y * W + x
            c = PAL[img[i]]
            o = PAL[over[i]]
            a = o[3] / 255
            row.append(tuple(round(c[j] * (1 - a) + o[j] * a) for j in range(3)))
        rows.append(row)
    return rows

shots = [look(*p) for p in previews]
GAP = 8
rows_of = [shots[i:i + 3] for i in range(0, len(shots), 3)]
width = max(sum(len(s[0]) for s in r) + GAP * (len(r) - 1) for r in rows_of)
rows = []
for r in rows_of:
    tall = max(len(s) for s in r)
    for y in range(tall):
        row = []
        for i, s_ in enumerate(r):
            row += s_[y] if y < len(s_) else [(0, 0, 0)] * len(s_[0])
            if i < len(r) - 1: row += [(0, 0, 0)] * GAP
        rows.append(row + [(0, 0, 0)] * (width - len(row)))
    rows += [[(0, 0, 0)] * width for _ in range(GAP)]
height = len(rows)
strip = []
x0 = 0
for name, pic in sprites:
    if name.startswith('TITLE') or name.startswith('CAR') or name.startswith('LIGHT') or name.startswith('SMOKE'):
        strip.append((x0, pic)); x0 += pic.w * 3 + 6
for t, tr, g, nw, mw, mh, nt, no in info:
    strip.append((x0, Pic(1, 1))); x0 += 6
band = [[(40, 90, 40)] * width for _ in range(100)]
for x, pic in strip:
    for y in range(pic.h * 3):
        for xx in range(pic.w * 3):
            c = PAL[pic.p[(y // 3) * pic.w + xx // 3]]
            if c[3] and x + xx < width and y + 4 < 100:
                a = c[3] / 255
                o = band[y + 4][x + xx]
                band[y + 4][x + xx] = tuple(round(c[j] * a + o[j] * (1 - a)) for j in range(3))
rows += band
height += 100
png('preview.png', width, height, rows)
print('palette, tracks, sprites, tables and assets.i written')
