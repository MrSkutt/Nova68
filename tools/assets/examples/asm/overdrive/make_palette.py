# Writes calm.i and tube.i:  python3 tools/assets/examples/asm/overdrive/make_palette.py
#
# calm.i, the rotozoomer's colours: a closed loop of 256 calm, muted colours that
# the texture's colours 128–255 run along (the plasma keeps the rainbow), and calm_font,
# the colours of the letters in the texture.
#   python3 tools/assets/examples/asm/overdrive/make_palette.py
import os; os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', '..', '..', '..', 'HD', 'examples', 'asm', 'overdrive'))  # writes beside its data, in HD/examples/asm/overdrive
import math

# deep navy, teal, sage, warm sand, dusty rose, muted plum: and round again
KEYS = [(26, 38, 58), (40, 88, 102), (104, 146, 134), (214, 196, 160), (196, 128, 116), (102, 78, 118)]

def colour(t):
    """t in 0–1 round the loop, eased between the key colours."""
    k = t * len(KEYS)
    i = int(k) % len(KEYS)
    f = k - int(k)
    f = (1 - math.cos(f * math.pi)) / 2
    a, b = KEYS[i], KEYS[(i + 1) % len(KEYS)]
    return tuple(round(a[c] + (b[c] - a[c]) * f) for c in range(3))

lines = ['; Made by make_palette.py: the rotozoomer\'s calm colours, a loop of 256', 'calm:']
values = ['$FF%02X%02X%02X' % colour(i / 256) for i in range(256)]
for i in range(0, 256, 8):
    lines.append('        dc.l    ' + ','.join(values[i:i + 8]))
# The letters in the texture: an ivory face (the font's colour 7) in a bevel from sand to
# a deep plum (its colours 1–6, light to dark)
FONT = [(240, 226, 200), (214, 190, 154), (182, 150, 118), (142, 108, 92), (104, 74, 82), (70, 48, 64), (248, 238, 216)]
lines.append('\ncalm_font:')
lines.append('        dc.l    ' + ','.join('$FF%02X%02X%02X' % c for c in FONT))
open('calm.i', 'w').write('\n'.join(lines) + '\n')
print('calm.i written')

# ── tube.i: the raster tube of the fifth part ────────────────────────────────────
# A tube across the screen, lines TOP to TOP + LINES − 1 of the 640 × 360 picture. For each
# of its lines: how far round the tube it is (the arc from the front, in pixels: the line
# of the scroller's band it shows), the tube's colour there and the letters' colours, lit
# from above and in front. And the colour of every line of the screen around it.
TOP, LINES = 90, 180
R = LINES / 2
LIGHT = (0.0, -0.55, 1.0)
ln = math.sqrt(sum(c * c for c in LIGHT))
LIGHT = tuple(c / ln for c in LIGHT)
STEEL = (58, 104, 124)
arcs, tube, letters = [], [], []
for line in range(LINES):
    s = (line + 0.5 - R) / R
    theta = math.asin(s)
    arcs.append(round(theta * R))
    n = (0.0, s, math.cos(theta))
    d = max(0.0, sum(a * b for a, b in zip(n, LIGHT)))
    spec = d ** 40
    def lit(c, ambient, shine):
        return tuple(min(255, round(c[i] * (ambient + (1 - ambient) * d) + 255 * spec * shine)) for i in range(3))
    tube.append(lit(STEEL, 0.14, 0.75))
    letters.append([lit(c, 0.22, 0.45) for c in FONT])
background = []
for y in range(360):
    t = y / 359
    background.append(tuple(round(a + (b - a) * t) for a, b in zip((12, 18, 32), (44, 30, 54))))
hexc = lambda c: '$FF%02X%02X%02X' % c
out = ["; Made by make_palette.py: the raster tube of the fifth part",
       f"TUBE_TOP        equ     {TOP}", f"TUBE_LINES      equ     {LINES}", "", "tube_arc:"]
for i in range(0, LINES, 16): out.append('        dc.w    ' + ','.join(str(a) for a in arcs[i:i + 16]))
out.append('tube_shade:')
for i in range(0, LINES, 8): out.append('        dc.l    ' + ','.join(hexc(c) for c in tube[i:i + 8]))
out.append('tube_font:                      ; seven colours a line: the font\'s 17–23')
for row in letters: out.append('        dc.l    ' + ','.join(hexc(c) for c in row))
out.append('tube_bg:')
for i in range(0, 360, 8): out.append('        dc.l    ' + ','.join(hexc(c) for c in background[i:i + 8]))
open('tube.i', 'w').write('\n'.join(out) + '\n')
print('tube.i written')
