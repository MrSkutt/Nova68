#!/usr/bin/env python3
"""Writes june.amostrk, June's tune, in AMOS Like Basic's tracker format, and the converted june.n68s:
    python3 tools/assets/examples/asm/greenhill/make_song.py

What a child hums to keep awake: a slow tune in G for something between a flute and a glass, a few notes of a toy piano
under it, and the bunker, that hums its own note and drips. A bar is 16 rows, a pattern four bars.
"""
import json, subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[5]
OUT = ROOT / 'HD/examples/asm/greenhill'
NOTES = ['C-', 'C#', 'D-', 'D#', 'E-', 'F-', 'F#', 'G-', 'G#', 'A-', 'A#', 'B-']
EMPTY, OFF = '--- .. .. ...', '=== .. .. ...'
def cell(n, ins, vol=None): return f"{NOTES[n % 12]}{n // 12 - 1} {ins:02X} {'..' if vol is None else f'{vol:02X}'} ..."

HUM, TOY, BASS, PAD, DRONE, DRIP = range(1, 7)
instruments = [
    {"Name": "June Hums", "Wave": "Triangle", "Volume": 0.115, "Attack": 70, "Decay": 900, "Sustain": 62, "Release": 420, "Filter": "Low", "Cutoff": 1500, "Osc2Wave": "Sine", "Osc2Semitones": 12, "Osc2Detune": 6, "Osc2Mix": 22, "ReverbSend": 46,
     "EchoMix": 16, "EchoSyncRows": 6, "EchoFeedback": 28, "Lfo1": {"Target": "Pitch", "Shape": "Sine", "Depth": 11, "Rate": 5, "SyncRows": 0, "Delay": 380, "Retrigger": True}},
    {"Name": "Toy Piano", "Wave": "Sine", "Volume": 0.10, "Attack": 1, "Decay": 760, "Sustain": 0, "Release": 260, "Osc2Wave": "Sine", "Osc2Semitones": 31, "Osc2Detune": 9, "Osc2Mix": 16, "Pan": -24, "ReverbSend": 40},
    {"Name": "Low", "Wave": "Sine", "Volume": 0.15, "Attack": 30, "Decay": 1700, "Sustain": 30, "Release": 700, "ReverbSend": 16},
    {"Name": "Far Off", "Wave": "Sawtooth", "Volume": 0.018, "Attack": 1300, "Decay": 0, "Sustain": 100, "Release": 1900, "Osc2Wave": "Sawtooth", "Osc2Detune": 12, "Osc2Mix": 50, "Filter": "Low", "Cutoff": 720, "ReverbSend": 60},
    {"Name": "The Bunker", "Wave": "Sawtooth", "Volume": 0.040, "Attack": 2400, "Decay": 0, "Sustain": 100, "Release": 2400, "Filter": "Low", "Cutoff": 120, "Resonance": 20, "ReverbSend": 22, "Pan": 12},
    {"Name": "Drip", "Wave": "Sine", "Volume": 0.050, "Attack": 1, "Decay": 130, "Sustain": 0, "Release": 90, "Pan": 46, "ReverbSend": 80, "EchoMix": 26, "EchoSyncRows": 5, "EchoFeedback": 40},
]
BAR, BARS = 16, 4
# a chord: the bass's note, and four for the toy piano
G, EM, CM, D, BM, AM = (43, (59, 62, 67, 71)), (40, (59, 64, 67, 71)), (36, (60, 64, 67, 71)), (38, (57, 62, 66, 69)), (35, (59, 62, 66, 69)), (45, (57, 60, 64, 67))

def pattern(chords, tune=(), toy=1, pad=True, drips=()):
    rows = [[EMPTY] * 8 for _ in range(BAR * BARS)]
    rows[0][6] = cell(31, DRONE)
    for b, (low, four) in enumerate(chords):
        r = b * BAR
        rows[r][2] = cell(low, BASS)
        if toy:
            for i, k in enumerate((0, 2, 1, 3) if toy == 1 else (0, 1, 2, 3, 2, 1)):
                rows[r + i * (4 if toy == 1 else 2) + (0 if toy == 1 else 2)][1] = cell(four[k] + 12, TOY, 0x2A if i == 0 else 0x1A + i * 2)
        if pad:
            for k in range(3): rows[r][3 + k] = cell(four[k], PAD)
    for r, n in tune: rows[r][0] = OFF if n is None else cell(n, HUM)
    for r, n in drips: rows[r][7] = cell(n, DRIP)
    return ['|'.join(row) for row in rows]

ONE = [(0, 71), (4, 74), (8, 79), (14, 78), (16, 76), (24, 74), (28, 71), (32, 72), (38, 74), (40, 76), (44, 79), (48, 74), (60, None)]
TWO = [(0, 71), (4, 74), (8, 79), (12, 81), (16, 83), (22, 81), (24, 78), (32, 76), (36, 79), (40, 84), (44, 83), (48, 81), (54, 78), (56, 74), (62, None)]
THREE = [(0, 76), (8, 79), (12, 78), (16, 74), (28, 71), (32, 72), (36, 71), (40, 69), (44, 72), (48, 69), (60, None)]
patterns = [
    pattern([G, EM, CM, D], toy=0, pad=False, drips=[(5, 91), (37, 86), (44, 91)]),
    pattern([G, EM, CM, D], drips=[(21, 91)]),
    pattern([G, EM, CM, D], tune=ONE),
    pattern([G, BM, CM, D], tune=TWO, toy=2),
    pattern([CM, G, AM, D], tune=THREE, drips=[(61, 86)]),
    pattern([EM, CM, G, D], toy=2, drips=[(13, 91), (50, 88)]),
]
song = {"Format": "AmosTracker", "Version": 1, "Title": "June", "Speed": 6, "Tempo": 88, "Channels": 8, "Instruments": instruments, "Order": [0, 1, 2, 3, 5, 2, 4, 1, 3, 0], "Patterns": patterns}
(OUT / 'june.amostrk').write_text(json.dumps(song, indent=1))
subprocess.run(['dotnet', 'run', '--project', str(ROOT / 'src/Nova68.Convert'), '--', str(OUT / 'june.amostrk'), str(OUT / 'june.n68s')], check=True)
