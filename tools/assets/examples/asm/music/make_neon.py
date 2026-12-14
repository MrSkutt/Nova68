#!/usr/bin/env python3
"""Writes "Neon Drive", an eighties synth song for the tracker:  python3 tools/assets/examples/asm/music/make_neon.py

    neon_drive.amostrk   the song: open it in the editor's tracker (Music → Tracker…)

A minor at 112 BPM, ten channels: a heavy bass that rolls in sixteenths (root, octave and
fifth), an 808 kick on every beat, a snare and a clap on two and four, hi-hats, strings in
three voices over a warm pad, a high arpeggio with a dotted echo, a supersaw lead for the
chorus and a sync lead for the solo. The instruments come from the tracker's library.
Verse and solo go Am – F – C – G, the chorus F – G – Em – Am.
"""
import os; os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', '..', '..', '..', 'HD', 'examples', 'asm', 'music'))  # writes beside its data, in HD/examples/asm/music
import json
import os

LIB = os.path.join('..', '..', '..', '..', 'src', 'Nova68.Editor', 'Assets', 'Instruments')
ROWS = 64                       # a pattern: four bars of sixteen sixteenths
CH = 10
BASS, KICK, SNARE, HAT, STR1, STR2, STR3, PAD, LEAD, ARP = range(CH)


def library(path, name, **changes):
    with open(os.path.join(LIB, path + '.amosinst'), encoding='utf-8') as f:
        inst = json.load(f)
    inst['Name'] = name
    inst.update(changes)
    return inst


INSTRUMENTS = [
    library('Bass/Fat Saw Bass', 'Neon Bass', Volume=0.36, Decay=180, Sustain=55, Release=40, Cutoff=650,
            Resonance=42, FilterEnvDepth=1700, FilterEnvDecay=150),
    library('Drums/808 Kick', 'Kick', Volume=0.5),          # (played on C-3: down to 49 Hz)
    library('Drums/Snare', 'Snare', Volume=0.26, EchoMix=14, EchoTime=110, EchoFeedback=25),
    library('Drums/Clap', 'Clap', Volume=0.22),
    library('Drums/Closed Hihat', 'Hat', Volume=0.14),
    library('Drums/Open Hihat', 'Open Hat', Volume=0.12),
    library('Brass & Strings/Strings', 'Strings', Volume=0.17, Attack=500, Release=900, Pan=0),
    library('Pad/Warm Pad', 'Warm Pad', Volume=0.14),
    library('Lead/Supersaw Lead', 'Neon Lead', Volume=0.23, EchoMix=24, EchoSyncRows=3, EchoFeedback=38),
    library('Lead/Sync Lead', 'Solo', Volume=0.22, EchoMix=20, EchoSyncRows=3, EchoFeedback=32),
    library('Pluck/Saw Pluck', 'Sparkle', Volume=0.16, EchoMix=30, EchoSyncRows=3, EchoFeedback=45, Pan=-30),
    library('Drums/Crash', 'Crash', Volume=0.16),
]
I_BASS, I_KICK, I_SNARE, I_CLAP, I_HAT, I_OHAT, I_STR, I_PAD, I_LEAD, I_SOLO, I_ARP, I_CRASH = range(1, 13)

NAMES = ['C-', 'C#', 'D-', 'D#', 'E-', 'F-', 'F#', 'G-', 'G#', 'A-', 'A#', 'B-']
def note(n): return NAMES[n % 12] + str(n // 12 - 1)
def midi(text):
    return NAMES.index(text[:2]) + (int(text[2]) + 1) * 12

OFF = -2


class Pattern:
    def __init__(self):
        self.cells = [[None] * CH for _ in range(ROWS)]

    def put(self, row, ch, n, inst=0, vol=None, fx=None):
        """A note (MIDI, or OFF), its instrument and volume (0–64), and an effect such as '446'."""
        if not 0 <= row < ROWS: return
        name = '===' if n == OFF else '---' if n is None else note(n)
        self.cells[row][ch] = (name, inst, vol, fx)


def cell_text(name, inst, vol, fx):
    i = f'{inst:02X}' if inst else '..'
    v = f'{vol:02X}' if vol is not None else '..'
    return f"{name} {i} {v} {fx or '...'}"


def rows_of(p):
    return ['|'.join(cell_text(*p.cells[r][c]) if p.cells[r][c] else '--- .. .. ...' for c in range(CH)) for r in range(ROWS)]


# ── The harmony ─────────────────────────────────────────────────────────────────
# Each chord: the bass's root, three voices for the strings, and the pad's two low notes
CHORDS = {
    'Am': (midi('A-1'), ['A-3', 'C-4', 'E-4'], ['A-2', 'E-3']),
    'F':  (midi('F-1'), ['A-3', 'C-4', 'F-4'], ['F-2', 'C-3']),
    'C':  (midi('C-2'), ['G-3', 'C-4', 'E-4'], ['C-3', 'G-3']),
    'G':  (midi('G-1'), ['G-3', 'B-3', 'D-4'], ['G-2', 'D-3']),
    'Em': (midi('E-1'), ['G-3', 'B-3', 'E-4'], ['E-2', 'B-2']),
}
VERSE = ['Am', 'F', 'C', 'G']
CHORUS = ['F', 'G', 'Em', 'Am']

# the bass's sixteenths: root, octave and fifth, rolling; the last beat of the fourth bar leads on
ROLL = [0, 12, 7, 12, 0, 12, 7, 12, 0, 12, 7, 12, 0, 12, 7, 12]
TURN = [0, 12, 7, 12, 0, 12, 7, 12, 0, 12, 7, 12, 0, 7, 12, 19]


def bass(p, chords, vol=0x40, sparse=False):
    for bar, ch in enumerate(chords):
        root = CHORDS[ch][0]
        steps = TURN if bar == 3 else ROLL
        for i, rel in enumerate(steps):
            if sparse and i % 4: continue
            accent = vol if i % 4 == 0 else vol - 10
            p.put(bar * 16 + i, BASS, root + rel, I_BASS, max(0, accent))


def strings(p, chords, vol=0x2C, fade_in=False):
    for bar, ch in enumerate(chords):
        voices = CHORDS[ch][1]
        for k, v in enumerate(voices):
            level = vol if not fade_in else min(vol, 0x0C + bar * 8)
            p.put(bar * 16, STR1 + k, midi(v), I_STR, level)
        lo = CHORDS[ch][2]
        p.put(bar * 16, PAD, midi(lo[0]), I_PAD, vol + 4 if not fade_in else min(vol, 0x10 + bar * 8))


def drums(p, hats16=False, fill=False, kick_only=False):
    for bar in range(4):
        b = bar * 16
        for beat in range(4):
            p.put(b + beat * 4, KICK, midi('C-3'), I_KICK, 0x40)
        if kick_only: continue
        p.put(b + 4, SNARE, midi('C-4'), I_SNARE, 0x38)
        p.put(b + 12, SNARE, midi('C-4'), I_SNARE, 0x38)
        for i in range(0, 16, 1 if hats16 else 2):
            if i % 4 == 0 and not hats16: continue
            accent = 0x30 if i % 4 == 2 else 0x1C
            p.put(b + i, HAT, midi('C-5'), I_HAT, accent)
        p.put(b + 14, HAT, midi('C-5'), I_OHAT, 0x28)
        # a clap on two and four, on the hats' channel, layered with the snare
        p.put(b + 4, HAT, midi('C-4'), I_CLAP, 0x34)
        p.put(b + 12, HAT, midi('C-4'), I_CLAP, 0x34)
    # a roll into the next part
    if fill:
        for i, r in enumerate((56, 58, 60, 61, 62, 63)):
            p.put(r, SNARE, midi('C-4'), I_SNARE, 0x20 + i * 6)


def sparkle(p, chords, vol=0x20):
    for bar, ch in enumerate(chords):
        tones = [midi(v) + 12 for v in CHORDS[ch][1]]
        order = tones + [tones[0] + 12] + tones[::-1][1:] + [tones[1] + 12, tones[2], tones[1], tones[0] + 12, tones[2], tones[1], tones[0], tones[1]]
        for i in range(16):
            p.put(bar * 16 + i, ARP, order[i % len(order)], I_ARP, vol if i % 4 == 0 else vol - 6)


def crash(p, row=0):
    p.put(row, HAT, midi('C-5'), I_CRASH, 0x34)


def melody(p, ch, inst, notes, vol=0x38):
    """notes: (row, note name or None for a rest, effect)"""
    for row, n, fx in notes:
        if n is None: p.put(row, ch, OFF)
        else: p.put(row, ch, midi(n), inst, vol, fx)


# ── The parts ───────────────────────────────────────────────────────────────────
def intro_1():
    p = Pattern()
    strings(p, VERSE, fade_in=True)
    sparkle(p, VERSE, vol=0x14)
    return p


def intro_2():
    p = Pattern()
    strings(p, VERSE)
    sparkle(p, VERSE, vol=0x1A)
    bass(p, VERSE, vol=0x30, sparse=True)
    drums(p, kick_only=True)
    for i, r in enumerate((48, 52, 56, 58, 60, 62)):
        p.put(r, SNARE, midi('C-4'), I_SNARE, 0x18 + i * 7)
    return p


def verse(with_arp=False):
    p = Pattern()
    bass(p, VERSE)
    drums(p)
    strings(p, VERSE, vol=0x26)
    if with_arp: sparkle(p, VERSE, vol=0x1A)
    crash(p)
    return p


CHORUS_A = [
    (0, 'C-5', None), (6, 'D-5', None), (8, 'C-5', None), (12, 'A-4', None),
    (16, 'B-4', None), (22, 'C-5', None), (24, 'D-5', '446'),
    (32, 'E-5', None), (38, 'D-5', None), (40, 'B-4', None), (44, 'G-4', None),
    (48, 'A-4', '448'), (60, None, None), (62, 'E-4', None),
]
CHORUS_B = CHORUS_A[:11] + [
    (48, 'C-5', None), (52, 'B-4', None), (56, 'A-4', '448'), (63, None, None),
]


def chorus(second=False):
    p = Pattern()
    bass(p, CHORUS)
    drums(p, hats16=True, fill=second)
    strings(p, CHORUS, vol=0x2C)
    sparkle(p, CHORUS, vol=0x16)
    melody(p, LEAD, I_LEAD, CHORUS_B if second else CHORUS_A)
    crash(p)
    return p


def breakdown():
    p = Pattern()
    strings(p, VERSE, vol=0x30)
    sparkle(p, VERSE, vol=0x20)
    bass(p, VERSE, vol=0x2C, sparse=True)
    melody(p, LEAD, I_LEAD, [(0, 'E-5', '446'), (12, 'D-5', None), (16, 'C-5', '446'), (28, None, None),
                             (32, 'G-4', None), (36, 'C-5', None), (40, 'E-5', '446'), (52, 'D-5', None),
                             (56, 'B-4', '448'), (63, None, None)], vol=0x2C)
    for i, r in enumerate(range(48, 64, 2)):
        p.put(r, SNARE, midi('C-4'), I_SNARE, 0x10 + i * 5)
    return p


SOLOS = [
    # 1: it starts, singing
    [(0, 'A-4', None), (4, 'C-5', None), (6, 'D-5', None), (8, 'E-5', '446'), (14, 'G-5', None),
     (16, 'A-5', '448'), (24, 'G-5', None), (26, 'E-5', None), (28, 'D-5', None), (30, 'C-5', None),
     (32, 'E-5', None), (36, 'C-5', None), (38, 'A-4', None), (40, 'G-4', None), (44, 'A-4', None),
     (48, 'D-5', '446'), (56, 'B-4', None), (60, 'G-4', None)],
    # 2: faster, in sixteenths
    [(r, n, None) for r, n in zip(range(16), ['A-4', 'C-5', 'D-5', 'E-5', 'G-5', 'E-5', 'D-5', 'C-5',
                                              'A-4', 'C-5', 'D-5', 'E-5', 'G-5', 'A-5', 'G-5', 'E-5'])]
    + [(16, 'G-5', None), (18, 'A-5', '305'), (22, 'C-6', None), (24, 'A-5', '446'), (28, 'G-5', None)]
    + [(32 + i * 2, n, None) for i, n in enumerate(['E-5', 'G-5', 'E-5', 'D-5', 'C-5', 'D-5', 'E-5', 'G-5'])]
    + [(48, 'D-5', '448'), (60, 'B-4', None), (62, 'D-5', None)],
    # 3: high, sliding up into the notes
    [(0, 'E-5', None), (2, 'G-5', '306'), (8, 'A-5', '448'),
     (16, 'C-6', '448'), (24, 'A-5', None), (28, 'G-5', None),
     (32, 'E-5', None), (34, 'G-5', None), (36, 'C-6', '446'), (40, 'G-5', None), (44, 'E-5', None)]
    + [(48 + i, n, None) for i, n in enumerate(['D-6', 'B-5', 'G-5', 'D-5', 'B-4', 'D-5', 'G-5', 'B-5',
                                                'D-6', 'B-5', 'G-5', 'D-5', 'G-5', 'B-5', 'D-6', 'G-6'])],
    # 4: the top, and down again to the chorus
    [(i * 2, n, None) for i, n in enumerate(['A-5', 'C-6', 'A-5', 'G-5', 'E-5', 'G-5', 'A-5', 'C-6'])]
    + [(16, 'C-6', '448'), (28, 'A-5', None),
       (32, 'G-5', None), (36, 'E-5', None), (40, 'D-5', None), (44, 'C-5', None),
       (48, 'B-4', '446'), (56, 'D-5', '448'), (63, None, None)],
]


def solo(n):
    p = Pattern()
    bass(p, VERSE)
    drums(p, hats16=n >= 2, fill=n == 3)
    strings(p, VERSE, vol=0x24)
    melody(p, LEAD, I_SOLO, SOLOS[n], vol=0x3A)
    if n == 0: crash(p)
    return p


def outro():
    p = Pattern()
    strings(p, ['Am', 'F', 'G', 'Am'], vol=0x2C)
    sparkle(p, ['Am', 'F', 'G', 'Am'], vol=0x18)
    for bar in range(3):
        root = CHORDS[['Am', 'F', 'G'][bar]][0]
        for i, rel in enumerate(ROLL):
            p.put(bar * 16 + i, BASS, root + rel, I_BASS, max(0, 0x34 - bar * 10 - (0 if i % 4 == 0 else 8)))
    for bar in range(3):
        p.put(bar * 16, KICK, midi('C-3'), I_KICK, 0x38 - bar * 8)
    p.put(48, BASS, midi('A-1'), I_BASS, 0x38)
    p.put(48, KICK, midi('C-3'), I_KICK, 0x40)
    crash(p, 48)
    melody(p, LEAD, I_LEAD, [(48, 'A-4', '448')], vol=0x30)
    for c in (STR1, STR2, STR3, PAD, LEAD, ARP, BASS):
        p.put(63, c, OFF)
    return p


PARTS = [intro_1(), intro_2(), verse(), verse(True), chorus(), chorus(True), breakdown(), verse(True),
         solo(0), solo(1), solo(2), solo(3), chorus(), chorus(True), outro()]
ORDER = list(range(len(PARTS)))

song = {
    'Format': 'AmosTracker', 'Version': 1, 'Title': 'Neon Drive', 'Speed': 6, 'Tempo': 112, 'Channels': CH,
    'Instruments': INSTRUMENTS, 'Order': ORDER, 'Patterns': [rows_of(p) for p in PARTS],
}
out = 'neon_drive.amostrk'
with open(out, 'w', encoding='utf-8') as f:
    json.dump(song, f, indent=2, ensure_ascii=False)
seconds = len(ORDER) * ROWS * 6 / (112 * 0.4)
print(f'wrote {out}: {len(PARTS)} patterns, {seconds // 60:.0f}:{seconds % 60:02.0f}')
