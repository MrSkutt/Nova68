# Draws the game template's pictures (New Basic Game, New Assembler Game) as PNG files in
# HD/system/templates/Game: a ship, a star, a rock and an explosion, 16 × 16 each, their frames side
# by side (the names say how: ship_W16_H16_B2.png is two frames of 16 × 16). Run once; then
#   nova68-convert <name>.png <name>.n68i --format 8 --first <n> --frame 16x16
# makes the assembler's (make_game_graphics.sh does both).
import os, math, struct, zlib
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', '..', '..', 'HD', 'system', 'templates', 'Game'))

def png(path, w, h, px):
    raw = b''.join(b'\0' + bytes(v for x in range(w) for v in px[y * w + x]) for y in range(h))
    def chunk(t, d): return struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d) & 0xffffffff)
    open(path, 'wb').write(b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, 6, 0, 0, 0))
                          + chunk(b'IDAT', zlib.compress(raw, 9)) + chunk(b'IEND', b''))

CLEAR = (0, 0, 0, 0)
def c(hexcode):
    v = int(hexcode, 16)
    return (v >> 16, (v >> 8) & 255, v & 255, 255)

def sheet(name, frames, art):
    """art(frame) → 16 strings of 16 characters, each a colour of the picture's own (' ' see-through)."""
    w, h = 16 * frames, 16
    px = [CLEAR] * (w * h)
    for f in range(frames):
        rows, colours = art(f)
        assert len(rows) == 16, (name, f, len(rows))
        for y, row in enumerate(rows):
            assert len(row) == 16, (name, f, y, row)
            for x, ch in enumerate(row):
                if ch != ' ': px[y * w + f * 16 + x] = colours[ch]
    png(f'{name}_W16_H16_B{frames}.png', w, h, px)

# ── The ship: pointing up, its flame flickering (two frames) ─────────────────────
SHIP = {'w': c('F4F6FF'), 'l': c('C4CBE0'), 'g': c('8A93B0'), 'd': c('4C5572'),
        'c': c('5FE3FF'), 'C': c('1E9BD0'), 'r': c('FF5A5A'), 'R': c('B02A3A'),
        'y': c('FFF2A0'), 'o': c('FFA733'), 'e': c('E8532A')}
def ship(f):
    body = [
        "       ww       ",
        "      wwll      ",
        "      wccl      ",
        "     wwcCll     ",
        "     wlcClg     ",
        "     wlllgg     ",
        "  r  wlllgg  r  ",
        "  r wwllllgg r  ",
        " rRwwllllllggRr ",
        " rRwllllllllgRr ",
        " RRwlggddgglgRR ",
        " RR dggddggd RR ",
        "  R  d    d  R  ",
    ]
    flame = [["     y yy y     ", "      oyyo      ", "       ee       "],
             ["      yyyy      ", "      oyyo      ", "      oeeo      "]][f]
    return body + flame, SHIP
sheet('ship', 2, ship)

# ── The star: golden, its sparkle turning (four frames) ──────────────────────────
STAR = {'w': c('FFFFFF'), 'y': c('FFF27A'), 'Y': c('FFD23F'), 'o': c('F5A623'), 'O': c('C27411'), 's': c('FFF8D0')}
def star(f):
    base = [
        "                ",
        "       Y        ",
        "       yY       ",
        "      YyyY      ",
        "      yyyy      ",
        " YYYYyywyyyYYY  ",
        "  oYyyywwyyyO   ",
        "   oYyyyyyyO    ",
        "    oYyyyyO     ",
        "    oYyyyyO     ",
        "   oYyyOoyyO    ",
        "   oYyO  oyO    ",
        "  oYO      oO   ",
        "  OO        O   ",
        "                ",
        "                ",
    ]
    rows = [list(r) for r in base]
    sparkle = [(1, 1), (13, 2), (14, 12), (1, 13)][f]   # a glint at a corner, going round
    x, y = sparkle
    for dx, dy in ((0, 0), (1, 0), (-1, 0), (0, 1), (0, -1)):
        if 0 <= x + dx < 16 and 0 <= y + dy < 16 and rows[y + dy][x + dx] == ' ':
            rows[y + dy][x + dx] = 'w' if (dx, dy) == (0, 0) else 's'
    return [''.join(r) for r in rows], STAR
sheet('star', 4, star)

# ── The rock: rough, with craters (one frame: it is turned as it falls) ─────────
ROCK = {'h': c('C9B8A3'), 'l': c('A08A74'), 'm': c('7A6552'), 'd': c('54443A'), 'k': c('3A2E28')}
def rock(f):
    return [
        "                ",
        "     lllhh      ",
        "   llhhhhhlm    ",
        "  lhhhlmmhhlm   ",
        "  lhhlmddmhlmm  ",
        " lhhhlmddmhlmmd ",
        " lhhhhlmmhllmmd ",
        " llhhhhhhllmmdd ",
        " lmhhllhhlmmmdd ",
        " lmhlmmlhlmmddd ",
        "  mhlmdmllmmddk ",
        "  mmllmmlmmdddk ",
        "   mmmmmmmddkk  ",
        "    ddmmddkkk   ",
        "      dddkk     ",
        "                ",
    ], ROCK
sheet('rock', 1, rock)

# ── The explosion: a flash, a fireball, smoke and sparks (four frames) ──────────
BOOM = {'w': c('FFFFFF'), 'y': c('FFF27A'), 'o': c('FFA733'), 'r': c('E8532A'), 'R': c('9E2A1E'),
        's': c('6E6A78'), 'S': c('45424E')}
def boom(f):
    if f == 0:
        rows = [
            "                ", "                ", "                ", "                ",
            "       y        ", "      yww y     ", "    y wwwwy     ", "     wwwwww     ",
            "     wwwwwwy    ", "    ywwwwww     ", "      wwwy      ", "     y  y       ",
            "                ", "                ", "                ", "                "]
    else:
        rows = [[' '] * 16 for _ in range(16)]
        radius = [0, 4.5, 6.5, 7.5][f]
        for y in range(16):
            for x in range(16):
                d = math.hypot(x - 7.5, y - 7.5)
                n = (x * 7 + y * 13 + f * 5) % 5          # a little roughness
                if d > radius + (n - 2) * 0.35: continue
                inner = d / radius
                if f == 1: ch = 'w' if inner < 0.35 else 'y' if inner < 0.6 else 'o' if inner < 0.85 else 'r'
                elif f == 2: ch = 'y' if inner < 0.3 else 'o' if inner < 0.55 else 'r' if inner < 0.8 else 'R'
                else: ch = ' ' if inner < 0.55 or n == 0 else 's' if inner < 0.8 else 'S'
                rows[y][x] = ch
        if f == 3:
            for x, y in ((1, 2), (14, 1), (15, 13), (2, 14), (8, 0), (0, 8)): rows[y][x] = 'o'
        rows = [''.join(r) for r in rows]
    return rows, BOOM
sheet('boom', 4, boom)
print('drew', sorted(n for n in os.listdir('.') if n.endswith('.png')))
