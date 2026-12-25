#!/usr/bin/env python3
"""Writes "Silver Box", a song for two TB-303s:  python3 tools/assets/examples/asm/music/make_silver_box.py

    silver_box.amostrk   the song: open it in the editor's tracker (Music → Tracker…)

A minor at 126 BPM, nine channels: a saw 303 with the line, a square one that answers it, a 909 in four channels (an 808 for
a while), and three voices for pads and stabs. All that a 303 does is in it: accents (X), slides (Z), and the cut-off and the
resonance turned the whole time (G, H). In the middle the drums go, and the 303 sings long notes that slide into each other.
"""
import os; os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', '..', '..', '..', 'HD', 'examples', 'asm', 'music'))  # writes beside its data, in HD/examples/asm/music
import json
import math

LIB = os.path.join('..', '..', '..', '..', 'src', 'Nova68.Editor', 'Assets', 'Instruments')
ROWS = 64                       # a pattern: four bars of sixteen sixteenths
CH = 9
SAW, SQUARE, KICK, SNARE, HATS, REST, P1, P2, P3 = range(CH)


def library(path, name, **changes):
    with open(os.path.join(LIB, path + '.amosinst'), encoding='utf-8') as f:
        inst = json.load(f)
    inst['Name'] = name
    inst.update(changes)
    return inst


INSTRUMENTS = [
    library('Bass/303 Style Saw', 'Silver Box', Volume=0.54, EchoSyncRows=3, EchoFeedback=34, EchoMix=14, Pan=-10),
    library('Bass/303 Style Square', 'Silver Box 2', Volume=0.38, EchoSyncRows=3, EchoFeedback=42, EchoMix=26, Pan=22),
    library('Kits/909 Style', '909 Style'),
    library('Kits/808 Style', '808 Style'),
    library('Pad/Stereo Pad', 'Haze', Volume=0.32, Attack=350, Release=900),
    library('Pluck/Saw Pluck', 'Stab', Volume=0.25, EchoSyncRows=3, EchoFeedback=48, EchoMix=36),
    # the same box, singing: it holds its notes, and slides slowly
    library('Bass/303 Style Square', 'Silver Voice', Volume=0.42, Decay=0, Sustain=100, Release=160, Cutoff=900, Resonance=62, FilterEnvDepth=900, FilterEnvDecay=900,
            Glide=130, Gate=0, Vibrato=9, VibratoRate=5, EchoSyncRows=6, EchoFeedback=46, EchoMix=36),
]
I_SAW, I_SQUARE, I_909, I_808, I_PAD, I_STAB, I_VOICE = range(1, 8)

NAMES = ['C-', 'C#', 'D-', 'D#', 'E-', 'F-', 'F#', 'G-', 'G#', 'A-', 'A#', 'B-']
MINOR = [0, 2, 3, 5, 7, 8, 10]
A1 = 33


def note(n): return NAMES[n % 12] + str(n // 12 - 1)
def degree(d): return A1 + 12 * (d // 7) + MINOR[d % 7]            # a step of A minor, 0 the A of the bass, 7 the one above


class Pattern:
    def __init__(self):
        self.cells = [[None] * CH for _ in range(ROWS)]

    def put(self, row, ch, n=None, inst=0, vol=None, *fx):
        if 0 <= row < ROWS: self.cells[row][ch] = (n, inst, vol, list(fx)[:2])

    def more(self, row, ch, fx):
        """An effect more in a cell, if there is room."""
        cell = self.cells[row][ch] or (None, 0, None, [])
        if len(cell[3]) < 2: self.cells[row][ch] = (*cell[:3], cell[3] + [fx])


def cell_text(cell):
    if cell is None: return '--- .. .. ...'
    n, inst, vol, fx = cell
    name = '===' if n == 'off' else '---' if n is None else note(n)
    return ' '.join([name, f'{inst:02X}' if inst else '..', f'{vol:02X}' if vol is not None else '..', *(fx or ['...'])])


# ── The lines: a step each, a degree of the scale (None: a rest), x an accent, z a slide into the next ──────────
R = None
THEME = [(0, 'x'), (0, ''), (7, 'z'), (0, ''), (R, ''), (0, 'x'), (2, 'z'), (9, ''), (0, ''), (R, ''), (7, 'x'), (6, 'z'), (4, ''), (0, ''), (-1, 'xz'), (7, '')]
TURN = THEME[:10] + [(7, 'xz'), (9, 'z'), (11, 'x'), (9, 'z'), (7, 'xz'), (4, 'x')]
LOW = [(0, 'x'), (R, ''), (0, ''), (0, ''), (R, ''), (0, 'x'), (R, ''), (2, 'z'), (0, ''), (R, ''), (0, ''), (R, ''), (4, 'xz'), (0, ''), (R, ''), (-1, 'z')]
RUN = [(0, 'xz'), (7, ''), (0, ''), (9, 'xz'), (7, ''), (0, ''), (6, 'xz'), (7, ''), (0, ''), (11, 'xz'), (9, 'z'), (7, ''), (0, 'x'), (6, 'z'), (7, 'xz'), (14, 'x')]
ANSWER = [(R, ''), (14, ''), (R, ''), (14, 'xz'), (16, ''), (R, ''), (13, 'z'), (14, ''), (R, ''), (11, 'x'), (R, ''), (7, 'z'), (14, 'z'), (9, 'x'), (R, ''), (13, '')]
TEASE = [(R, ''), (R, ''), (14, 'x'), (R, ''), (R, ''), (R, ''), (14, 'z'), (16, ''), (R, ''), (R, ''), (13, 'x'), (R, ''), (R, ''), (R, ''), (11, 'z'), (14, '')]
SPARK = [(14, 'x'), (R, ''), (16, 'z'), (18, ''), (R, ''), (14, ''), (R, ''), (13, 'xz'), (14, ''), (R, ''), (18, 'z'), (16, ''), (R, ''), (14, 'x'), (11, 'z'), (13, '')]


def box(p, ch, inst, bars, cut, ring=None, up=(0, 0, 0, 0)):
    """A 303's four bars (one repeated if it is given one), moved so many degrees each, its cut-off from cut[0] to cut[1] Hz over them, its resonance likewise in percent."""
    lines = bars if isinstance(bars[0], list) else [bars] * 4
    for row in range(ROWS):
        d, how = lines[row // 16][row % 16]
        fx = (['X00'] if 'x' in how else []) + (['Z00'] if 'z' in how else [])
        if d is not None: p.put(row, ch, degree(d + up[row // 16]), inst, None, *fx)
        t = row / (ROWS - 1)
        hz = cut[0] * (cut[1] / cut[0]) ** t
        p.more(row, ch, f'G{round(255 * math.log(hz / 20) / math.log(1000)):02X}')
        if ring and row % 4 == 1: p.more(row, ch, f'H{round((ring[0] + (ring[1] - ring[0]) * t) / 98 * 255):02X}')


# ── The drums: a kit's sounds from C-2, as the library has them ─────────────────
BD, RS, SD, CP, LT, HH, MT, OH, CY, HT, RD = 36, 37, 38, 39, 41, 42, 45, 46, 49, 50, 51
LEVEL = {'X': 0x3A, 'x': 0x2A, 'o': 0x16}


def beat(p, ch, sound, steps, inst=I_909, first=0, last=ROWS, much=1.0):
    for row in range(first, last):
        c = steps[row % len(steps)]
        if c != '.': p.put(row, ch, sound, inst, min(64, round(LEVEL[c] * much)))


def kick(p, first=0, last=ROWS): beat(p, KICK, BD, 'X...', first=first, last=last, much=0.62)
def claps(p, first=0, last=ROWS): beat(p, SNARE, CP, '....x.......x...', first=first, last=last, much=0.85)


def hats(p, busy=1, first=0, last=ROWS):
    if busy >= 2: beat(p, HATS, HH, 'oo.oxo.ooo.oxo.o', first=first, last=last, much=1.4)
    beat(p, HATS, OH, '..x...x...x...x.', first=first, last=last, much=1.15)


def ride(p, first=0, last=ROWS): beat(p, REST, RD, 'x.o.x.o.x.o.x.oo', first=first, last=last, much=0.7)
def crash(p): p.put(0, REST, CY, I_909, 0x30)


def roll(p, first, last):
    """A snare that comes nearer, twice as fast at its end."""
    for row in range(first, last):
        t = (row - first) / (last - first)
        if t < 0.5 and (row - first) % 2: continue
        p.put(row, SNARE, SD, I_909, round(8 + 40 * t * t), *(['R03'] if t > 0.8 else []))


def toms(p, at):
    for k, (s, v) in enumerate([(HT, 0x38), (HT, 0x20), (MT, 0x38), (MT, 0x20), (LT, 0x38), (LT, 0x24), (LT, 0x38), (LT, 0x38)]): p.put(at + k, REST, s, I_909, v)


# ── The chords, three voices ────────────────────────────────────────────────────
CHORDS = {'Am': (57, 60, 64), 'F': (57, 60, 65), 'Dm': (57, 62, 65), 'E': (56, 59, 64), 'G': (55, 59, 62), 'C': (55, 60, 64), 'Am7': (55, 60, 64)}
MOVE = {'Am': 0, 'F': -2, 'G': -1, 'C': 2, 'Dm': 3, 'E': -3}


def pad(p, chords, vol=0x2C, pump=False, fade=False):
    for bar, name in enumerate(chords):
        for k, n in enumerate(CHORDS[name]):
            level = vol if not fade else round(vol * (bar + 1) / 4)
            p.put(bar * 16, P1 + k, n, I_PAD, level)
            if pump:                                                    # (it gives way to the kick, four times a bar)
                for r in range(16):
                    v = round(vol * (0.25, 0.55, 0.85, 1)[r % 4])
                    if r == 0: p.put(bar * 16, P1 + k, n, I_PAD, v)
                    else: p.put(bar * 16 + r, P1 + k, None, 0, v)


def stabs(p, chords, steps='..x..x....x..x..', vol=0x28):
    for bar, name in enumerate(chords):
        for r, c in enumerate(steps):
            if c != '.':
                for k, n in enumerate(CHORDS[name]): p.put(bar * 16 + r, P1 + k, n + 12, I_STAB, vol if r % 8 != 2 else vol + 8)


def let_go(p, row, *channels):
    for c in channels: p.put(row, c, 'off')


# ── The song ────────────────────────────────────────────────────────────────────

def intro(n):
    """The line alone behind its filter, then the kick, then more of the 909."""
    p = Pattern()
    box(p, SAW, I_SAW, THEME, [(190, 260), (260, 380), (380, 560), (560, 760)][n], [(60, 66), (66, 72), (72, 76), (76, 80)][n])
    if n >= 1: kick(p)
    if n >= 2: hats(p, 1)
    if n == 3:
        claps(p, last=56)
        toms(p, 56)
    return p


def groove(n):
    """The line opened, the hats running, and the square one looking in."""
    p = Pattern()
    crash(p) if n == 0 else None
    box(p, SAW, I_SAW, [THEME, THEME, THEME, TURN], [(760, 1100), (1100, 1500)][n], (80, 84))
    if n == 1: box(p, SQUARE, I_SQUARE, TEASE, (500, 900), (70, 78))
    kick(p, last=ROWS if n == 0 else 60)
    claps(p); hats(p, 2)
    if n == 1: roll(p, 56, 64)
    return p


def talk(n):
    """Both of them, over the chords."""
    p = Pattern()
    chords = ['Am', 'Am', 'F', 'G']
    up = [MOVE[c] for c in chords]
    crash(p) if n == 0 else None
    box(p, SAW, I_SAW, [THEME, THEME, THEME, TURN] if n % 2 else [THEME] * 4, [(700, 1300), (1300, 900), (900, 1700), (1700, 2400)][n], (82, 86), up)
    box(p, SQUARE, I_SQUARE, ANSWER if n < 2 else SPARK, [(700, 1200), (1200, 1600), (1000, 1800), (1800, 2600)][n], (74, 82), up)
    kick(p); claps(p); hats(p, 2)
    stabs(p, chords, vol=0x18 if n < 2 else 0x22)
    if n >= 2: ride(p, first=0 if n == 3 else 1)
    if n == 3: toms(p, 56)
    return p


def song_alone(n):
    """The drums have gone. The 303 sings, over the chords."""
    p = Pattern()
    chords = ['Am', 'F', 'Dm', 'E'] if n % 2 == 0 else ['Am', 'C', 'F', 'E']
    pad(p, chords, 0x34, fade=n == 0)
    tunes = [
        [(0, 14), (6, 16), (8, 18), (14, 17), (16, 16), (22, 14), (24, 12), (30, 13), (32, 14), (38, 17), (40, 19), (46, 18), (48, 18), (54, 17), (56, 's56')],
        [(0, 18), (6, 20), (8, 21), (14, 20), (16, 20), (22, 18), (24, 16), (28, 17), (32, 19), (36, 18), (38, 17), (40, 16), (46, 14), (48, 's59'), (56, 's56'), (60, 's59')],
    ][n % 2]
    for row, d in tunes:
        p.put(row, SQUARE, int(d[1:]) if isinstance(d, str) else degree(d), I_VOICE, 0x34, 'Z00')
    if n == 1:
        beat(p, HATS, HH, 'o.o.o.o.', first=32, much=0.8)
        box(p, SAW, I_SAW, [[(R, '')] * 16] * 2 + [LOW, LOW], (200, 330), (70, 78), [0, 0, MOVE['F'], MOVE['E']])
    return p


def rise():
    """It comes back: the line closed, and opened further than it has been, with the snare behind it, and then nothing for a beat."""
    p = Pattern()
    box(p, SAW, I_SAW, [LOW, THEME, THEME, RUN], (260, 4200), (78, 95))
    pad(p, ['Am'] * 4, 0x20, pump=True)
    beat(p, HATS, HH, 'o.o.o.o.', last=32)
    beat(p, HATS, HH, 'oooo', first=32, last=60)
    kick(p, 0, 32)
    beat(p, KICK, BD, 'X.', first=32, last=48, much=0.6)
    roll(p, 32, 60)
    for row in range(60, 64):
        for ch in range(CH): p.cells[row][ch] = None
    let_go(p, 60, SAW, P1, P2, P3)
    p.put(63, SAW, degree(21), I_SAW, None, 'XFF', 'Z00')              # (and slides from the top into the first note)
    return p


def drop(n):
    """All of it."""
    p = Pattern()
    chords = ['Am', 'Am', 'F', 'G'] if n % 2 == 0 else ['Am', 'C', 'F', 'E']
    up = [MOVE[c] for c in chords]
    if n == 0: crash(p)
    box(p, SAW, I_SAW, [[THEME, THEME, THEME, TURN], [RUN, THEME, RUN, TURN], [THEME, RUN, THEME, RUN], [RUN, RUN, RUN, TURN]][n], [(2600, 1400), (1400, 2200), (2200, 3000), (3000, 1800)][n], (88, 90), up)
    box(p, SQUARE, I_SQUARE, [ANSWER, SPARK, SPARK, SPARK][n], [(900, 1600), (1600, 2400), (2400, 1500), (1500, 3000)][n], (78, 86), up)
    kick(p); claps(p); hats(p, 2); ride(p, first=1)
    pad(p, chords, 0x26, pump=True)
    if n == 3: toms(p, 56)
    return p


def box808(n):
    """The other drum machine: the kick goes where it likes, and there is room between the notes."""
    p = Pattern()
    beat(p, KICK, BD, 'X.....X...X.....' if n == 0 else 'X..x..X...X..x..', I_808, much=0.52)
    beat(p, SNARE, SD, '....X.......X...', I_808)
    beat(p, HATS, HH, 'x.ooxo.oxo.oxoxo', I_808, much=0.8)
    beat(p, REST, 40, '..x..x....x..x..', I_808, much=0.55)              # (the cowbell)
    box(p, SAW, I_SAW, LOW, [(420, 900), (900, 1500)][n], (84, 90))
    if n == 1: box(p, SQUARE, I_SQUARE, TEASE, (900, 1500), (76, 84))
    stabs(p, ['Am', 'Am', 'Am', 'G'], '..........x.....' if n == 0 else '...x......x.....', 0x24)
    if n == 1: roll(p, 52, 64)
    return p


def outro(n):
    """The machines are turned off one after another, and the line goes back behind its filter, where it began."""
    p = Pattern()
    box(p, SAW, I_SAW, THEME, [(1500, 800), (800, 380), (380, 190)][n], [(86, 78), (78, 68), (68, 60)][n])
    if n == 0:
        box(p, SQUARE, I_SQUARE, TEASE, (1300, 400), (80, 70))
        claps(p); hats(p, 1)
    if n <= 1: kick(p)
    if n == 1: hats(p, 1, last=32)
    return p


PARTS = [intro(0), intro(1), intro(2), intro(3), groove(0), groove(1), talk(0), talk(1), talk(2), talk(3), song_alone(0), song_alone(1), rise(),
         drop(0), drop(1), box808(0), box808(1), drop(2), drop(3), outro(0), outro(1), outro(2)]
# where a part has silent voices that the one before left sounding, they are let go
for before, after in zip([PARTS[-1]] + PARTS[:-1], PARTS):
    for c in (SQUARE, P1, P2, P3):
        sounding = [r for r in range(ROWS) if before.cells[r][c] and before.cells[r][c][0] is not None]
        if sounding and before.cells[sounding[-1]][c][0] != 'off' and not (after.cells[0][c] and after.cells[0][c][0] is not None):
            fx = after.cells[0][c][3] if after.cells[0][c] else []
            after.cells[0][c] = ('off', 0, None, fx)

TEMPO = 126
song = {
    'Format': 'AmosTracker', 'Version': 1, 'Title': 'Silver Box', 'Speed': 6, 'Tempo': TEMPO, 'Channels': CH,
    'Instruments': INSTRUMENTS, 'Order': list(range(len(PARTS))), 'Patterns': [['|'.join(cell_text(c) for c in p.cells[r]) for r in range(ROWS)] for p in PARTS],
}
out = 'silver_box.amostrk'
with open(out, 'w', encoding='utf-8') as f:
    json.dump(song, f, indent=2, ensure_ascii=False)
seconds = len(PARTS) * ROWS * 6 / (TEMPO * 0.4)
print(f'wrote {out}: {len(PARTS)} patterns, {seconds // 60:.0f}:{seconds % 60:02.0f}')
