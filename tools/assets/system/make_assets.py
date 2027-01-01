#!/usr/bin/env python3
"""Draws NovaOS's pictures:  python3 tools/assets/system/make_assets.py [preview-folder]

    palette.bin    256 colours ($AARRGGBB): the window's greys, the accent, and the icons' colours
                   (0 and 1, the desktop and its shadow, are set on every line by the line list)
    ../../rom/uifont.bin  the system font: its widths, then 10 rows a character, a byte a row (the ROM
                   draws NovaOS's text, and programs' and apps')
    icons.bin      the icons, 32 × 32 a byte a pixel (0 = see-through)
    apps/player_icon.bin   the player's icon, as its app has it (APP_ICON)
    apps/editor_icon.bin   the editor's
    apps/designer_icon.bin the form designer's
    apps/calculator_icon.bin the calculator's
    apps/terminal_icon.bin   the terminal's
    apps/paint_icon.bin      Paint's, and apps/paint_tools.bin its tools (16 × 16 each)
    apps/monitor_icon.bin    the activity monitor's
    apps/find_icon.bin       Find's
    apps/mixer_icon.bin      the mixer's
    apps/controllers_icon.bin  Controllers' (its other pictures: make_controller.cs)
    apps/help_icon.bin       Help's
    apps/browser_icon.bin    the browser's
    apps/irc_icon.bin        IRC's
    apps/term_icon.bin       Term's
    apps/texttv_icon.bin     Text TV's
    apps/archives_icon.bin   Archives'
    apps/deepfield_icon.bin  Deep Field's
    apps/stardust_icon.bin   Stardust's
    apps/pulsar_icon.bin     Pulsar's
    apps/comettrail_icon.bin Comet Trail's
    apps/constellations_icon.bin   Constellations', and apps/constellations_cards.bin its 20 cards'
    apps/mapedit_icon.bin    the map editor's
                                   pictures (32 × 32 each)
    apps/todo_icon.bin       To Do's
    apps/calendar_icon.bin   the calendar's
    apps/printer_icon.bin    the printer's
    apps/sfx_icon.bin        the sound effect workshop's
    apps/tracker_icon.bin    the tracker's
    pictures.bin   the pointers, the window buttons and NovaOS's star
    assets.i       their numbers and places, for the assembler

All drawn here, pixel by pixel.
"""
import os; os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', '..', 'HD', 'system'))  # writes beside its data, in HD/system
import math, struct, sys, zlib

# ── The palette ──────────────────────────────────────────────────────────────────
PAL = [(0, 0, 0)] * 256
NAME = {}
def col(name, rgb, index):
    PAL[index] = rgb
    NAME[name] = index
_next = [40]
def icol(name, rgb):
    """An icon's colour, numbered from 40 on."""
    col(name, rgb, _next[0])
    _next[0] += 1

UI = [  # the interface's colours: their names are the assembler's C_… constants
    ('desk', (30, 48, 110)), ('deskshadow', (18, 28, 66)), ('white', (255, 255, 255)),
    ('title', (232, 233, 238)), ('titleoff', (246, 246, 248)), ('border', (176, 178, 190)),
    ('borderdark', (120, 122, 134)), ('text', (24, 24, 32)), ('textdim', (120, 122, 132)),
    ('accent', (52, 120, 246)), ('accentlight', (206, 224, 255)), ('menubar', (248, 248, 251)),
    ('separator', (218, 219, 226)), ('ink', (24, 24, 32)), ('deskdark', (8, 12, 36)),
    ('track', (240, 240, 244)), ('thumb', (190, 192, 202)), ('button', (244, 244, 247)),
    ('buttonedge', (170, 172, 184)), ('red', (255, 96, 88)), ('reddark', (196, 58, 52)),
    ('grey', (206, 207, 214)), ('greydark', (164, 166, 176)), ('grip', (150, 152, 164)),
    ('green', (52, 199, 89)), ('greendark', (32, 140, 60)), ('stripe', (246, 247, 250)),
    # the accent colours the Control Panel offers (the accent itself is colour 9, its light 10)
    ('swatch0', (52, 120, 246)), ('swatch1', (136, 84, 224)), ('swatch2', (222, 72, 150)), ('swatch3', (220, 56, 60)),
    ('swatch4', (236, 122, 24)), ('swatch5', (204, 152, 0)), ('swatch6', (36, 160, 72)), ('swatch7', (112, 116, 130)),
    # (ink, 13: the dark ground of an app's own display, a console's or a player's, which stays dark
    # whatever the look; text on it in snow, the cube's white, or silver)
    # a chosen icon's square on the desktop: like colours 0 and 1, set on every line, 3/4 of the desktop there
    ('desksel', (22, 36, 82)),
    # the minimize button
    ('yellow', (254, 188, 46)), ('yellowdark', (206, 146, 24)),
    # the logo on the desktop: like colours 0 and 1, set on every line, three eighths and an eighth
    # of the way from the desktop there to white
    ('desklight', (114, 125, 164)), ('deskglow', (58, 74, 128)),
]
for i, (n, c) in enumerate(UI): col(n, c, i)

icol('ol', (40, 44, 60))
for i, c in enumerate([(232, 236, 244), (212, 218, 230), (186, 194, 210), (150, 160, 180), (110, 120, 142)]):
    icol(f'metal{i}', c)
icol('led', (60, 230, 120))
icol('fold0', (128, 196, 252)); icol('fold1', (96, 172, 244)); icol('fold2', (62, 136, 222)); icol('foldol', (40, 104, 196))
icol('page', (252, 252, 254)); icol('pageol', (150, 154, 168)); icol('pagefold', (214, 218, 228)); icol('line', (176, 182, 196))
icol('bas', (250, 140, 40)); icol('src', (40, 180, 110)); icol('mus', (170, 90, 230))
icol('sky', (120, 190, 250)); icol('hill', (70, 180, 100)); icol('sun', (255, 200, 60))
for i, c in enumerate([(108, 96, 246), (132, 92, 238), (156, 88, 228), (180, 86, 216)]):
    icol(f'app{i}', c)
icol('appol', (70, 54, 170)); icol('applight', (196, 186, 255))
icol('silver', (206, 207, 214)); icol('spin0', (52, 120, 246)); icol('spin1', (140, 180, 250)); icol('spin2', (210, 226, 252))
for i, c in enumerate([(255, 220, 120), (255, 170, 90), (250, 110, 160), (170, 110, 250), (90, 150, 255)]):
    icol(f'star{i}', c)
assert _next[0] <= 76
# 76–255: a colour cube for pictures, 6 reds × 6 greens × 5 blues: 76 + r·30 + g·5 + b
CUBE = 76
for rr in range(6):
    for gg in range(6):
        for bb in range(5):
            col(f'cube{rr}{gg}{bb}', (round(rr * 255 / 5), round(gg * 255 / 5), round(bb * 255 / 4)), CUBE + rr * 30 + gg * 5 + bb)
# white that stays white whatever the look (system/themes): the cube's last. 'white' (2) is a
# window's inside, which a look may make dark; the icons, the pointer and what is on the accent
# are drawn in this one
NAME['snow'] = CUBE + 179
assert PAL[NAME['snow']] == (255, 255, 255)
NAME['black'] = CUBE                            # (black, the cube's first)
NAME['desktext'] = NAME['snow']                 # the desktop's text


class Pic:
    def __init__(self, w, h): self.w, self.h, self.p = w, h, [[0] * w for _ in range(h)]
    def get(self, x, y): return self.p[y][x] if 0 <= x < self.w and 0 <= y < self.h else 0
    def put(self, x, y, c):
        x, y = int(round(x)), int(round(y))
        if 0 <= x < self.w and 0 <= y < self.h: self.p[y][x] = NAME[c] if isinstance(c, str) else c
    def rect(self, x, y, w, h, c):
        for j in range(y, y + h):
            for i in range(x, x + w): self.put(i, j, c)
    def rrect(self, x, y, w, h, r, c):
        """A rectangle with rounded corners of radius r."""
        for j in range(y, y + h):
            for i in range(x, x + w):
                dx = max(x + r - i - 0.5, 0, i + 0.5 - (x + w - r))
                dy = max(y + r - j - 0.5, 0, j + 0.5 - (y + h - r))
                if dx * dx + dy * dy <= r * r: self.put(i, j, c)
    def disc(self, cx, cy, r, c):
        for j in range(int(cy - r) - 1, int(cy + r) + 2):
            for i in range(int(cx - r) - 1, int(cx + r) + 2):
                if (i + 0.5 - cx) ** 2 + (j + 0.5 - cy) ** 2 <= r * r: self.put(i, j, c)
    def line(self, x0, y0, x1, y1, c):
        n = int(max(abs(x1 - x0), abs(y1 - y0))) + 1
        for k in range(n + 1):
            t = k / n
            self.put(x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, c)
    def poly(self, pts, c):
        ys = [p[1] for p in pts]
        for y in range(int(min(ys)), int(max(ys)) + 1):
            xs = []
            for (x0, y0), (x1, y1) in zip(pts, pts[1:] + pts[:1]):
                if (y0 <= y + 0.5 < y1) or (y1 <= y + 0.5 < y0):
                    xs.append(x0 + (y + 0.5 - y0) * (x1 - x0) / (y1 - y0))
            xs.sort()
            for a, b in zip(xs[::2], xs[1::2]):
                for x in range(int(math.ceil(a - 0.5)), int(math.floor(b - 0.5)) + 1): self.put(x, y, c)
    def outline(self, c='ol'):
        out = [row[:] for row in self.p]
        for y in range(self.h):
            for x in range(self.w):
                if self.p[y][x] == 0 and any(self.get(x + dx, y + dy) not in (0, NAME[c])
                                             for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                    out[y][x] = NAME[c]
        self.p = out
        return self
    def flat(self): return bytes(v for row in self.p for v in row)

# ── The system font: proportional, 10 rows (7 above the line, 2 below, 1 for accents) ──
# Each character as rows from row 1 (the top of a capital) down; its width is its own.
GLYPHS = {
    ' ': ['...'],
    '!': ['#', '#', '#', '#', '#', '.', '#'], '"': ['#.#', '#.#'],
    '#': ['.....', '.#.#.', '#####', '.#.#.', '#####', '.#.#.'],
    '$': ['..#..', '.####', '#.#..', '.###.', '..#.#', '####.', '..#..'],
    '%': ['.....', '##..#', '##.#.', '..#..', '.#.##', '#..##'],
    '&': ['.##..', '#..#.', '.##..', '#.#.#', '#..#.', '.##.#'],
    "'": ['#', '#'], '(': ['.#', '#.', '#.', '#.', '#.', '#.', '#.', '.#'],
    ')': ['#.', '.#', '.#', '.#', '.#', '.#', '.#', '#.'],
    '*': ['.....', '#.#', '.#.', '#.#'], '+': ['', '', '..#..', '..#..', '#####', '..#..', '..#..'],
    ',': ['', '', '', '', '', '.#', '.#', '#.'], '-': ['', '', '', '', '####'], '.': ['', '', '', '', '', '', '#'],
    '/': ['....#', '...#.', '...#.', '..#..', '.#...', '.#...', '#....'],
    ':': ['', '', '#', '', '', '', '#'], ';': ['', '', '.#', '', '', '', '.#', '#.'],
    '<': ['', '...#', '..#.', '.#..', '#...', '.#..', '..#.', '...#'], '=': ['', '', '', '####', '', '####'],
    '>': ['', '#...', '.#..', '..#.', '...#', '..#.', '.#..', '#...'],
    '?': ['.###.', '#...#', '....#', '..##.', '..#..', '.....', '..#..'],
    '@': ['.###.', '#...#', '#.###', '#.#.#', '#.###', '#....', '.###.'],
    '[': ['##', '#.', '#.', '#.', '#.', '#.', '#.', '##'], ']': ['##', '.#', '.#', '.#', '.#', '.#', '.#', '##'],
    '\\': ['#....', '.#...', '.#...', '..#..', '...#.', '...#.', '....#'],
    '^': ['..#..', '.#.#.', '#...#'], '_': ['', '', '', '', '', '', '', '#####'], '`': ['#.', '.#'],
    '{': ['..#', '.#.', '.#.', '#..', '.#.', '.#.', '.#.', '..#'], '|': ['#'] * 8,
    '}': ['#..', '.#.', '.#.', '..#', '.#.', '.#.', '.#.', '#..'], '~': ['', '', '', '.##.#', '#.##.'],
    '0': ['.###.', '#...#', '#..##', '#.#.#', '##..#', '#...#', '.###.'],
    '1': ['.#', '##', '.#', '.#', '.#', '.#', '.#'],
    '2': ['.###.', '#...#', '....#', '...#.', '..#..', '.#...', '#####'],
    '3': ['####.', '....#', '....#', '.###.', '....#', '....#', '####.'],
    '4': ['...#.', '..##.', '.#.#.', '#..#.', '#####', '...#.', '...#.'],
    '5': ['#####', '#....', '####.', '....#', '....#', '#...#', '.###.'],
    '6': ['..##.', '.#...', '#....', '####.', '#...#', '#...#', '.###.'],
    '7': ['#####', '....#', '...#.', '..#..', '.#...', '.#...', '.#...'],
    '8': ['.###.', '#...#', '#...#', '.###.', '#...#', '#...#', '.###.'],
    '9': ['.###.', '#...#', '#...#', '.####', '....#', '...#.', '.##..'],
    'A': ['.###.', '#...#', '#...#', '#####', '#...#', '#...#', '#...#'],
    'B': ['####.', '#...#', '#...#', '####.', '#...#', '#...#', '####.'],
    'C': ['.###.', '#...#', '#....', '#....', '#....', '#...#', '.###.'],
    'D': ['###..', '#..#.', '#...#', '#...#', '#...#', '#..#.', '###..'],
    'E': ['#####', '#....', '#....', '####.', '#....', '#....', '#####'],
    'F': ['#####', '#....', '#....', '####.', '#....', '#....', '#....'],
    'G': ['.###.', '#...#', '#....', '#.###', '#...#', '#...#', '.####'],
    'H': ['#...#', '#...#', '#...#', '#####', '#...#', '#...#', '#...#'],
    'I': ['###', '.#.', '.#.', '.#.', '.#.', '.#.', '###'],
    'J': ['..###', '...#.', '...#.', '...#.', '...#.', '#..#.', '.##..'],
    'K': ['#...#', '#..#.', '#.#..', '##...', '#.#..', '#..#.', '#...#'],
    'L': ['#....', '#....', '#....', '#....', '#....', '#....', '#####'],
    'M': ['#...#', '##.##', '#.#.#', '#.#.#', '#...#', '#...#', '#...#'],
    'N': ['#...#', '#...#', '##..#', '#.#.#', '#..##', '#...#', '#...#'],
    'O': ['.###.', '#...#', '#...#', '#...#', '#...#', '#...#', '.###.'],
    'P': ['####.', '#...#', '#...#', '####.', '#....', '#....', '#....'],
    'Q': ['.###.', '#...#', '#...#', '#...#', '#.#.#', '#..#.', '.##.#'],
    'R': ['####.', '#...#', '#...#', '####.', '#.#..', '#..#.', '#...#'],
    'S': ['.####', '#....', '#....', '.###.', '....#', '....#', '####.'],
    'T': ['#####', '..#..', '..#..', '..#..', '..#..', '..#..', '..#..'],
    'U': ['#...#', '#...#', '#...#', '#...#', '#...#', '#...#', '.###.'],
    'V': ['#...#', '#...#', '#...#', '#...#', '#...#', '.#.#.', '..#..'],
    'W': ['#...#', '#...#', '#...#', '#.#.#', '#.#.#', '#.#.#', '.#.#.'],
    'X': ['#...#', '#...#', '.#.#.', '..#..', '.#.#.', '#...#', '#...#'],
    'Y': ['#...#', '#...#', '.#.#.', '..#..', '..#..', '..#..', '..#..'],
    'Z': ['#####', '....#', '...#.', '..#..', '.#...', '#....', '#####'],
    'a': ['', '', '.###.', '....#', '.####', '#...#', '.####'],
    'b': ['#....', '#....', '####.', '#...#', '#...#', '#...#', '####.'],
    'c': ['', '', '.###', '#...', '#...', '#...', '.###'],
    'd': ['....#', '....#', '.####', '#...#', '#...#', '#...#', '.####'],
    'e': ['', '', '.###.', '#...#', '#####', '#....', '.###.'],
    'f': ['..##', '.#..', '####', '.#..', '.#..', '.#..', '.#..'],
    'g': ['', '', '.####', '#...#', '#...#', '.####', '....#', '.###.'],
    'h': ['#....', '#....', '####.', '#...#', '#...#', '#...#', '#...#'],
    'i': ['#', '', '#', '#', '#', '#', '#'],
    'j': ['..#', '', '..#', '..#', '..#', '..#', '..#', '##.'],
    'k': ['#...', '#...', '#..#', '#.#.', '##..', '#.#.', '#..#'],
    'l': ['#.', '#.', '#.', '#.', '#.', '#.', '.#'],
    'm': ['', '', '####.', '#.#.#', '#.#.#', '#.#.#', '#.#.#'],
    'n': ['', '', '####.', '#...#', '#...#', '#...#', '#...#'],
    'o': ['', '', '.###.', '#...#', '#...#', '#...#', '.###.'],
    'p': ['', '', '####.', '#...#', '#...#', '####.', '#....', '#....'],
    'q': ['', '', '.####', '#...#', '#...#', '.####', '....#', '....#'],
    'r': ['', '', '#.##', '##..', '#...', '#...', '#...'],
    's': ['', '', '.####', '#....', '.###.', '....#', '####.'],
    't': ['', '.#..', '####', '.#..', '.#..', '.#..', '..##'],
    'u': ['', '', '#...#', '#...#', '#...#', '#...#', '.####'],
    'v': ['', '', '#...#', '#...#', '#...#', '.#.#.', '..#..'],
    'w': ['', '', '#...#', '#...#', '#.#.#', '#.#.#', '.#.#.'],
    'x': ['', '', '#...#', '.#.#.', '..#..', '.#.#.', '#...#'],
    'y': ['', '', '#...#', '#...#', '#...#', '.####', '....#', '.###.'],
    'z': ['', '', '#####', '...#.', '..#..', '.#...', '#####'],
}
# Letters with accents and the ellipsis, after ~ (glyphs 95 on): their rows from row 0, the accents above
EXTRA = [
    ('ä', ['', '.#.#.', '', '.###.', '....#', '.####', '#...#', '.####']),
    ('å', ['..#..', '.#.#.', '..#..', '.###.', '....#', '.####', '#...#', '.####']),
    ('ö', ['', '.#.#.', '', '.###.', '#...#', '#...#', '#...#', '.###.']),
    ('Ä', ['.#.#.', '', '.###.', '#...#', '#####', '#...#', '#...#', '#...#']),
    ('Å', ['..#..', '.#.#.', '.###.', '#...#', '#####', '#...#', '#...#', '#...#']),
    ('Ö', ['.#.#.', '', '.###.', '#...#', '#...#', '#...#', '#...#', '.###.']),
    ('é', ['', '...#.', '..#..', '.###.', '#...#', '#####', '#....', '.###.']),
    ('ü', ['', '.#.#.', '', '#...#', '#...#', '#...#', '#...#', '.####']),
    ('…', ['', '', '', '', '', '', '', '#.#.#']),       # (three dots: it was drawn as one)
    ('Ø', ['', '....#', '.###.', '#..##', '#.#.#', '#.#.#', '##..#', '.###.', '#....']),   # (a diameter)
    ('°', ['', '.#.', '#.#', '.#.']),
]
FONT_H = 10
widths, rows = [], []
for c in range(32, 127):
    g = GLYPHS[chr(c)]
    w = max(len(r) for r in g)
    widths.append(w if chr(c) != ' ' else 3)
    for y in range(FONT_H):
        r = g[y - 1] if 1 <= y <= len(g) else ''
        rows.append(sum(0x80 >> x for x, b in enumerate(r) if b == '#'))
for ch, g in EXTRA:
    widths.append(max(len(r) for r in g))
    for y in range(FONT_H):
        r = g[y] if y < len(g) else ''
        rows.append(sum(0x80 >> x for x, b in enumerate(r) if b == '#'))
GLYPH_COUNT = len(widths)

# ── The icons, 32 × 32 ──────────────────────────────────────────────────────────
TINY = {  # 3 × 5 letters for the documents' labels
    'A': ['.#.', '#.#', '###', '#.#', '#.#'], 'B': ['##.', '#.#', '##.', '#.#', '##.'],
    'S': ['.##', '#..', '.#.', '..#', '##.'], 'M': ['#.#', '###', '###', '#.#', '#.#'],
}
def tiny(p, s, x, y, c):
    for ch in s:
        for j, r in enumerate(TINY[ch]):
            for i, b in enumerate(r):
                if b == '#': p.put(x + i, y + j, c)
        x += 4

def page():
    p = Pic(32, 32)
    p.poly([(6, 1), (20, 1), (26, 7), (26, 31), (6, 31)], 'page')
    p.line(6, 1, 19, 1, 'pageol'); p.line(6, 1, 6, 31, 'pageol'); p.line(6, 31, 26, 31, 'pageol'); p.line(26, 7, 26, 31, 'pageol')
    p.line(20, 1, 26, 7, 'pageol')
    p.poly([(20, 1), (20, 7), (26, 7)], 'pagefold'); p.line(20, 1, 20, 7, 'pageol'); p.line(20, 7, 26, 7, 'pageol')
    return p

def icon_drive():
    p = Pic(32, 32)
    p.rrect(2, 9, 28, 16, 3, 'metal1')
    p.rect(3, 10, 26, 4, 'metal0')
    p.rect(3, 19, 26, 5, 'metal2')
    for x in range(6, 18, 3): p.line(x, 20, x, 22, 'metal3')
    p.disc(25, 21.5, 1.6, 'led')
    return p.outline()

def icon_floppy():
    """A disk for drive A: dark blue, its label up and its metal shutter down."""
    p = Pic(32, 32)
    p.poly([(4, 3), (25, 3), (28, 6), (28, 29), (4, 29)], 'fold2')
    p.rect(5, 4, 20, 1, 'fold1')
    p.rect(8, 4, 15, 10, 'page')
    for y in (7, 10): p.line(10, y, 20, y, 'line')
    p.rect(10, 19, 12, 10, 'metal1'); p.rect(17, 21, 3, 6, 'fold2')
    return p.outline('foldol')

def icon_cd():
    """A CD for the CD drive: a silver disc, its hole, and the light caught in it."""
    p = Pic(32, 32)
    p.disc(16, 16, 13, 'metal1')
    for k in range(9):                                      # the light: a wedge up to the right, one down to the left
        p.line(16, 16, 20 + k, 4 + k // 3, 'sky'); p.line(16, 16, 12 - k, 28 - k // 3, 'sun')
    p.disc(16, 16, 13, 'metal1') if False else None
    for y in range(32):                                     # (the wedges kept within the disc)
        for x in range(32):
            if (x - 16) ** 2 + (y - 16) ** 2 > 13 * 13 + 6: p.p[y][x] = 0
    p.disc(16, 16, 5, 'metal0')
    p.disc(16, 16, 2, 'fold2')
    return p.outline('foldol')

def icon_folder():
    p = Pic(32, 32)
    p.rrect(2, 6, 12, 6, 2, 'fold2')
    p.rrect(2, 9, 28, 19, 2, 'fold1')
    p.rrect(2, 12, 28, 16, 2, 'fold0')
    p.rect(3, 12, 26, 1, 'fold1')
    return p.outline('foldol')

def icon_app():
    p = Pic(32, 32)
    for y in range(3, 29):
        p.rrect(3, 3, 26, 26, 6, f'app{min(3, (y - 3) * 4 // 26)}') if False else None
    for y in range(3, 29):
        c = f'app{min(3, (y - 3) * 4 // 26)}'
        for x in range(3, 29):
            dx = max(9 - x - 0.5, 0, x + 0.5 - 23); dy = max(9 - y - 0.5, 0, y + 0.5 - 23)
            if dx * dx + dy * dy <= 36: p.put(x, y, c)
    p.poly([(13, 10), (22, 16), (13, 22)], 'snow')
    p.line(6, 5, 25, 5, 'applight')
    return p.outline('appol')

def icon_player():
    """The player, an app: a rounded square of the songs' purple, a white note on it (the palette is
    full: its colours are the songs' and the cube's)."""
    p = Pic(32, 32)
    for y in range(3, 29):
        c = ('cube424', 'mus', 'mus', 'cube314')[min(3, (y - 3) * 4 // 26)]
        for x in range(3, 29):
            dx = max(9 - x - 0.5, 0, x + 0.5 - 23); dy = max(9 - y - 0.5, 0, y + 0.5 - 23)
            if dx * dx + dy * dy <= 36: p.put(x, y, c)
    p.line(6, 5, 25, 5, 'applight')
    p.disc(11.5, 21.5, 3.1, 'snow'); p.disc(20.5, 19.5, 3.1, 'snow')
    p.rect(13, 9, 2, 13, 'snow'); p.rect(22, 7, 2, 13, 'snow')
    p.poly([(13, 9), (24, 7), (24, 11), (13, 13)], 'snow')
    return p.outline('appol')

def icon_editor():
    """The editor, an app: a page of code, its lines in the sources' green, and a pencil over it."""
    p = page()
    for y, x, w in ((10, 9, 8), (13, 12, 10), (16, 12, 7), (19, 9, 12), (22, 12, 9), (25, 12, 5)):
        p.line(x, y, x + w, y, 'src')
    for i in range(10):
        x, y = 14 + i, 29 - i
        p.put(x, y, 'bas'); p.put(x + 1, y, 'bas'); p.put(x + 2, y, 'bas'); p.put(x + 1, y - 1, 'bas')
        p.put(x + 2, y - 1, 'ol')
    for i in range(2):
        p.put(24 + i, 19 - i, 'metal3'); p.put(25 + i, 19 - i, 'metal3'); p.put(25 + i, 18 - i, 'metal3')
    p.put(13, 30, 'ol'); p.put(14, 30, 'ol'); p.put(13, 29, 'ol')
    return p

def icon_designer():
    """The form designer, an app: a window with a button and a box ticked, on the apps' violet."""
    p = Pic(32, 32)
    for y in range(3, 29):
        c = f'app{min(3, (y - 3) * 4 // 26)}'
        for x in range(3, 29):
            dx = max(9 - x - 0.5, 0, x + 0.5 - 23); dy = max(9 - y - 0.5, 0, y + 0.5 - 23)
            if dx * dx + dy * dy <= 36: p.put(x, y, c)
    p.line(6, 5, 25, 5, 'applight')
    p.rect(7, 8, 18, 16, 'snow')
    p.rect(7, 8, 18, 3, 'line')
    p.rect(9, 13, 9, 4, 'spin0')
    p.rect(9, 19, 3, 3, 'src'); p.rect(13, 20, 8, 1, 'line')
    p.line(23, 27, 26, 24, 'bas'); p.line(22, 27, 22, 27, 'ol')
    return p.outline('appol')

def icon_calculator():
    """The calculator, an app: a grey calculator, its display green, its keys white, = on the accent."""
    p = Pic(32, 32)
    p.rrect(6, 2, 20, 28, 3, 'metal2')
    p.rrect(7, 3, 18, 26, 2, 'metal1')
    p.rect(9, 5, 14, 6, 'ol')
    p.rect(17, 7, 4, 2, 'led'); p.rect(12, 7, 3, 2, 'led')
    for r in range(4):
        for c in range(3):
            p.rect(9 + c * 5, 13 + r * 4, 4, 3, 'accent' if (r, c) == (3, 2) else 'snow')
    return p.outline()

def icon_terminal():
    """The terminal, an app: a dark screen in a grey frame, a green prompt and its cursor on it."""
    p = Pic(32, 32)
    p.rrect(2, 4, 28, 24, 3, 'metal2')
    p.rrect(3, 5, 26, 22, 2, 'ol')
    p.rect(3, 5, 26, 3, 'metal1')
    for i in range(4):
        for dx in (0, 1):
            p.put(7 + i + dx, 11 + i, 'led'); p.put(7 + i + dx, 17 - i, 'led')
    p.rect(14, 17, 7, 2, 'led')
    return p.outline()

def icon_paint():
    """Paint, an app: a little picture (sky, a hill, the sun) in a grey frame, and a brush over it."""
    p = Pic(32, 32)
    p.rrect(2, 3, 25, 22, 2, 'metal2')
    p.rect(4, 5, 21, 18, 'sky')
    p.poly([(4, 23), (4, 17), (11, 12), (18, 17), (25, 14), (25, 23)], 'hill')
    p.disc(19.5, 9.5, 2.6, 'sun')
    for i in range(9):
        x, y = 17 + i, 29 - i
        p.put(x, y, 'bas'); p.put(x + 1, y, 'bas'); p.put(x, y - 1, 'bas')
    for i in range(9, 11):
        x, y = 17 + i, 29 - i
        p.put(x, y, 'metal1'); p.put(x + 1, y, 'metal1'); p.put(x, y - 1, 'metal1')
    p.put(29, 17, 'red'); p.put(28, 17, 'red'); p.put(29, 16, 'red'); p.put(30, 16, 'red')
    return p.outline()

def icon_monitor():
    """The activity monitor, an app: a dark screen, the CPU's bars on it in green, the highest yellow."""
    p = Pic(32, 32)
    p.rrect(2, 4, 28, 24, 3, 'metal2')
    p.rrect(3, 5, 26, 22, 2, 'ol')
    for x in range(5, 28, 2): p.put(x, 11, 'metal4'); p.put(x, 17, 'metal4')
    for i, h in enumerate([5, 8, 6, 11, 9, 14, 10, 17, 12, 7, 9, 13]):
        p.rect(5 + i * 2, 24 - h, 1, h, 'sun' if h > 15 else 'led')
    return p.outline()

def icon_mixer():
    """The mixer, an app: a dark desk, three faders at different heights, each with its LEDs beside it,
    green, the loudest yellow and red."""
    p = Pic(32, 32)
    p.rrect(2, 3, 28, 26, 3, 'metal2')
    p.rrect(3, 4, 26, 24, 2, 'ol')
    for i, (cap, lit) in enumerate([(12, 6), (19, 4), (9, 8)]):
        x = 5 + i * 8
        p.rect(x + 1, 7, 1, 19, 'metal4')                 # its slot
        p.rect(x - 1, cap, 5, 3, 'metal1')                # its cap
        p.rect(x - 1, cap + 1, 5, 1, 'snow')
        for j in range(8):                                # its LEDs, from the bottom
            y = 24 - j * 2
            c = ('red' if j == 7 else 'sun' if j >= 5 else 'led') if j < lit else 'metal4'
            p.put(x + 5, y, c)
    return p.outline()

def icon_controllers():
    """Controllers, an app: a light game controller with its four coloured buttons, its d-pad and a stick."""
    p = Pic(32, 32)
    p.rrect(5, 5, 6, 5, 2, 'metal4'); p.rrect(21, 5, 6, 5, 2, 'metal4')      # the bumpers
    p.poly([(7, 8), (25, 8), (29, 14), (31, 26), (28, 28), (22, 21), (10, 21), (4, 28), (1, 26), (3, 14)], 'metal1')
    p.poly([(7, 8), (25, 8), (27, 11), (5, 11)], 'metal0')
    p.disc(3.5, 26, 2.6, 'metal2'); p.disc(28.5, 26, 2.6, 'metal2')
    p.disc(10, 13.5, 3.1, 'ol'); p.disc(10, 13, 2, 'metal4')                  # a stick
    p.rect(12, 17, 5, 1, 'ol'); p.rect(14, 15, 1, 5, 'ol')                    # the d-pad
    for x, y, c in ((22, 10, 'sun'), (22, 16, 'led'), (19, 13, 'fold2'), (25, 13, 'red')): p.rect(x, y, 2, 2, c)
    p.put(16, 11, 'ol'); p.put(15, 11, 'ol')
    return p.outline()

def icon_sfx():
    """The sound effect workshop, an app: a speaker, its sound going out in waves, and a coin jumping
    out of it with a spark."""
    p = Pic(32, 32)
    p.rect(3, 12, 5, 9, 'metal2')                         # the speaker: its box …
    p.poly([(8, 12), (15, 5), (15, 27), (8, 20)], 'metal3')   # … and its cone
    p.line(9, 13, 14, 8, 'snow')
    for r, c in ((5, 'sky'), (9, 'sky'), (13, 'bas')):      # its waves
        for k in range(-9, 10):
            a = k * math.pi / 30
            p.put(15 + r * math.cos(a), 16 + r * math.sin(a), c)
            p.put(15 + r * math.cos(a) + 0.6, 16 + r * math.sin(a), c)
    p.disc(25, 8, 4.5, cube(5, 4, 0))                    # a coin …
    p.disc(25, 8, 3, cube(5, 5, 1))
    p.rect(24, 6, 2, 5, cube(5, 3, 0))
    for (x, y) in ((29, 3), (30, 2), (21, 3), (20, 2)): p.put(x, y, 'snow')   # … sparkling
    return p.outline()

def icon_fonts():
    """Fonts, an app: a big pixel letter A in the accent on a grid, a small a beside it."""
    p = Pic(32, 32)
    p.rrect(2, 2, 28, 28, 3, 'pageol')
    p.rrect(3, 3, 26, 26, 2, 'page')
    for i in range(5, 28, 4):                             # its grid
        p.line(i, 4, i, 27, 'pagefold'); p.line(4, i, 27, i, 'pagefold')
    a = ["..##..", ".#..#.", "#....#", "#....#", "######", "#....#", "#....#"]
    for y, row in enumerate(a):                           # the letter, a block a pixel
        for x, c in enumerate(row):
            if c == '#': p.rect(5 + x * 3, 6 + y * 3, 3, 3, 'accent')
    for (x, y) in ((24, 21), (25, 21), (26, 22), (24, 23), (25, 23), (26, 23), (23, 24), (26, 24), (24, 25), (25, 25), (26, 25)):
        p.put(x, y, 'ink')                                # a small a
    return p.outline()

def icon_find():
    """Find, an app: a magnifying glass over a page."""
    p = page()
    for y in (10, 13, 16): p.line(9, y, 22, y, 'line')
    p.disc(15.5, 16.5, 7.2, 'metal3')
    p.disc(15.5, 16.5, 5.6, 'sky')
    p.line(12, 14, 14, 12, 'snow')
    for i in range(7):
        p.put(20 + i, 22 + i, 'bas'); p.put(21 + i, 22 + i, 'bas'); p.put(20 + i, 23 + i, 'bas')
    return p.outline()

def icon_tracker():
    """The tracker, an app: a dark screen of a pattern's rows, the notes white, the instruments blue,
    the effects yellow, the cursor's row lit."""
    p = Pic(32, 32)
    p.rrect(2, 4, 28, 24, 3, 'metal2')
    p.rrect(3, 5, 26, 22, 2, 'ol')
    p.rect(4, 15, 24, 3, 'accent')
    for i, y in enumerate(range(7, 26, 3)):
        if i % 2 == 0 or y == 16:
            p.rect(6, y, 5, 1, 'snow'); p.rect(12, y, 2, 1, 'sky')
        else:
            p.rect(6, y, 5, 1, 'metal4')
        if i in (1, 3, 5): p.rect(16, y, 3, 1, 'sun')
        if i in (0, 2, 4, 6) or y == 16:
            p.rect(21, y, 5, 1, 'snow' if y == 16 else 'metal4')
    return p.outline()

def icon_help():
    """Help, an app: the manual, a blue book, its pages at the right, a ? on its cover."""
    p = Pic(32, 32)
    p.rect(8, 4, 19, 25, 'page')
    p.line(26, 4, 26, 28, 'pageol')
    for y in range(6, 28, 3): p.line(24, y, 25, y, 'line')
    p.rrect(5, 3, 18, 26, 2, 'spin0')
    p.rect(5, 3, 3, 26, 'fold2')
    q = ['.###.', '#...#', '....#', '...#.', '..#..', '.....', '..#..']
    for j, r in enumerate(q):
        for i, b in enumerate(r):
            if b == '#':
                p.put(11 + i, 9 + j * 2, 'snow'); p.put(12 + i, 9 + j * 2, 'snow')
                p.put(11 + i, 10 + j * 2, 'snow'); p.put(12 + i, 10 + j * 2, 'snow')
    return p.outline()

def icon_browser():
    """The browser, an app: a blue globe, its meridians and parallels white."""
    p = Pic(32, 32)
    p.disc(15.5, 15.5, 13.2, 'spin0')
    p.disc(13.5, 12.5, 6.5, 'sky')
    for x in range(32):
        for y in range(32):
            dx, dy = x - 15.5, y - 15.5
            if dx * dx + dy * dy > 12.6 ** 2: continue
            if abs(dy) < 0.6 or abs(dy - 6.5) < 0.5 or abs(dy + 6.5) < 0.5: p.put(x, y, 'snow')
            if abs(dx) < 0.6: p.put(x, y, 'snow')
            if abs(abs(dx) - 6.8 * math.sqrt(max(0, 1 - (dy / 12.6) ** 2))) < 0.55: p.put(x, y, 'snow')
    return p.outline()

def icon_irc():
    """IRC, an app: two speech bubbles, a blue one with a # in it, a white one answering with dots."""
    p = Pic(32, 32)
    p.rrect(2, 3, 20, 14, 4, 'spin0')
    p.poly([(6, 15), (12, 15), (5, 22)], 'spin0')
    for x in (9, 14):
        p.line(x + 1, 6, x - 1, 14, 'snow')
    for y in (8, 12):
        p.line(6, y, 17, y, 'snow')
    p.rrect(10, 13, 21, 14, 5, 'ol')
    p.poly([(20, 25), (28, 25), (29, 31)], 'ol')
    p.rrect(11, 14, 19, 12, 4, 'page')
    p.poly([(21, 24), (27, 24), (28, 30)], 'page')
    for x in (15, 20, 25):
        p.rect(x - 1, 19, 2, 2, 'spin0')
    return p.outline()

def icon_texttv():
    """Text TV, an app: a television of the time, on its dark screen a page of teletext: a yellow
    heading, a block of colour, lines of white and cyan text."""
    p = Pic(32, 32)
    p.line(11, 1, 15, 5, 'metal3'); p.line(21, 1, 17, 5, 'metal3')
    p.rrect(2, 5, 28, 21, 3, 'metal2')
    p.rrect(4, 7, 20, 17, 2, 'black')
    p.rect(6, 9, 9, 2, 'cube550'); p.rect(17, 9, 5, 2, 'cube054')
    p.rect(6, 13, 4, 3, 'cube014'); p.rect(11, 13, 11, 1, 'snow'); p.rect(11, 15, 8, 1, 'snow')
    p.rect(6, 18, 16, 1, 'cube054')
    p.rect(6, 20, 10, 1, 'snow'); p.rect(18, 20, 4, 1, 'cube550')
    p.disc(27, 11, 1.6, 'metal3'); p.disc(27, 16, 1.6, 'metal3')
    for y in (20, 22): p.rect(26, y, 3, 1, 'line')
    p.rect(6, 26, 4, 2, 'metal3'); p.rect(22, 26, 4, 2, 'metal3')
    return p.outline()

def icon_term():
    """Term, an app: a monitor of the time, a BBS's coloured blocks on its dark screen, a cursor."""
    p = Pic(32, 32)
    p.rrect(2, 3, 28, 22, 3, 'metal2')
    p.rrect(4, 5, 24, 17, 2, 'black')
    for x, c in ((6, 'bas'), (10, 'sun'), (14, 'hill'), (18, 'sky'), (22, 'mus')):
        p.rect(x, 7, 4, 3, c)
    for x in range(6, 26, 2):
        p.put(x, 12, 'line')
    p.rect(6, 15, 8, 1, 'led'); p.rect(15, 15, 3, 1, 'led')
    p.rect(6, 18, 3, 2, 'page')
    p.rect(11, 25, 10, 2, 'metal3')
    p.rect(8, 27, 16, 2, 'metal2')
    return p.outline()

def icon_archives():
    """Archives, an app: a cardboard box, a band of tape over its top, files coming out."""
    p = Pic(32, 32)
    p.rect(10, 3, 12, 14, 'page')
    for y in (6, 9, 12): p.line(12, y, 19, y, 'line')
    p.rect(4, 13, 24, 16, 'fold1')
    p.rect(4, 13, 24, 3, 'fold2')
    p.rect(13, 13, 6, 16, 'fold0')
    p.line(4, 21, 27, 21, 'fold2')
    return p.outline()

def icon_deepfield():
    """Deep Field, a game: a dark field of sectors, a black hole's ring, a yellow beacon."""
    p = Pic(32, 32)
    p.rrect(2, 2, 28, 28, 3, 'black')
    for (x, y) in ((6, 6), (24, 5), (8, 22), (26, 25), (19, 12)): p.put(x, y, 'snow')
    p.disc(12.5, 18.5, 7.5, 'sun')
    p.disc(12.5, 18.5, 4.6, 'black')
    p.line(22, 6, 22, 18, 'snow')
    for i in range(5): p.line(23, 6 + i, 27 - i, 6 + i, 'sun')
    return p.outline()

def icon_stardust():
    """Stardust, a game: a dark well, glowing blocks stacked in it, one falling."""
    p = Pic(32, 32)
    p.rrect(4, 2, 24, 28, 2, 'black')
    for (x, y) in ((8, 6), (22, 9), (13, 4)): p.put(x, y, 'snow')
    for (x, y, c) in ((6, 24, 'sky'), (11, 24, 'sky'), (16, 24, 'sun'), (21, 24, 'spin0'),
                      (6, 19, 'hill'), (16, 19, 'sun'), (21, 19, 'spin0'), (11, 9, 'sky'), (16, 9, 'sky'), (11, 14, 'sky')):
        p.rect(x, y, 5, 5, c)
        p.put(x + 1, y + 1, 'snow')
    return p.outline()

def icon_pulsar():
    """Pulsar, a game: a dark field, a row of crystals, a glowing pulsar with its beams, a paddle."""
    p = Pic(32, 32)
    p.rrect(2, 2, 28, 28, 3, 'black')
    for i, c in enumerate((232, 246, 127, 100)):        # red, gold, green, cyan (the cube's numbers)
        p.rect(4 + i * 6, 5, 5, 3, c)
        p.put(4 + i * 6, 5, 'snow')
    for (x, y) in ((7, 13), (25, 11), (6, 22)): p.put(x, y, 'snow')
    p.line(17, 10, 17, 22, 195)
    p.line(11, 16, 23, 16, 195)
    p.disc(17.5, 16.5, 3.4, 155)
    p.disc(17.5, 16.5, 2.2, 'snow')
    p.rect(9, 25, 14, 3, 125)
    p.rect(9, 25, 14, 1, 195)
    return p.outline()

def icon_comettrail():
    """Comet Trail, a game: a dark field, a comet's white head, its trail curving behind it from
    yellow to red, a star ahead of it."""
    p = Pic(32, 32)
    p.rrect(2, 2, 28, 28, 3, 'black')
    for (x, y) in ((6, 6), (26, 24), (8, 26)): p.put(x, y, 'snow')
    trail = [(7, 21, 1.2, 137), (9, 19, 1.5, 167), (11, 17, 1.8, 201), (13, 15, 2.1, 236),
             (15, 13.5, 2.4, 241), (17, 12, 2.7, 246), (19, 11, 3.0, 251)]
    for (x, y, r, c) in trail: p.disc(x, y, r, c)
    p.disc(22, 10, 3.6, 254)
    p.disc(22, 10, 2.0, 'snow')
    p.line(26, 17, 26, 21, 253)
    p.line(24, 19, 28, 19, 253)
    p.put(26, 19, 'snow')
    return p.outline()

def icon_constellations():
    """Constellations, a game: a night sky, a constellation's stars joined by lines, a card turned."""
    p = Pic(32, 32)
    p.rrect(2, 2, 28, 28, 3, 'black')
    stars = [(6, 9), (11, 15), (16, 10), (21, 16), (26, 8)]
    for a, b in zip(stars, stars[1:]): p.line(*a, *b, cube(1, 2, 3))
    for (x, y) in stars:
        p.put(x, y, 'snow'); p.put(x - 1, y, cube(3, 4, 4)); p.put(x + 1, y, cube(3, 4, 4))
        p.put(x, y - 1, cube(3, 4, 4)); p.put(x, y + 1, cube(3, 4, 4))
    p.rrect(15, 19, 11, 11, 2, cube(1, 2, 4))
    p.rrect(16, 20, 9, 9, 1, cube(0, 1, 3))
    p.put(20, 24, 'snow'); p.line(18, 24, 22, 24, cube(3, 4, 4)); p.line(20, 22, 20, 26, cube(3, 4, 4))
    return p.outline()

def cube(r, g, b): return CUBE + r * 30 + g * 5 + b

def icon_mapedit():
    """The map editor, an app: a level made of tiles, sky, a cloud, grass on earth, water, a block in
    the air, its grid's lines, and a pencil over it."""
    p = Pic(32, 32)
    p.rrect(2, 4, 28, 24, 2, cube(2, 4, 4))
    p.rect(6, 8, 7, 3, 'snow'); p.rect(8, 7, 3, 1, 'snow')
    for x in range(2, 30, 6):
        p.rect(x, 19, 6, 9, cube(3, 2, 0)); p.rect(x, 19, 6, 2, cube(1, 4, 1))
    p.rect(20, 19, 10, 9, cube(1, 2, 4)); p.rect(20, 19, 10, 1, cube(3, 4, 4))
    p.rect(14, 12, 6, 4, cube(5, 3, 0)); p.rect(14, 12, 6, 1, cube(5, 5, 1))
    for x in range(8, 30, 6): p.line(x, 5, x, 26, cube(1, 3, 4))
    for y in range(10, 28, 6): p.line(3, y, 28, y, cube(1, 3, 4))
    p.poly([(22, 6), (25, 3), (29, 7), (26, 10)], cube(5, 4, 0))
    p.poly([(22, 6), (26, 10), (20, 12)], cube(5, 4, 3)); p.put(20, 12, 'black')
    return p.outline()

def constellation_cards():
    """Constellations' cards: 20 pictures of the sky and what goes into it, 32 × 32, 0 see-through."""
    import math
    cards = []
    def new(): return Pic(32, 32)
    # 1 the Sun
    p = new()
    for k in range(8):
        a = k * math.pi / 4
        p.line(16 + 10 * math.cos(a), 16 + 10 * math.sin(a), 16 + 14 * math.cos(a), 16 + 14 * math.sin(a), cube(5, 4, 0))
    p.disc(16, 16, 8.5, cube(5, 5, 0)); p.disc(14, 14, 3, cube(5, 5, 3)); cards.append(p)
    # 2 a crescent Moon
    p = new(); p.disc(16, 16, 12, cube(5, 5, 3)); p.disc(22, 12, 10.5, 0); p.disc(11, 19, 1.5, cube(4, 4, 2)); cards.append(p)
    # 3 the Earth
    p = new(); p.disc(16, 16, 12, cube(1, 3, 4))
    for (x, y, r) in ((11, 11, 4), (14, 9, 3), (20, 20, 5), (22, 17, 3), (9, 20, 2)): p.disc(x, y, r, cube(1, 4, 1))
    p.line(8, 14, 14, 14, 'snow'); p.line(18, 10, 24, 10, 'snow'); cards.append(p)
    # 4 a ringed planet
    p = new()
    def ring(front):
        for k in range(200):
            a = k * math.pi / 100
            if (math.sin(a) > 0) == front:
                for d in (0, 0.8):
                    p.put(16 + (14.5 - d) * math.cos(a), 16 + (4.5 - d / 3) * math.sin(a), cube(4, 3, 2))
    ring(False); p.disc(16, 16, 8, cube(5, 4, 2)); p.line(9, 14, 23, 14, cube(4, 3, 1)); ring(True); cards.append(p)
    # 5 the red planet
    p = new(); p.disc(16, 16, 11, cube(5, 2, 0))
    for (x, y, r) in ((12, 18, 3), (20, 13, 2), (19, 21, 2)): p.disc(x, y, r, cube(3, 1, 0))
    p.disc(16, 6, 2.5, 'snow'); cards.append(p)
    # 6 a comet
    p = new()
    for k in range(17, -1, -1):
        c = (cube(5, 5, 2), cube(4, 4, 3), cube(3, 3, 4), cube(2, 2, 4))[min(3, k // 5)]
        p.disc(23 - k * 1.1, 9 + k * 1.1, 4.6 - k * 0.12, c)
    p.disc(23, 9, 4.5, cube(5, 5, 3)); p.disc(23, 9, 2.5, 'snow'); cards.append(p)
    # 7 a rocket
    p = new()
    p.poly([(16, 2), (21, 10), (21, 23), (11, 23), (11, 10)], 'snow')
    p.poly([(16, 2), (20, 8), (12, 8)], cube(5, 1, 0))
    p.disc(16, 13, 2.5, cube(1, 3, 4))
    p.poly([(11, 17), (6, 25), (11, 23)], cube(5, 1, 0)); p.poly([(21, 17), (26, 25), (21, 23)], cube(5, 1, 0))
    p.poly([(12, 24), (20, 24), (16, 31)], cube(5, 3, 0)); p.poly([(14, 24), (18, 24), (16, 28)], cube(5, 5, 1)); cards.append(p)
    # 8 a flying saucer
    p = new(); p.disc(16, 13, 6, cube(2, 5, 3)); p.disc(14, 11, 2, cube(4, 5, 4))
    for y in range(15, 21):
        w = 14 - abs(y - 17) * 2
        p.line(16 - w, y, 16 + w, y, cube(3, 3, 3) if y < 18 else cube(2, 2, 2))
    for x in (7, 12, 17, 22): p.put(x + 1, 18, cube(5, 5, 0))
    p.line(10, 21, 7, 25, cube(3, 3, 3)); p.line(22, 21, 25, 25, cube(3, 3, 3)); cards.append(p)
    # 9 a satellite
    p = new(); p.rect(13, 12, 6, 8, cube(5, 4, 1)); p.rect(14, 13, 2, 6, cube(5, 5, 3))
    for x0 in (2, 21):
        p.rect(x0, 13, 9, 6, cube(1, 2, 4))
        for x in range(x0 + 2, x0 + 9, 3): p.line(x, 13, x, 18, cube(2, 3, 4))
    p.line(11, 16, 13, 16, cube(3, 3, 3)); p.line(19, 16, 21, 16, cube(3, 3, 3))
    p.line(16, 12, 16, 7, cube(3, 3, 3)); p.disc(16, 6, 1.5, cube(5, 5, 4)); cards.append(p)
    # 10 a spacesuit's helmet
    p = new(); p.disc(16, 16, 12, 'snow'); p.rrect(8, 10, 16, 11, 4, cube(5, 4, 0))
    p.line(11, 12, 14, 12, cube(5, 5, 3)); p.line(10, 13, 11, 13, cube(5, 5, 3))
    p.rect(10, 27, 12, 3, cube(3, 3, 3)); cards.append(p)
    # 11 a star
    p = new()
    pts = []
    for k in range(10):
        a = -math.pi / 2 + k * math.pi / 5
        r = 14 if k % 2 == 0 else 6
        pts.append((16 + r * math.cos(a), 17 + r * math.sin(a)))
    p.poly(pts, cube(5, 5, 1)); p.disc(16, 17, 3, cube(5, 5, 3)); cards.append(p)
    # 12 a spiral galaxy
    p = new()
    for arm in (0, math.pi):
        for k in range(120):
            t = k / 120 * 3.2
            r = 2 + t * 4
            x, y = 16 + r * math.cos(t + arm), 16 + r * 0.7 * math.sin(t + arm)
            p.disc(x, y, max(0.6, 2.2 - t * 0.5), cube(3, 1, 4) if t > 1 else cube(4, 3, 4))
    p.disc(16, 16, 3, cube(5, 4, 4)); p.disc(16, 16, 1.5, 'snow'); cards.append(p)
    # 13 a black hole
    p = new()
    for k in range(240):
        a = k * math.pi / 120
        for d in (0, 1, 2):
            p.put(16 + (13 - d) * math.cos(a), 16 + (6 - d / 2) * math.sin(a), (cube(5, 3, 0), cube(5, 4, 1), cube(4, 2, 0))[d])
    p.disc(16, 16, 6.5, cube(0, 0, 0)); p.disc(16, 16, 7.5, cube(0, 0, 0))
    for k in range(120):
        a = k * math.pi / 60
        if math.sin(a) > 0.2: p.put(16 + 13 * math.cos(a), 16 + 6 * math.sin(a), cube(5, 3, 0))
    cards.append(p)
    # 14 an asteroid
    p = new()
    p.poly([(8, 9), (15, 4), (24, 7), (28, 15), (25, 24), (16, 28), (7, 24), (4, 16)], 'metal3')
    p.poly([(10, 10), (15, 6), (22, 8), (14, 13)], 'metal2')
    for (x, y, r) in ((19, 17, 3), (11, 20, 2), (22, 23, 1.5)):
        p.disc(x, y, r, 'metal4'); p.disc(x - 0.6, y - 0.6, r - 1, 'metal3')
    cards.append(p)
    # 15 a telescope
    p = new()
    for k in range(5): p.line(6, 18 - k, 24, 8 - k, cube(4, 4, 4) if k else cube(2, 2, 3))
    p.rect(23, 3, 4, 7, cube(1, 2, 4)); p.line(14, 15, 9, 29, cube(3, 2, 1)); p.line(15, 15, 15, 29, cube(3, 2, 1))
    p.line(16, 15, 21, 29, cube(3, 2, 1)); p.disc(15, 15, 2, cube(3, 3, 3)); cards.append(p)
    # 16 a visitor from far away
    p = new()
    p.poly([(16, 3), (25, 8), (27, 16), (21, 27), (16, 29), (11, 27), (5, 16), (7, 8)], cube(2, 5, 1))
    p.poly([(8, 13), (14, 15), (13, 20), (9, 18)], cube(0, 0, 0)); p.poly([(24, 13), (18, 15), (19, 20), (23, 18)], cube(0, 0, 0))
    p.put(10, 15, 'snow'); p.put(22, 15, 'snow'); p.line(14, 24, 18, 24, cube(1, 3, 0)); cards.append(p)
    # 17 a shooting star
    p = new()
    for k in range(18):
        c = (cube(5, 5, 3), cube(4, 4, 4), cube(3, 3, 4), cube(2, 2, 4))[min(3, k // 5)]
        p.line(20 - k, 12 + k, 20 - k, 12 + k + 1, c); p.put(21 - k, 12 + k, c)
    pts = []
    for k in range(10):
        a = -math.pi / 2 + k * math.pi / 5
        r = 7 if k % 2 == 0 else 3
        pts.append((22 + r * math.cos(a), 10 + r * math.sin(a)))
    p.poly(pts, cube(5, 5, 1)); cards.append(p)
    # 18 a radio dish
    p = new()
    for k in range(160):
        a = math.pi * 0.15 + k / 160 * math.pi * 1.0
        for d in (0, 1, 2): p.put(16 + (12 - d) * math.cos(a) * 0.95, 12 + (12 - d) * math.sin(a) * 0.6, 'silver' if d < 2 else 'metal3')
    p.line(5, 14, 27, 10, 'metal3'); p.line(16, 12, 16, 4, 'metal3'); p.disc(16, 4, 1.5, cube(5, 1, 0))
    p.rect(14, 19, 4, 7, 'metal3'); p.rect(9, 26, 14, 3, 'metal4'); cards.append(p)
    # 19 a lander on the Moon
    p = new()
    p.poly([(11, 8), (21, 8), (24, 13), (21, 18), (11, 18), (8, 13)], cube(5, 4, 1))
    p.disc(16, 12, 2, cube(1, 2, 3)); p.rect(12, 18, 8, 4, cube(3, 3, 3))
    p.line(11, 18, 5, 27, cube(3, 3, 3)); p.line(21, 18, 27, 27, cube(3, 3, 3))
    p.line(3, 27, 7, 27, cube(3, 3, 3)); p.line(25, 27, 29, 27, cube(3, 3, 3)); p.line(16, 22, 16, 25, cube(5, 3, 0))
    cards.append(p)
    # 20 a nebula
    p = new()
    for (x, y, r, c) in ((11, 13, 7, cube(2, 2, 4)), (20, 11, 6, cube(4, 2, 4)), (17, 19, 8, cube(5, 2, 4)),
                         (9, 21, 5, cube(3, 2, 4)), (23, 21, 5, cube(2, 3, 4)), (16, 15, 4, cube(5, 4, 4))):
        p.disc(x, y, r, c)
    for (x, y) in ((8, 10), (24, 9), (14, 24), (21, 16), (12, 17)): p.put(x, y, 'snow')
    cards.append(p)
    return [c.outline() for c in cards]

def icon_todo():
    """To Do, an app: a page, a list of boxes on it, the first two ticked green."""
    p = page()
    for i, y in enumerate((9, 15, 21)):
        p.rect(9, y, 5, 5, 'pageol')
        p.rect(10, y + 1, 3, 3, 'hill' if i < 2 else 'page')
        p.line(16, y + 2, 23, y + 2, 'line')
    return p.outline()

def icon_calendar():
    """The calendar, an app: a leaf of a calendar, red at its top, its days in rows, one blue."""
    p = Pic(32, 32)
    p.rrect(4, 4, 24, 25, 2, 'page')
    p.rect(4, 4, 24, 7, 'bas')
    p.line(10, 2, 10, 6, 'pageol'); p.line(21, 2, 21, 6, 'pageol')
    for row in range(4):
        for col in range(5):
            x, y = 7 + col * 4, 13 + row * 4
            p.rect(x, y, 3, 2, 'spin0' if (row, col) == (2, 3) else 'line')
    return p.outline()

def icon_printer():
    """The printer, an app: a dot matrix printer, green-bar paper coming up out of it."""
    p = Pic(32, 32)
    p.rect(8, 2, 16, 16, 'page')
    for y in (4, 10): p.rect(8, y, 16, 3, 'hill')
    for y in (5, 8, 11, 14): p.line(10, y, 21, y, 'line')
    for y in range(3, 17, 3): p.put(9, y, 'pageol'); p.put(22, y, 'pageol')
    p.rrect(3, 16, 26, 12, 2, 'metal3')
    p.rect(3, 16, 26, 3, 'fold2')
    p.rect(6, 22, 20, 2, 'black')
    p.rect(22, 25, 3, 2, 'led')
    return p.outline()

def paint_tools():
    """Paint's tools, 16 × 16 each: pencil, line, rectangle, filled rectangle, oval, filled oval,
    fill, picker, spray, the brush taken from the picture, a polygon and a filled one, a curve, text."""
    def pencil():
        p = Pic(16, 16)
        for t in range(2, 10):
            p.put(3 + t, 12 - t, 'bas'); p.put(4 + t, 12 - t, 'bas'); p.put(3 + t, 13 - t, 'bas')
        for t in range(10, 12):
            p.put(3 + t, 12 - t, 'red'); p.put(4 + t, 12 - t, 'red'); p.put(3 + t, 13 - t, 'red')
        p.put(3, 13, 'text'); p.put(4, 12, 'text'); p.put(3, 12, 'text'); p.put(4, 13, 'text'); p.put(2, 14, 'text')
        return p
    def line():
        p = Pic(16, 16)
        p.line(2, 13, 13, 2, 'text')
        return p
    def rect(filled):
        p = Pic(16, 16)
        if filled: p.rect(2, 3, 12, 10, 'spin0')
        for x in range(2, 14): p.put(x, 3, 'text'); p.put(x, 12, 'text')
        for y in range(3, 13): p.put(2, y, 'text'); p.put(13, y, 'text')
        return p
    def oval(filled):
        p = Pic(16, 16)
        p.disc(8, 8, 6.2, 'text')
        p.disc(8, 8, 5.1, 'spin0' if filled else 0)
        return p
    def fill():
        p = Pic(16, 16)
        p.poly([(3, 6), (12, 6), (11, 14), (4, 14)], 'metal1')
        p.line(3, 6, 12, 6, 'text'); p.line(3, 6, 4, 14, 'text'); p.line(12, 6, 11, 14, 'text'); p.line(4, 14, 11, 14, 'text')
        p.line(5, 6, 6, 2, 'text'); p.line(10, 6, 9, 2, 'text'); p.line(6, 2, 9, 2, 'text')
        p.rect(13, 8, 2, 4, 'spin0'); p.put(13, 12, 'spin0')
        return p
    def picker():
        p = Pic(16, 16)
        for t in range(0, 7):
            p.put(3 + t, 12 - t, 'metal2'); p.put(4 + t, 12 - t, 'metal2')
        p.put(2, 13, 'spin0'); p.put(3, 13, 'spin0'); p.put(2, 14, 'spin0')
        p.rect(10, 3, 3, 3, 'text'); p.put(13, 2, 'text'); p.put(12, 2, 'text'); p.put(13, 3, 'text')
        p.put(9, 6, 'text'); p.put(10, 7, 'text')
        return p
    def spray():
        p = Pic(16, 16)
        p.rect(3, 7, 6, 8, 'metal1')
        p.line(3, 7, 3, 14, 'text'); p.line(8, 7, 8, 14, 'text'); p.line(3, 14, 8, 14, 'text')
        p.rect(4, 5, 4, 2, 'text'); p.put(5, 4, 'text')
        for x, y in ((11, 2), (13, 4), (10, 5), (14, 7), (12, 6), (11, 9), (13, 10), (14, 3)): p.put(x, y, 'spin0')
        return p
    def brush():
        p = Pic(16, 16)
        p.rect(4, 5, 8, 6, 'spin0')
        p.disc(8, 8, 2.2, 'sun')
        for t in range(1, 15, 2):
            p.put(t, 1, 'text'); p.put(t + 1, 14, 'text'); p.put(1, t + 1, 'text'); p.put(14, t, 'text')
        return p
    def polygon(filled):
        p = Pic(16, 16)
        pts = [(2, 12), (6, 2), (13, 5), (11, 13)]
        if filled: p.poly([(x + 0.5, y + 0.5) for x, y in pts], 'spin0')
        for (x0, y0), (x1, y1) in zip(pts, pts[1:] + pts[:1]): p.line(x0, y0, x1, y1, 'text')
        return p
    def curve():
        p = Pic(16, 16)
        prev = None
        for i in range(0, 21):
            t = i / 20
            x = (1 - t) ** 2 * 2 + 2 * (1 - t) * t * 8 + t * t * 13
            y = (1 - t) ** 2 * 13 + 2 * (1 - t) * t * -6 + t * t * 13
            if prev: p.line(round(prev[0]), round(prev[1]), round(x), round(y), 'text')
            prev = (x, y)
        return p
    def text():
        p = Pic(16, 16)
        p.line(3, 13, 8, 2, 'text'); p.line(4, 13, 8, 3, 'text')
        p.line(8, 2, 13, 13, 'text'); p.line(8, 3, 12, 13, 'text')
        p.line(5, 9, 11, 9, 'text')
        return p
    return [pencil(), line(), rect(False), rect(True), oval(False), oval(True), fill(), picker(), spray(), brush(),
            polygon(False), polygon(True), curve(), text()]

def icon_doc(kind):
    p = page()
    if kind == 'bas':
        p.rect(8, 18, 16, 9, 'bas'); tiny(p, 'BAS', 10, 20, 'snow')
        for y in (9, 12, 15): p.line(9, y, 22, y, 'line')
    elif kind == 'src':
        p.rect(8, 18, 16, 9, 'src'); tiny(p, 'ASM', 10, 20, 'snow')
        for y, w in ((9, 10), (12, 13), (15, 8)): p.line(9, y, 9 + w, y, 'line')
    elif kind == 'text':
        for y, w in ((10, 13), (13, 15), (16, 11), (19, 15), (22, 12), (25, 9)): p.line(9, y, 9 + w, y, 'line')
    elif kind == 'pic':
        p.rect(9, 11, 15, 15, 'sky')
        p.disc(19.5, 15.5, 2.4, 'sun')
        p.poly([(9, 26), (9, 21), (14, 17), (19, 22), (24, 19), (24, 26)], 'hill')
    elif kind == 'music':
        p.disc(12.5, 23.5, 2.6, 'mus'); p.disc(20.5, 21.5, 2.6, 'mus')
        p.rect(14, 11, 2, 13, 'mus'); p.rect(22, 9, 2, 13, 'mus')
        p.poly([(14, 11), (24, 9), (24, 12), (14, 14)], 'mus')
    return p

def icon_trash(full):
    """A metal can with a lid; full, papers over its top."""
    p = Pic(32, 32)
    p.poly([(7, 11), (25, 11), (23, 30), (9, 30)], 'metal1')
    p.poly([(7, 11), (11, 11), (11.5, 30), (9, 30)], 'metal0')
    for x in (13, 17, 21): p.line(x, 14, x - (x - 16) / 8, 27, 'metal3')
    if full:
        p.poly([(8, 9), (14, 2), (19, 7), (13, 10)], 'page'); p.line(8, 9, 14, 2, 'pageol'); p.line(14, 2, 19, 7, 'pageol')
        p.poly([(15, 9), (23, 1), (27, 6), (21, 10)], 'pagefold'); p.line(15, 9, 23, 1, 'pageol'); p.line(23, 1, 27, 6, 'pageol')
    else:
        p.rect(13, 5, 6, 2, 'metal3')
    p.rrect(5, 7, 22, 4, 1, 'metal2')
    p.rect(6, 7, 20, 1, 'metal0')
    return p.outline()

ICONS = [('drive', icon_drive()), ('folder', icon_folder()), ('app', icon_app()), ('bas', icon_doc('bas')),
         ('src', icon_doc('src')), ('text', icon_doc('text')), ('pic', icon_doc('pic')), ('music', icon_doc('music')),
         ('file', icon_doc('file')), ('trash', icon_trash(False)), ('trashfull', icon_trash(True))]

def small(pic):
    """An icon at half its size, for lists: each 2 × 2 block as its lower right pixel, or any that
    is not see-through, so that thin outlines stay."""
    p = Pic(16, 16)
    for y in range(16):
        for x in range(16):
            block = [pic.p[2 * y + 1][2 * x + 1], pic.p[2 * y][2 * x + 1], pic.p[2 * y + 1][2 * x], pic.p[2 * y][2 * x]]
            p.p[y][x] = next((c for c in block if c), 0)
    return p

# ── Pointers, buttons and the star ───────────────────────────────────────────────
ARROW = ['X', 'XX', 'XoX', 'XooX', 'XoooX', 'XooooX', 'XoooooX', 'XooooooX', 'XoooooooX', 'XooooooooX',
         'XoooooooooX', 'XooooooXXXXX', 'XoooXooX', 'XooXXooX', 'XoX..XooX', 'XX...XooX', 'X.....XooX',
         '......XooX', '.......XX']
def pointer():
    p = Pic(12, 19)
    for y, r in enumerate(ARROW):
        for x, c in enumerate(r):
            if c == 'X': p.put(x, y, 'black')
            elif c == 'o': p.put(x, y, 'snow')
    return p

def busy():
    p = Pic(16, 16)
    for k in range(12):
        a = k * math.tau / 12
        c = ('spin0', 'spin1', 'spin2')[min(2, k // 4)]
        p.disc(8 + math.cos(a) * 5.5, 8 + math.sin(a) * 5.5, 1.7, c)
    return p

def button(c, edge):
    p = Pic(12, 12)
    p.disc(6, 6, 5.6, edge)
    p.disc(6, 6, 4.7, c)
    return p

def star(size):
    p = Pic(size, size)
    m = size / 2
    for y in range(size):
        for x in range(size):
            dx, dy = abs(x + 0.5 - m) / m, abs(y + 0.5 - m) / m
            # a four-pointed star: |x|^0.5 + |y|^0.5 < 1
            if dx ** 0.55 + dy ** 0.55 < 1.0:
                t = (x + y) / (2 * size)
                p.put(x, y, f'star{min(4, int(t * 5))}')
    return p

def check(c='text'):
    p = Pic(8, 8)
    for x, y in ((0, 4), (1, 5), (2, 6), (3, 5), (4, 4), (5, 3), (6, 2), (7, 1)):
        p.put(x, y, c); p.put(x, y - 1, c)
    return p

def back_button(down=False, fwd=False, off=False):
    """A small rounded button with a chevron pointing left (back) or right (forward); grey when there
    is nowhere to go."""
    p = Pic(16, 13)
    p.rrect(0, 0, 16, 13, 3, 'buttonedge')
    p.rrect(1, 1, 14, 11, 2, 'grey' if down else 'button')
    c = 'greydark' if off else 'text'
    for k in range(4):
        for x in (6 + k, 7 + k):
            if fwd: x = 15 - x
            p.put(x, 6 - k, c); p.put(x, 6 + k, c)
    return p

# The logo on the desktop, at its bottom right: NovaOS's star in its colours, and "NOVAOS" in the
# line letters of Nova 68's icon, pressed into the desktop: light, with a shadow under them (the
# desktop's own colours a line at a time, so that it suits every theme). Drawn four times as large,
# then each pixel the colour most of it is
LETTERS = {
    'N': [[(0, 6), (0, 0), (6, 6), (6, 0)]],
    'O': [[(1, 0), (5, 0), (6, 1), (6, 5), (5, 6), (1, 6), (0, 5), (0, 1), (1, 0)]],
    'V': [[(0, 0), (0, 3), (3, 6), (6, 3), (6, 0)]],
    'A': [[(0, 6), (0, 2), (2, 0), (4, 0), (6, 2), (6, 6)], [(0, 3.5), (6, 3.5)]],
    'S': [[(6, 0), (1, 0), (0, 1), (0, 2), (1, 3), (5, 3), (6, 4), (6, 5), (5, 6), (0, 6)]],
}

def logo():
    SS, STAR, UNIT, GAP, R = 4, 44, 2.6, 5, 1.45
    word = 'NOVAOS'
    text_w = len(word) * 6 * UNIT + (len(word) - 1) * GAP
    w, h = int(STAR + 12 + text_w + 4), STAR + 4
    W, H = w * SS, h * SS
    body = bytearray(W * H)                              # the letters
    star_m = bytearray(W * H)                            # the star
    def seg(mask, a, b, r):
        (x0, y0), (x1, y1) = a, b
        minx, maxx = int(min(x0, x1) - r) - 1, int(max(x0, x1) + r) + 2
        miny, maxy = int(min(y0, y1) - r) - 1, int(max(y0, y1) + r) + 2
        for y in range(max(0, miny), min(H, maxy)):
            for x in range(max(0, minx), min(W, maxx)):
                px, py = x + 0.5, y + 0.5
                # a square brush swept along the line (as the icon's letters)
                dx, dy = x1 - x0, y1 - y0
                l2 = dx * dx + dy * dy
                t = 0 if l2 == 0 else max(0, min(1, ((px - x0) * dx + (py - y0) * dy) / l2))
                cx, cy = x0 + t * dx, y0 + t * dy
                if abs(px - cx) <= r and abs(py - cy) <= r: mask[y * W + x] = 1
    tx, ty = (STAR + 12) * SS, (h - 6 * UNIT) / 2 * SS
    for i, ch in enumerate(word):
        ox = tx + i * (6 * UNIT + GAP) * SS
        for line in LETTERS[ch]:
            pts = [(ox + x * UNIT * SS, ty + y * UNIT * SS) for x, y in line]
            for a, b in zip(pts, pts[1:]): seg(body, a, b, R * SS)
    m = STAR * SS / 2
    for y in range(STAR * SS):
        for x in range(STAR * SS):
            dx, dy = abs(x + 0.5 - m) / m, abs(y + 0.5 - m) / m
            if dx ** 0.55 + dy ** 0.55 < 1.0: star_m[(y + 2 * SS) * W + x] = 1
    def cover(mask, X, Y, ox=0, oy=0):
        n = 0
        for j in range(SS):
            for i in range(SS):
                x, y = X * SS + i - ox, Y * SS + j - oy
                if 0 <= x < W and 0 <= y < H: n += mask[y * W + x]
        return n / (SS * SS)
    p = Pic(w, h)
    for Y in range(h):
        for X in range(w):
            st = cover(star_m, X, Y)
            if st >= 0.5:                                # the star: its colours, from top left to bottom right
                t = (X + Y - 2) / (2 * STAR)
                p.put(X, Y, f'star{max(0, min(4, int(t * 5)))}')
                continue
            b = cover(body, X, Y)
            if b >= 0.6: p.put(X, Y, 'desklight'); continue
            sh = max(cover(body, X, Y, 2 * SS, 2 * SS), cover(star_m, X, Y, 3 * SS, 3 * SS))
            if b >= 0.2: p.put(X, Y, 'deskglow')
            elif sh >= 0.5: p.put(X, Y, 'deskshadow')
            elif sh >= 0.15: p.put(X, Y, 'desksel')
    return p

PICTURES = [('pointer', pointer()), ('back', back_button()), ('backdown', back_button(True)), ('busy', busy()), ('close', button('red', 'reddark')),
            ('closedown', button('reddark', 'reddark')), ('closeoff', button('grey', 'greydark')),
            ('zoom', button('green', 'greendark')), ('zoomdown', button('greendark', 'greendark')),
            ('zoomoff', button('grey', 'greydark')), ('check', check()), ('checkwhite', check('snow')),
            ('star', star(14)), ('bigstar', star(48)),
            ('min', button('yellow', 'yellowdark')), ('mindown', button('yellowdark', 'yellowdark')),
            ('minoff', button('grey', 'greydark')),
            ('backoff', back_button(off=True)), ('fwd', back_button(fwd=True)),
            ('fwddown', back_button(True, fwd=True)), ('fwdoff', back_button(fwd=True, off=True)),
            ('logo', logo()), ('floppy', icon_floppy()), ('cd', icon_cd())]

# ── Icons and pointers of a look's own (system/themes/<set>.icons, <set>.pointer) ─────────────
# A look may name a set (icons bench, pointer bench): the same eleven icons and the pointer, drawn again in the
# look's manner. They are drawn in colours that stay as they are whatever the look: white, black, and the cube's.
def box(p, x, y, w, h, fill, edge='black'):
    p.rect(x, y, w, h, edge); p.rect(x + 1, y + 1, w - 2, h - 2, fill)

def shade(p, x, y, w, h, c='black'):
    """Every other pixel: grey, where there is only black and white."""
    for j in range(y, y + h):
        for i in range(x, x + w):
            if (i + j) & 1: p.put(i, j, c)

# Bench: four colours, thick black lines, flat and wide, as a home computer's desk of the middle of the eighties
B_ORANGE, B_BLUE = 'cube530', 'cube023'
def bench_page():
    p = Pic(32, 32)
    p.poly([(5, 2), (21, 2), (27, 8), (27, 30), (5, 30)], 'black')
    p.poly([(7, 4), (20, 4), (25, 9), (25, 28), (7, 28)], 'snow')
    p.rect(19, 4, 2, 6, 'black'); p.rect(19, 8, 7, 2, 'black')
    return p

def bench_doc(kind):
    p = bench_page()
    if kind == 'bas':
        p.rect(9, 19, 14, 7, B_ORANGE); tiny(p, 'BAS', 11, 20, 'black')
        for y in (9, 13): p.rect(9, y, 9, 2, 'black')
    elif kind == 'src':
        p.rect(9, 19, 14, 7, B_BLUE); tiny(p, 'ASM', 11, 20, 'snow')
        for y, w in ((9, 6), (13, 10)): p.rect(9, y, w, 2, 'black')
    elif kind == 'text':
        for y, w in ((9, 8), (13, 14), (17, 11), (21, 14), (25, 7)): p.rect(9, y, w, 2, 'black')
    elif kind == 'pic':
        box(p, 9, 12, 14, 14, B_BLUE)
        p.rect(17, 14, 4, 4, B_ORANGE)
        p.poly([(10, 25), (10, 21), (14, 18), (18, 22), (22, 20), (22, 25)], 'snow')
    elif kind == 'music':
        p.rect(11, 21, 5, 4, 'black'); p.rect(18, 19, 5, 4, 'black')
        p.rect(14, 11, 2, 11, 'black'); p.rect(21, 9, 2, 11, 'black'); p.rect(14, 9, 9, 3, B_ORANGE)
    return p

def bench_drive():
    """A disk: its label up, its shutter down."""
    p = Pic(32, 32)
    p.poly([(3, 3), (25, 3), (29, 7), (29, 29), (3, 29)], 'black')
    p.poly([(5, 5), (24, 5), (27, 8), (27, 27), (5, 27)], B_BLUE)
    box(p, 8, 5, 16, 10, 'snow')
    for y in (8, 11): p.rect(10, y, 12, 1, 'black')
    box(p, 10, 19, 12, 9, 'snow'); p.rect(17, 21, 3, 5, 'black')
    return p

def bench_folder():
    """A drawer: a box with a handle."""
    p = Pic(32, 32)
    box(p, 2, 8, 28, 18, 'snow'); p.rect(3, 9, 26, 1, 'black')
    box(p, 4, 12, 24, 12, B_ORANGE)
    box(p, 11, 15, 10, 5, 'snow'); p.rect(13, 17, 6, 1, 'black')
    return p

def bench_app():
    """A window with a bar, and a hand's tool in it: a diamond."""
    p = Pic(32, 32)
    box(p, 3, 4, 26, 24, 'snow'); p.rect(3, 9, 26, 2, 'black')
    p.rect(5, 6, 14, 2, B_ORANGE); box(p, 23, 5, 4, 4, 'snow')
    p.poly([(16, 13), (22, 19), (16, 25), (10, 19)], 'black')
    p.poly([(16, 16), (19, 19), (16, 22), (13, 19)], B_ORANGE)
    return p

def bench_trash(full):
    p = Pic(32, 32)
    p.poly([(6, 10), (26, 10), (24, 30), (8, 30)], 'black')
    p.poly([(8, 12), (24, 12), (22, 28), (10, 28)], 'snow')
    for x in (12, 16, 20): p.rect(x - 1, 14, 2, 12, 'black')
    if full:
        p.poly([(7, 9), (13, 1), (20, 6), (15, 10)], 'black'); p.poly([(10, 8), (13, 4), (17, 7), (14, 9)], 'snow')
        p.poly([(15, 9), (22, 2), (27, 7), (22, 10)], 'black'); p.poly([(18, 8), (22, 5), (24, 7), (21, 9)], B_ORANGE)
    else:
        box(p, 12, 3, 8, 4, B_ORANGE)
    box(p, 4, 6, 24, 5, B_ORANGE)
    return p

BENCH_ARROW = ['XX', 'XoXX', 'XoooXX', 'XoooooXX', 'XoooooooXX', 'XoooooooooXX', 'XoooooooooXX', 'XoooooooXX', 'XooooooX',
               'XooXXoooX', 'XoX.XoooX', 'XX...XoooX', '.....XoooX', '......XoooX', '......XoooX', '.......XXX']
def bench_pointer():
    p = Pic(12, 19)
    for y, r in enumerate(BENCH_ARROW):
        for x, c in enumerate(r):
            if c == 'X': p.put(x, y, 'black')
            elif c == 'o': p.put(x, y, B_ORANGE)
    return p

# Sixteen: black lines on white and nothing else, grey where every other pixel is black
def six_page():
    p = Pic(32, 32)
    p.poly([(6, 1), (20, 1), (26, 7), (26, 31), (6, 31)], 'black')
    p.poly([(7, 2), (20, 2), (25, 7), (25, 30), (7, 30)], 'snow')
    p.line(20, 1, 20, 7, 'black'); p.line(20, 7, 26, 7, 'black')
    return p

def six_doc(kind):
    p = six_page()
    if kind == 'bas':
        p.rect(9, 19, 15, 8, 'black'); tiny(p, 'BAS', 11, 21, 'snow')
        for y in (10, 13, 16): p.line(9, y, 22, y, 'black')
    elif kind == 'src':
        box(p, 9, 19, 15, 8, 'snow'); tiny(p, 'ASM', 11, 21, 'black')
        for y, w in ((10, 9), (13, 13), (16, 7)): p.line(9, y, 9 + w, y, 'black')
    elif kind == 'text':
        for y, w in ((10, 13), (13, 15), (16, 11), (19, 15), (22, 12), (25, 9)): p.line(9, y, 9 + w, y, 'black')
    elif kind == 'pic':
        box(p, 9, 11, 15, 15, 'snow')
        p.disc(19.5, 15.5, 2.2, 'black')
        p.poly([(10, 25), (10, 21), (14, 17), (19, 22), (23, 19), (23, 25)], 'black')
        shade(p, 10, 12, 13, 5, 'black'); p.disc(19.5, 15.5, 2.2, 'black')
    elif kind == 'music':
        p.disc(12.5, 23.5, 2.6, 'black'); p.disc(20.5, 21.5, 2.6, 'black')
        p.rect(14, 11, 1, 13, 'black'); p.rect(22, 9, 1, 13, 'black')
        p.poly([(14, 11), (23, 9), (23, 12), (14, 14)], 'black')
    return p

def six_drive():
    """A disk drive: a flat box with a slot and a lamp."""
    p = Pic(32, 32)
    box(p, 2, 9, 28, 15, 'snow')
    p.rect(2, 12, 28, 1, 'black')
    shade(p, 3, 10, 26, 2)
    p.rect(6, 17, 16, 2, 'black'); p.rect(12, 19, 4, 1, 'black')
    box(p, 24, 16, 3, 3, 'snow')
    p.rect(4, 24, 3, 2, 'black'); p.rect(25, 24, 3, 2, 'black')
    return p

def six_folder():
    p = Pic(32, 32)
    p.poly([(2, 6), (12, 6), (15, 9), (30, 9), (30, 28), (2, 28)], 'black')
    p.poly([(3, 7), (12, 7), (14, 10), (29, 10), (29, 27), (3, 27)], 'snow')
    p.line(3, 12, 29, 12, 'black')
    shade(p, 3, 10, 26, 2)
    return p

def six_app():
    """A window: its bar grey, a box in its corner, and lines in it."""
    p = Pic(32, 32)
    box(p, 3, 4, 26, 24, 'snow'); p.rect(3, 9, 26, 1, 'black')
    shade(p, 9, 5, 19, 4); box(p, 3, 4, 6, 6, 'snow'); p.rect(5, 6, 2, 2, 'black')
    p.poly([(16, 13), (22, 19), (16, 25), (10, 19)], 'black'); p.poly([(16, 15), (20, 19), (16, 23), (12, 19)], 'snow')
    return p

def six_trash(full):
    p = Pic(32, 32)
    p.poly([(7, 11), (25, 11), (23, 31), (9, 31)], 'black')
    p.poly([(8, 12), (24, 12), (22, 30), (10, 30)], 'snow')
    for x in (12, 16, 20): p.line(x, 14, x - (x - 16) / 8, 28, 'black')
    if full:
        p.poly([(8, 9), (14, 2), (19, 7), (13, 10)], 'snow'); p.line(8, 9, 14, 2, 'black'); p.line(14, 2, 19, 7, 'black')
        p.poly([(15, 9), (23, 1), (27, 6), (21, 10)], 'snow'); p.line(15, 9, 23, 1, 'black'); p.line(23, 1, 27, 6, 'black')
        shade(p, 17, 4, 7, 5)
    else:
        box(p, 13, 4, 6, 4, 'snow')
    box(p, 5, 7, 22, 5, 'snow')
    return p

def six_pointer():
    """The arrow black, a white line round it."""
    p = Pic(12, 19)
    for y, r in enumerate(ARROW):
        for x, c in enumerate(r):
            if c == 'X': p.put(x, y, 'snow')
            elif c == 'o': p.put(x, y, 'black')
    return p

def small_lines(pic):
    """An icon at half its size where a thin line is its edge: a 2 × 2 block with a black pixel of the edge in it
    (one beside what is see-through) is black, so that the line stays all the way round."""
    p = small(pic)
    def edge(x, y):
        return pic.p[y][x] == NAME['black'] and any(pic.get(x + dx, y + dy) == 0 for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))
    for y in range(16):
        for x in range(16):
            if any(edge(2 * x + i, 2 * y + j) for j in (0, 1) for i in (0, 1)): p.p[y][x] = NAME['black']
    return p

def icon_set(drive, folder, app, doc, trash):
    return [drive(), folder(), app()] + [doc(k) for k in ('bas', 'src', 'text', 'pic', 'music', 'file')] + [trash(False), trash(True)]
ICON_SETS = [('bench', icon_set(bench_drive, bench_folder, bench_app, bench_doc, bench_trash), bench_pointer(), small),
             ('sixteen', icon_set(six_drive, six_folder, six_app, six_doc, six_trash), six_pointer(), small_lines)]
assert all(len(pics) == len(ICONS) for _, pics, _, _ in ICON_SETS)

# ── Writing it out ───────────────────────────────────────────────────────────────
def u32(v): return struct.pack('>I', v & 0xFFFFFFFF)
# dither.bin: for each of the 16 places of a 4 × 4 Bayer matrix and each value 0–255, the cube's
# part for red (with 76 added), green and blue: a picture's pixel is the sum of the three
BAYER = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
def level(v, levels, b): return min(levels - 1, int(v * (levels - 1) / 255 + (b + 0.5) / 16))
open('dither.bin', 'wb').write(bytes(CUBE + level(v, 6, BAYER[k]) * 30 for k in range(16) for v in range(256))
                               + bytes(level(v, 6, BAYER[k]) * 5 for k in range(16) for v in range(256))
                               + bytes(level(v, 5, BAYER[k]) for k in range(16) for v in range(256)))
open('palette.bin', 'wb').write(b''.join(u32(0xFF000000 | r << 16 | g << 8 | b) for r, g, b in PAL))
FONT_ROWS = (len(widths) + 1) & ~1
# the ROM draws NovaOS's text, and programs' and apps' (rom/gui.s): the font is there
import os
open(os.path.join('..', '..', 'rom', 'uifont.bin'), 'wb').write(
    bytes(widths) + bytes(FONT_ROWS - len(widths)) + bytes(rows))
open(os.path.join('apps', 'player_icon.bin'), 'wb').write(icon_player().flat())
open(os.path.join('apps', 'editor_icon.bin'), 'wb').write(icon_editor().flat())
open(os.path.join('apps', 'designer_icon.bin'), 'wb').write(icon_designer().flat())
open(os.path.join('apps', 'calculator_icon.bin'), 'wb').write(icon_calculator().flat())
open(os.path.join('apps', 'terminal_icon.bin'), 'wb').write(icon_terminal().flat())
open(os.path.join('apps', 'paint_icon.bin'), 'wb').write(icon_paint().flat())
open(os.path.join('apps', 'monitor_icon.bin'), 'wb').write(icon_monitor().flat())
open(os.path.join('apps', 'find_icon.bin'), 'wb').write(icon_find().flat())
open(os.path.join('apps', 'mixer_icon.bin'), 'wb').write(icon_mixer().flat())
open(os.path.join('apps', 'controllers_icon.bin'), 'wb').write(icon_controllers().flat())
open(os.path.join('apps', 'help_icon.bin'), 'wb').write(icon_help().flat())
open(os.path.join('apps', 'browser_icon.bin'), 'wb').write(icon_browser().flat())
open(os.path.join('apps', 'irc_icon.bin'), 'wb').write(icon_irc().flat())
open(os.path.join('apps', 'term_icon.bin'), 'wb').write(icon_term().flat())
open(os.path.join('apps', 'texttv_icon.bin'), 'wb').write(icon_texttv().flat())
open(os.path.join('apps', 'archives_icon.bin'), 'wb').write(icon_archives().flat())
open(os.path.join('apps', 'deepfield_icon.bin'), 'wb').write(icon_deepfield().flat())
open(os.path.join('apps', 'stardust_icon.bin'), 'wb').write(icon_stardust().flat())
open(os.path.join('apps', 'pulsar_icon.bin'), 'wb').write(icon_pulsar().flat())
open(os.path.join('apps', 'comettrail_icon.bin'), 'wb').write(icon_comettrail().flat())
open(os.path.join('apps', 'constellations_icon.bin'), 'wb').write(icon_constellations().flat())
open(os.path.join('apps', 'mapedit_icon.bin'), 'wb').write(icon_mapedit().flat())
open(os.path.join('apps', 'constellations_cards.bin'), 'wb').write(b''.join(c.flat() for c in constellation_cards()))
open(os.path.join('apps', 'todo_icon.bin'), 'wb').write(icon_todo().flat())
open(os.path.join('apps', 'calendar_icon.bin'), 'wb').write(icon_calendar().flat())
open(os.path.join('apps', 'printer_icon.bin'), 'wb').write(icon_printer().flat())
open(os.path.join('apps', 'sfx_icon.bin'), 'wb').write(icon_sfx().flat())
open(os.path.join('apps', 'fonts_icon.bin'), 'wb').write(icon_fonts().flat())
open(os.path.join('apps', 'tracker_icon.bin'), 'wb').write(icon_tracker().flat())
open(os.path.join('apps', 'paint_tools.bin'), 'wb').write(b''.join(t.flat() for t in paint_tools()))
open('icons.bin', 'wb').write(b''.join(pic.flat() for _, pic in ICONS) + b''.join(small(pic).flat() for _, pic in ICONS))
for name, pics, arrow, half in ICON_SETS:
    open(os.path.join('themes', name + '.icons'), 'wb').write(b''.join(pic.flat() for pic in pics) + b''.join(half(pic).flat() for pic in pics))
    open(os.path.join('themes', name + '.pointer'), 'wb').write(arrow.flat())
blob, offsets = b'', {}
for name, pic in PICTURES:
    offsets[name] = (len(blob), pic.w, pic.h)
    blob += pic.flat() + bytes(-len(pic.flat()) % 4)
open('pictures.bin', 'wb').write(blob)
with open('assets.i', 'w') as f:
    f.write('; Made by make_assets.py\n\n')
    for name, _ in UI: f.write(f'C_{name.upper():<14} equ     {NAME[name]}\n')
    f.write('; (the colours that stay as they are, whatever the look: white, light grey, black)\n')
    f.write(f'C_SNOW          equ     {NAME["snow"]}             ; white\n')
    f.write(f'C_ONACCENT      equ     {NAME["snow"]}             ; text on the accent: white\n')
    f.write(f'C_DESKTEXT      equ     {NAME["desktext"]}             ; text on the desktop: white\n')
    f.write(f'C_SILVER        equ     {NAME["silver"]}              ; light grey, on ink\n')
    f.write(f'C_BLACK         equ     {NAME["black"]}              ; black\n')
    f.write(f'CUBE            equ     {CUBE}              ; pictures: 76 + r·30 + g·5 + b (r, g 0–5, b 0–4)\n')
    f.write(f'\nFONT_H          equ     {FONT_H}\n')
    f.write(f'DESK_TOP        equ     ${PAL[0][0]:02X}{PAL[0][1]:02X}{PAL[0][2]:02X}\n')
    for i, (name, _) in enumerate(ICONS): f.write(f'I_{name.upper():<14} equ     {i}\n')
    f.write(f'ICONS           equ     {len(ICONS)}\nSMALL_ICONS     equ     {len(ICONS) * 1024}           ; the 16 × 16 ones, after the others\n')
    for name, (off, w, h) in offsets.items():
        u = name.upper()
        f.write(f'P_{u:<14} equ     {off}\nP_{u}_W{" " * max(1, 12 - len(u))} equ     {w}\nP_{u}_H{" " * max(1, 12 - len(u))} equ     {h}\n')
print(f'{len(ICONS)} icons, {len(PICTURES)} pictures, colours up to {_next[0] - 1}')

if len(sys.argv) > 1:
    import os
    def png(name, pic, scale, back=(200, 200, 210)):
        rows_ = []
        for y in range(pic.h * scale):
            rows_.append([PAL[v] if (v := pic.p[y // scale][x // scale]) else back for x in range(pic.w * scale)])
        raw = b''.join(b'\0' + bytes(c for px in r for c in px) for r in rows_)
        def chunk(t, d): return struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d))
        open(os.path.join(sys.argv[1], name), 'wb').write(b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', len(rows_[0]), len(rows_), 8, 2, 0, 0, 0))
                                                           + chunk(b'IDAT', zlib.compress(raw, 9)) + chunk(b'IEND', b''))
    sheet = Pic(max(40 * len(ICONS), sum(pic.w + 6 for _, pic in PICTURES)), 140)
    for i, (_, pic) in enumerate(ICONS):
        sp = small(pic)
        for y in range(16):
            for x in range(16): sheet.p[118 + y][i * 40 + x] = sp.p[y][x]
    for i, (_, pic) in enumerate(ICONS):
        for y in range(32):
            for x in range(32): sheet.p[y][i * 40 + x] = pic.p[y][x]
    x = 0
    for _, pic in PICTURES:
        for y in range(pic.h):
            for i in range(pic.w): sheet.p[40 + y][x + i] = pic.p[y][i]
        x += pic.w + 6
    text = "NovaOS 0.1 - Nova HD  Räksmörgås ÅÄÖ é ü  The quick brown fox jumps over the lazy dog! 0123456789"
    tx = 0
    for ch in text:
        k = ord(ch) - 32 if ord(ch) < 127 else 95 + [c for c, _ in EXTRA].index(ch)
        for y in range(FONT_H):
            bits = rows[k * FONT_H + y]
            for i in range(8):
                if bits & (0x80 >> i) and tx + i < sheet.w: sheet.p[100 + y][tx + i] = NAME['text']
        tx += widths[k] + 1
    png('novaos_assets.png', sheet, 3)
    sets = Pic(40 * len(ICONS) + 20, 60 * len(ICON_SETS))
    for k, (_, pics, arrow, half) in enumerate(ICON_SETS):
        for i, pic in enumerate(pics):
            sp = half(pic)
            for y in range(32):
                for x in range(32): sets.p[k * 60 + y][i * 40 + x] = pic.p[y][x]
            for y in range(16):
                for x in range(16): sets.p[k * 60 + 36 + y][i * 40 + x] = sp.p[y][x]
        for y in range(arrow.h):
            for x in range(arrow.w): sets.p[k * 60 + y][40 * len(ICONS) + x] = arrow.p[y][x]
    png('novaos_icon_sets.png', sets, 4, back=(10, 86, 168))
    png('novaos_icon_sets_grey.png', sets, 4)
