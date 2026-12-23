#!/usr/bin/env python3
"""Writes wick.amostrk and awake.amostrk, the game's music, in AMOS Like Basic's tracker format, and the converted .n68s:
    python3 tools/assets/examples/asm/wick/make_song.py

A slow waltz in D minor for a music box in an empty keep: a harp's figure, a cello under it, and the box over them, all of it in
a large room of stone. A bar is 12 rows, a pattern four bars. When all the keep's braziers burn it is the same waltz, in D
major, with bells.
"""
import json, subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[5]
OUT = ROOT / 'HD/examples/asm/wick'
NOTES = ['C-', 'C#', 'D-', 'D#', 'E-', 'F-', 'F#', 'G-', 'G#', 'A-', 'A#', 'B-']
EMPTY, OFF = '--- .. .. ...', '=== .. .. ...'
def cell(n, ins, vol=None): return f"{NOTES[n % 12]}{n // 12 - 1} {ins:02X} {'..' if vol is None else f'{vol:02X}'} ..."

BOX, HARP, CELLO, PAD, BELL, WIND = range(1, 7)
instruments = [
    {"Name": "Music Box", "Wave": "Sine", "Volume": 0.15, "Attack": 1, "Decay": 1500, "Sustain": 0, "Release": 700,
     "Osc2Wave": "Sine", "Osc2Semitones": 24, "Osc2Detune": 4, "Osc2Mix": 24, "Pan": 12, "ReverbSend": 46, "EchoMix": 18, "EchoSyncRows": 6, "EchoFeedback": 30},
    {"Name": "Harp", "Wave": "Triangle", "Volume": 0.10, "Attack": 2, "Decay": 900, "Sustain": 0, "Release": 400,
     "Filter": "Low", "Cutoff": 1900, "Pan": -22, "ReverbSend": 38},
    {"Name": "Cello", "Wave": "Sawtooth", "Volume": 0.085, "Attack": 180, "Decay": 900, "Sustain": 65, "Release": 700,
     "Filter": "Low", "Cutoff": 520, "Resonance": 8, "ReverbSend": 34,
     "Lfo1": {"Target": "Pitch", "Shape": "Sine", "Depth": 9, "Rate": 5, "SyncRows": 0, "Delay": 500, "Retrigger": True}},
    {"Name": "Choir", "Wave": "Sawtooth", "Volume": 0.022, "Attack": 900, "Decay": 0, "Sustain": 100, "Release": 1600,
     "Osc2Wave": "Sawtooth", "Osc2Detune": 14, "Osc2Mix": 50, "Filter": "Low", "Cutoff": 900, "ReverbSend": 55},
    {"Name": "Far Bell", "Wave": "Sine", "Volume": 0.045, "Attack": 2, "Decay": 3200, "Sustain": 0, "Release": 1500,
     "Osc2Wave": "Sine", "Osc2Semitones": 19, "Osc2Detune": 8, "Osc2Mix": 35, "Pan": 38, "ReverbSend": 75},
    {"Name": "Wind", "Wave": "Noise", "Volume": 0.020, "Attack": 2600, "Decay": 0, "Sustain": 100, "Release": 2600,
     "Filter": "Band", "Cutoff": 480, "Resonance": 45, "ReverbSend": 50, "Pan": -30},
]
BAR, BARS = 12, 4
# a chord: the cello's note, and three of the harp's
DM, DMC, BB, A, GM, EB, F, C, A7 = (38, (50, 53, 57)), (36, (50, 53, 57)), (34, (50, 53, 58)), (33, (49, 52, 57)), (43, (50, 55, 58)), (39, (51, 55, 58)), \
    (41, (48, 53, 57)), (36, (48, 52, 55)), (33, (49, 55, 57))

def pattern(chords, tune=(), bells=(), harp=True, choir=False, wind=False):
    rows = [[EMPTY] * 8 for _ in range(BAR * BARS)]
    for b, (low, (x, y, z)) in enumerate(chords):
        r = b * BAR
        rows[r][2] = cell(low, CELLO)
        if harp:
            for i, n in enumerate((x, y, z, x + 12, z, y)): rows[r + i * 2][1] = cell(n + (12 if n < 50 else 0), HARP, 0x34 if i == 0 else 0x22 + (i % 2) * 6)
        if choir:
            for k, n in enumerate((x, y, z)): rows[r][4 + k] = cell(n + 12, PAD)
    if wind: rows[0][7] = cell(60, WIND)
    for r, n in tune: rows[r][0] = OFF if n is None else cell(n, BOX)
    for r, n in bells: rows[r][3] = cell(n, BELL)
    return ['|'.join(row) for row in rows]

FIRST = [(0, 74), (4, 77), (8, 81), (12, 79), (18, 77), (20, 76), (24, 77), (28, 74), (32, 70), (36, 73), (42, 76)]
SECOND = [(0, 74), (4, 77), (8, 81), (12, 84), (18, 82), (20, 81), (24, 82), (28, 81), (32, 77), (36, 76), (40, 73), (44, 69)]
TURN = [(0, 79), (6, 82), (8, 81), (12, 77), (18, 74), (24, 75), (28, 79), (32, 82), (36, 81), (42, 79), (44, 76)]
HOME = [(0, 77), (4, 76), (8, 74), (12, 72), (18, 76), (20, 79), (24, 77), (28, 74), (32, 70), (36, 69), (40, 73), (44, 76)]
patterns = [
    pattern([DM, DMC, BB, A], bells=[(6, 86), (30, 82)], wind=True),
    pattern([DM, DMC, BB, A], tune=FIRST),
    pattern([DM, DMC, BB, A7], tune=SECOND, choir=True),
    pattern([GM, DM, EB, A], tune=TURN, bells=[(24, 91)], choir=True),
    pattern([F, C, GM, A7], tune=HOME, choir=True),
    pattern([DM, BB, GM, A], harp=False, bells=[(0, 86), (14, 81), (28, 79), (42, 85)], choir=True, wind=True),
]

def write(name, title, tempo, order, patterns, instruments):
    song = {"Format": "AmosTracker", "Version": 1, "Title": title, "Speed": 6, "Tempo": tempo, "Channels": 8, "Instruments": instruments, "Order": order, "Patterns": patterns}
    (OUT / f'{name}.amostrk').write_text(json.dumps(song, indent=1))
    subprocess.run(['dotnet', 'run', '--project', str(ROOT / 'src/Nova68.Convert'), '--', str(OUT / f'{name}.amostrk'), str(OUT / f'{name}.n68s')], check=True)

write('wick', 'Wick', 82, [0, 1, 2, 3, 4, 5, 1, 3, 4], patterns, instruments)

# Awake: every F, B flat, C and E flat a half tone up is the same tune in D major
def up(n): return n + (n % 12 in (5, 10, 0, 3))
def major(chords): return [(up(low), tuple(up(n) for n in three)) for low, three in chords]
def tune(t): return [(r, up(n)) for r, n in t]
bright = json.loads(json.dumps(instruments))
bright[BOX - 1].update(Volume=0.17); bright[HARP - 1].update(Volume=0.13, Cutoff=2800); bright[PAD - 1].update(Volume=0.030, Cutoff=1500); bright[BELL - 1].update(Volume=0.075, ReverbSend=60); bright[CELLO - 1].update(Volume=0.095, Cutoff=700)
rings = [(0, 86), (12, 81), (24, 83), (36, 81)]
awake = [
    pattern(major([DM, DMC, BB, A7]), tune=tune(FIRST), bells=rings, choir=True),
    pattern(major([DM, DMC, BB, A7]), tune=tune(SECOND), bells=[(0, 90), (24, 86)], choir=True),
    pattern(major([GM, DM, EB, A]), tune=tune(TURN), bells=[(0, 91), (24, 88), (36, 85)], choir=True),
    pattern(major([F, C, GM, A7]), tune=tune(HOME), bells=[(0, 90), (24, 83)], choir=True),
    pattern(major([DM, BB, GM, DM]), harp=True, bells=rings, choir=True),
]
write('awake', 'Wick: the keep is awake', 94, [0, 1, 2, 3, 0, 4], awake, bright)
