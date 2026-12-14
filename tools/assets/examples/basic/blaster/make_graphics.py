# Draws Nova Blaster's pictures as PNG files (run once; the compiler reads the PNGs).
import os; os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', '..', '..', '..', 'HD', 'examples', 'basic', 'blaster'))  # writes beside its data, in HD/examples/basic/blaster
import math, random, struct, zlib
random.seed(1987)

def png(path, w, h, px):
    raw = b''.join(b'\0' + bytes(v for x in range(w) for v in px[y * w + x]) for y in range(h))
    def chunk(t, d): return struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d) & 0xffffffff)
    open(path, 'wb').write(b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, 6, 0, 0, 0))
                          + chunk(b'IDAT', zlib.compress(raw, 9)) + chunk(b'IEND', b''))

CLEAR = (0, 0, 0, 0)
def c(r, g, b): return (max(0, min(255, int(r))), max(0, min(255, int(g))), max(0, min(255, int(b))), 255)

def sheet(fw, fh, frames, draw):
    px = [CLEAR] * (fw * frames * fh)
    for f in range(frames):
        def put(x, y, col):
            x, y = int(x), int(y)
            if 0 <= x < fw and 0 <= y < fh: px[y * fw * frames + f * fw + x] = col
        draw(f, put)
    return fw * frames, fh, px

# The ship: 32 × 16, facing right, two frames of the engine's flame
def ship(f, put):
    for y in range(16):
        for x in range(32):
            dy = abs(y - 7.5)
            hull = x >= 6 and dy < (1.5 + (x - 6) * 0.0) + (7 - (x - 6) * 0.22 if x > 14 else 6.5)
            if x >= 6 and dy <= max(0.5, 6.5 - max(0, x - 12) * 0.33) and x < 31:
                shade = 1 - dy / 8
                put(x, y, c(120 + 110 * shade, 130 + 110 * shade, 160 + 90 * shade))
    for x in range(14, 24):                        # the cockpit
        for y in range(5, 8):
            if (x - 19) ** 2 / 25 + (y - 6.5) ** 2 / 2.5 < 1: put(x, y, c(40, 200, 255))
    for x in range(8, 20): put(x, 11, c(220, 60, 60))   # a red stripe
    for y in range(2, 14):                          # the wings
        if abs(y - 7.5) > 3.5: put(9, y, c(90, 100, 140)); put(10, y, c(110, 120, 160))
    flame = [(255, 240, 120), (255, 160, 40), (230, 60, 20)]
    length = 6 if f == 0 else 4
    for x in range(length):
        for y in range(6, 10):
            if abs(y - 7.5) <= 2 - x * 0.3: put(5 - x, y, c(*flame[min(2, x // 2)]))
png('ship_W32_H16_B2.png', *sheet(32, 16, 2, ship))

# The laser shot: 16 × 4
def shot(f, put):
    for x in range(16):
        for y in range(4):
            k = 1 - abs(y - 1.5) / 2
            put(x, y, c(120 + 135 * k, 230 + 25 * k, 255) if x > 2 else c(60, 160, 255))
png('shot_W16_H4_B1.png', *sheet(16, 4, 1, shot))

# The saucer: 24 × 24, four frames of turning lights
def saucer(f, put):
    for y in range(24):
        for x in range(24):
            dx, dy = (x - 11.5) / 11.5, (y - 13) / 5
            if dx * dx + dy * dy < 1:
                put(x, y, c(150 - 60 * dy, 160 - 60 * dy, 175 - 50 * dy))
            if (x - 11.5) ** 2 / 36 + (y - 8.5) ** 2 / 20 < 1 and y < 12:
                put(x, y, c(120, 255, 140) if y > 5 else c(200, 255, 210))
    for i in range(6):
        lx = 3 + i * 3.6
        on = (i + f) % 4 == 0
        put(lx, 14, c(255, 230, 60) if on else c(120, 80, 30)); put(lx + 1, 14, c(255, 230, 60) if on else c(120, 80, 30))
png('saucer_W24_H24_B4.png', *sheet(24, 24, 4, saucer))

# The drone: 24 × 16, facing left, with a blinking eye
def drone(f, put):
    for y in range(16):
        for x in range(24):
            dy = abs(y - 7.5)
            if x > 2 and dy < 1 + (x - 2) * 0.32 and x < 22:
                put(x, y, c(170 - 8 * dy, 60 + 4 * x, 50))
            if 16 <= x <= 22 and (dy > 4.5 and dy < 7.5): put(x, y, c(120, 40, 40))
    for x in range(4, 9):
        for y in range(6, 10):
            if (x - 6) ** 2 + (y - 7.5) ** 2 < 4: put(x, y, c(255, 255, 120) if f == 0 else c(255, 120, 40))
png('drone_W24_H16_B2.png', *sheet(24, 16, 2, drone))

# The enemies' bomb: 8 × 8, pulsing
def bomb(f, put):
    for y in range(8):
        for x in range(8):
            d = math.hypot(x - 3.5, y - 3.5)
            if d < 3.6: put(x, y, c(255, 80 + 120 * (1 - d / 3.6) + 40 * f, 60 + 100 * (1 - d / 3.6)))
png('bomb_W8_H8_B2.png', *sheet(8, 8, 2, bomb))

# The explosion: 32 × 32, six frames
def boom(f, put):
    rnd = random.Random(f * 7)
    radius = 4 + f * 2.6
    for y in range(32):
        for x in range(32):
            d = math.hypot(x - 15.5, y - 15.5)
            n = rnd.random()
            if d < radius * (0.7 + 0.3 * n) and (f < 3 or n > f / 8):
                k = d / max(1, radius)
                heat = max(0, 1 - k - f * 0.12)
                put(x, y, c(255, 90 + 165 * heat, 30 + 180 * heat * heat) if heat > 0.05 else c(120, 70, 60))
png('boom_W32_H32_B6.png', *sheet(32, 32, 6, boom))

# The cave's tiles, 16 × 16: 0 rock, 1 rock with its edge on top, 2 with its edge below,
# 3 a metal plate, 4 a light
def tiles16(f, put):
    rnd = random.Random(f)
    for y in range(16):
        for x in range(16):
            n = rnd.random()
            rock = c(70 + 30 * n, 52 + 20 * n, 80 + 30 * n)
            if f == 0: put(x, y, rock)
            elif f == 1: put(x, y, c(150, 120, 200) if y < 2 else c(110, 90, 150) if y < 4 else rock)
            elif f == 2: put(x, y, c(150, 120, 200) if y > 13 else c(110, 90, 150) if y > 11 else rock)
            elif f == 3:
                edge = x in (0, 15) or y in (0, 15)
                rivet = (x, y) in ((2, 2), (13, 2), (2, 13), (13, 13))
                put(x, y, c(60, 70, 90) if edge else c(200, 210, 230) if rivet else c(110 + 10 * n, 125 + 10 * n, 150))
            else:
                d = math.hypot(x - 7.5, y - 7.5)
                put(x, y, c(255, 220, 120) if d < 3 else c(140, 130, 110) if d < 5 else rock)
png('cave_tiles.png', *sheet(16, 16, 5, tiles16))

# The far mountains, 32 × 32: 0 a slope up, 1 a top, 2 a slope down, 3 solid
def far(f, put):
    for y in range(32):
        for x in range(32):
            top = [32 - x, 2 + 3 * math.sin(x / 5), x, 0][f]
            if y >= top: put(x, y, c(36 + y, 30 + y * 0.6, 70 + y * 1.2))
png('far_tiles.png', *sheet(32, 32, 4, far))
print('pictures written')

# The title's letters from the demo's font (examples/asm/demo/font.png): "NOVA BLASTER",
# twelve frames of 32 × 25 that the title shows as sprites, waving
# (the demo's PNG reader, without running the rest of make_data.py)
_src = open('../../../../tools/assets/examples/asm/demo/make_data.py').read()
exec(_src[_src.index('def read_png'):_src.index('pal, px = read_png')])
pal, fpx = read_png('../../asm/demo/font.png')
cells = {chr(ord('A') + i): (i // 10, i % 10) for i in range(26)}
word = 'NOVA BLASTER'
logo = [CLEAR] * (32 * len(word) * 25)
for f, ch in enumerate(word):
    if ch not in cells: continue
    r, col = cells[ch]
    for y in range(25):
        for x in range(32):
            v = fpx[r * 25 + y][col * 32 + x]
            if v: logo[y * 32 * len(word) + f * 32 + x] = (*pal[v], 255)
png('logo_W32_H25_B12.png', 32 * len(word), 25, logo)
print('logo written')
