# Writes calm.i, the rotozoomer's colours: a closed loop of 256 calm, muted colours that
# the texture's colours 128–255 run along (the plasma keeps the rainbow), and calm_font,
# the colours of the letters in the texture.
#   python3 make_palette.py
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
