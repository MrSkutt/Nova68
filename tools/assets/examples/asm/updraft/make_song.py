#!/usr/bin/env python3
"""Writes updraft.amostrk, the game's music, in AMOS Like Basic's tracker format, and the
converted updraft.n68s:  python3 tools/assets/examples/asm/updraft/make_song.py

It is as long as the first level, and knows it: at tempo 146 and speed 6 a row is 15 / 146
of a second, so 128 rows, two patterns, are 13.15 seconds, just as the tunnel starts to bend
(frame 800, 13.3 seconds). Until then it stays low, in E minor round one note; there the
chords start to climb, C - D - Em - G, and the lead comes in over them. The whole song, 320
rows, is 32.9 seconds, and the level 32.8. The game starts it again with the level.
ice.amostrk and ice.n68s are level 2's: 130 a minute, so a pattern is 443 frames. The path turns
down at 440, just as the drums come, and round in its circle at 1772, when the chords go round
as well, a fifth down each bar. Seven patterns are 3101 frames, as long as the level.
circuits.amostrk and circuits.n68s are level 3's: 150 a minute, so a pattern is 384 frames, and
the corridor turns for the first time at 384. Ten patterns are as long as the level.
boss.amostrk and boss.n68s are the bosses', which goes round until one of you is gone, title.amostrk and title.n68s the title's.
"""
import json, subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[5]
OUT = ROOT / 'HD/examples/asm/updraft'
NOTES = ['C-', 'C#', 'D-', 'D#', 'E-', 'F-', 'F#', 'G-', 'G#', 'A-', 'A#', 'B-']
EMPTY, OFF = '--- .. .. ...', '=== .. .. ...'
def cell(n, ins, vol=None, fx=None):
    return f"{NOTES[n % 12]}{n // 12 - 1} {ins:02X} {'..' if vol is None else f'{vol:02X}'} {fx or '...'}"

KICK, SNARE, HAT, BASS, STAB, ARP, LEAD, CRASH, RISER, PAD = range(1, 11)
instruments = [
    {"Name": "Kick", "Wave": "Sine", "Volume": 0.26, "Attack": 0, "Decay": 180, "Sustain": 0, "Release": 40,
     "Table": ["+26", "+16", "+9", "+4", "+2", "+1", "0"]},
    {"Name": "Snare", "Wave": "Noise", "Volume": 0.13, "Attack": 0, "Decay": 150, "Sustain": 0, "Release": 60,
     "Filter": "Band", "Cutoff": 2400, "Resonance": 22, "Pan": 6},
    {"Name": "Hat", "Wave": "Noise", "Volume": 0.045, "Attack": 0, "Decay": 35, "Sustain": 0, "Release": 20,
     "Filter": "High", "Cutoff": 8500, "Pan": 30},
    {"Name": "Rock Bass", "Wave": "Sawtooth", "Volume": 0.15, "Attack": 1, "Decay": 110, "Sustain": 45, "Release": 40,
     "Filter": "Low", "Cutoff": 420, "Resonance": 45, "FilterEnvDepth": 1900, "FilterEnvAttack": 1, "FilterEnvDecay": 100,
     "Osc2Wave": "Square", "Osc2Semitones": -12, "Osc2Mix": 35},
    {"Name": "Stab", "Wave": "Sawtooth", "Volume": 0.05, "Attack": 2, "Decay": 200, "Sustain": 20, "Release": 140,
     "Osc2Wave": "Sawtooth", "Osc2Semitones": 7, "Osc2Detune": 6, "Osc2Mix": 45, "Filter": "Low", "Cutoff": 1200,
     "FilterEnvDepth": 2400, "FilterEnvAttack": 2, "FilterEnvDecay": 180, "Pan": -28,
     "EchoMix": 20, "EchoSyncRows": 3, "EchoFeedback": 30},
    {"Name": "Arp", "Wave": "Pulse", "Volume": 0.05, "Attack": 1, "Decay": 0, "Sustain": 100, "Release": 60,
     "PulseWidth": 28, "PwmDepth": 14, "PwmRate": 2, "Pan": 35, "EchoMix": 24, "EchoSyncRows": 3, "EchoFeedback": 35},
    {"Name": "Lead", "Wave": "Sawtooth", "Volume": 0.085, "Attack": 3, "Decay": 250, "Sustain": 75, "Release": 180,
     "Osc2Wave": "Pulse", "Osc2Detune": 12, "Osc2Mix": 45, "Filter": "Low", "Cutoff": 4200, "Resonance": 12, "Pan": -8,
     "Lfo1": {"Target": "Pitch", "Shape": "Sine", "Depth": 17, "Rate": 6, "SyncRows": 0, "Delay": 200, "Retrigger": True},
     "EchoMix": 26, "EchoSyncRows": 3, "EchoFeedback": 38},
    {"Name": "Crash", "Wave": "Noise", "Volume": 0.09, "Attack": 0, "Decay": 1100, "Sustain": 0, "Release": 400,
     "Filter": "High", "Cutoff": 4500, "Pan": -15},
    {"Name": "Riser", "Wave": "Noise", "Volume": 0.09, "Attack": 1500, "Decay": 0, "Sustain": 100, "Release": 60,
     "Filter": "Band", "Cutoff": 600, "Resonance": 45, "FilterEnvDepth": 6000, "FilterEnvAttack": 1600, "FilterEnvDecay": 200},
    {"Name": "Pad", "Wave": "Sawtooth", "Volume": 0.035, "Attack": 350, "Decay": 0, "Sustain": 100, "Release": 600,
     "Osc2Wave": "Sawtooth", "Osc2Detune": 10, "Osc2Mix": 50, "Filter": "Low", "Cutoff": 1300},
]
ROWS = 64
MINOR, MAJOR = 'J37', 'J47'
# four bars of chords: the bass's root, the arpeggio that makes the chord of it
CAVE = [(40, MINOR), (40, MINOR), (43, MAJOR), (38, MAJOR)]     # Em Em G D
CLIMB = [(36, MAJOR), (38, MAJOR), (40, MINOR), (43, MAJOR)]    # C D Em G: upwards
LAST = [(36, MAJOR), (38, MAJOR), (40, MINOR), (38, MAJOR)]     # C D Em D: round to the start

def pattern(chords, drive=True, arp=False, stabs=False, pad=False, lead=(), crash=False, riser=False, fill=False, snare=True, calm=False):
    rows = [[EMPTY] * 8 for _ in range(ROWS)]
    for r in range(ROWS):
        (root, chord), step = chords[r // 16], r % 16
        if calm:                                # the title: no drums but a soft hat, long bass notes
            if step % 4 == 2: rows[r][2] = cell(84, HAT, 0x18)
            if step in (0, 10): rows[r][3] = cell(root, BASS, 0x28)
        elif step in ((0, 4, 8, 12) if drive else (0, 6, 10)) or (fill and r >= 56 and r % 2 == 0): rows[r][0] = cell(36, KICK)
        if calm: pass
        elif snare and step in (4, 12): rows[r][1] = cell(50, SNARE)
        elif fill and r >= 58: rows[r][1] = cell(50, SNARE, 0x18 + (r - 58) * 7)
        if r % 2 == 0 and not calm: rows[r][2] = cell(84, HAT, 0x38 if step % 4 == 2 else 0x1C)
        # galloping bass: long, short, short, with an octave up at the bar's end
        if step % 4 != 1 and not calm: rows[r][3] = cell(root + (12 if step in (7, 14) else 0), BASS, 0x40 if step % 4 == 0 else 0x30)
        if stabs and step in (0, 3, 6, 11): rows[r][4] = cell(root + 12, STAB)
        if arp and step % 2 == 0: rows[r][5] = cell(root + 24, ARP, 0x40 if step % 4 == 0 else 0x28, chord)
        if pad and step == 0: rows[r][7] = cell(root + 12, PAD, None, chord)
    if crash: rows[0][7] = cell(73, CRASH)
    if riser: rows[48][7] = cell(60, RISER)
    for r, n in lead: rows[r][6] = OFF if n is None else cell(n, LEAD)
    return ['|'.join(row) for row in rows]

LOW = [(0, 64), (6, 67), (12, 66), (16, 64), (24, 59), (32, 67), (38, 71), (44, 69), (48, 66), (54, 62), (60, None)]
UP = [(0, 67), (4, 72), (8, 76), (14, 74), (16, 69), (20, 74), (24, 78), (30, 76), (32, 71), (36, 76), (40, 79),
      (46, 78), (48, 79), (52, 83), (56, 86), (62, 83)]
HIGH = [(0, 84), (6, 83), (8, 79), (12, 76), (16, 86), (22, 84), (24, 81), (28, 78), (32, 88), (38, 86), (40, 83),
        (44, 79), (48, 86), (52, 83), (56, 79), (60, 81), (62, 83)]
END = [(0, 84), (4, 79), (8, 76), (12, 79), (16, 86), (20, 81), (24, 78), (28, 81), (32, 88), (44, 83), (48, 81),
       (52, 78), (56, 74), (62, None)]
patterns = [
    pattern(CAVE, drive=False, pad=True),                                       # the tunnel
    pattern(CAVE, stabs=True, lead=LOW, riser=True, fill=True),                 # ... and it is about to happen
    pattern(CLIMB, arp=True, stabs=True, lead=UP, crash=True),                  # the bend: up
    pattern(CLIMB, arp=True, stabs=True, lead=HIGH, crash=True, fill=True),     # the shaft
    pattern(LAST, arp=True, stabs=True, lead=END, crash=True, fill=True),
]
song = {"Format": "AmosTracker", "Version": 1, "Title": "Updraft", "Speed": 6, "Tempo": 146, "Channels": 8,
        "Instruments": instruments, "Order": [0, 1, 2, 3, 4], "Patterns": patterns}
(OUT / 'updraft.amostrk').write_text(json.dumps(song, indent=1))

# --- The boss's: round and round, a bar on E, its cave's half step up to F and back ---
LAIR = [(40, 'J37'), (40, 'J37'), (41, 'J47'), (40, 'J37')]
LAIR2 = [(43, 'J47'), (41, 'J47'), (45, 'J37'), (47, 'J47')]
CALL = [(0, 64), (3, 65), (6, 64), (12, 59), (16, 64), (19, 67), (22, 65), (28, 64), (32, 65), (35, 69), (38, 72), (44, 69),
        (48, 71), (52, 68), (56, 64), (62, None)]
ANSWER = [(0, 79), (6, 78), (8, 76), (14, 74), (16, 77), (22, 76), (24, 72), (30, 71), (32, 76), (38, 74), (40, 72), (44, 76),
          (48, 78), (52, 75), (56, 71), (60, 75), (63, None)]
boss = dict(song, Title="Updraft: the Boss", Tempo=164, Order=[0, 1, 0, 2], Patterns=[
    pattern(LAIR, stabs=True, crash=True),
    pattern(LAIR, stabs=True, lead=CALL, fill=True),
    pattern(LAIR2, stabs=True, arp=True, lead=ANSWER, crash=True, fill=True)])
(OUT / 'boss.amostrk').write_text(json.dumps(boss, indent=1))

# --- The title's: the climbing chords, slowly ---
DRIFT = [(0, 76), (12, 74), (16, 78), (28, 76), (32, 79), (44, 78), (48, 74), (60, None)]
title = dict(song, Title="Updraft: the Title", Tempo=112, Order=[0, 1], Patterns=[
    pattern(CLIMB, calm=True, arp=True, pad=True),
    pattern(CLIMB, calm=True, arp=True, pad=True, lead=DRIFT)])
(OUT / 'title.amostrk').write_text(json.dumps(title, indent=1))
# --- Level 2's: D minor, cold and high; round in fifths as the path goes round ---
DM, GM, C, F, BB, A = (38, MINOR), (43, MINOR), (36, MAJOR), (41, MAJOR), (34, MAJOR), (45, MAJOR)
COLD = [DM, DM, BB, C]
WIND = [(0, 74), (6, 77), (12, 81), (16, 81), (22, 79), (24, 77), (32, 82), (38, 81), (40, 77), (48, 79), (54, 76), (60, None)]
DEEP = [(0, 62), (3, 65), (6, 69), (12, 67), (16, 65), (22, 64), (24, 62), (32, 58), (35, 62), (38, 65), (44, 67), (48, 64), (56, 67), (62, None)]
ROUND = [(0, 74), (4, 77), (8, 81), (12, 77), (16, 79), (20, 82), (24, 79), (28, 74), (32, 76), (36, 79), (40, 84), (44, 79), (48, 81), (54, 77), (60, 72)]
ROUND2 = [(0, 74), (4, 77), (8, 82), (14, 81), (16, 79), (22, 77), (24, 74), (32, 73), (36, 76), (40, 81), (44, 85), (48, 88), (56, 85), (60, 81)]
FALL = [(0, 86), (6, 84), (8, 81), (12, 77), (16, 82), (20, 81), (24, 77), (32, 79), (36, 84), (40, 88), (46, 86), (48, 86), (58, None)]
ice = dict(song, Title="Updraft: the Deep Ice", Tempo=130, Order=[0, 1, 2, 3, 4, 5, 6], Patterns=[
    pattern(COLD, drive=False, arp=True, pad=True, snare=False, fill=True),     # left
    pattern(COLD, arp=True, stabs=True, lead=WIND, crash=True),                 # down
    pattern(COLD, stabs=True, lead=DEEP),                                       # aslant
    pattern([BB, C, DM, A], arp=True, stabs=True, riser=True, fill=True),       # right
    pattern([DM, GM, C, F], arp=True, stabs=True, lead=ROUND, crash=True),      # round ...
    pattern([BB, GM, A, A], arp=True, stabs=True, lead=ROUND2, crash=True, fill=True),
    pattern([DM, BB, C, DM], arp=True, stabs=True, lead=FALL, crash=True, fill=True)])      # down across
(OUT / 'ice.amostrk').write_text(json.dumps(ice, indent=1))
# --- Level 3's: F sharp minor, all machine: a kick on every beat and a square wave that never rests ---
FS, D, E, CS, HM, AA = (42, MINOR), (38, MAJOR), (40, MAJOR), (37, MAJOR), (35, MINOR), (45, MAJOR)
chips = [dict(i) for i in instruments]
chips[ARP - 1] = {"Name": "Clockwork", "Wave": "Square", "Volume": 0.042, "Attack": 0, "Decay": 90, "Sustain": 15, "Release": 40, "Pan": 30,
                  "EchoMix": 26, "EchoSyncRows": 3, "EchoFeedback": 40}
chips[LEAD - 1] = {"Name": "Bleep", "Wave": "Pulse", "Volume": 0.075, "Attack": 1, "Decay": 320, "Sustain": 45, "Release": 120, "PulseWidth": 25,
                   "PwmDepth": 12, "PwmRate": 3, "Osc2Wave": "Square", "Osc2Semitones": 12, "Osc2Mix": 25, "Pan": -10,
                   "EchoMix": 30, "EchoSyncRows": 3, "EchoFeedback": 42}
chips[BASS - 1] = dict(instruments[BASS - 1], Name="Pulse Bass", Wave="Pulse", PulseWidth=35, Resonance=60)
def machine(chords, lead=(), bits=True, beat=True, **more):
    rows = [r.split('|') for r in pattern(chords, lead=lead, drive=beat, snare=beat, **more)]
    for r in range(ROWS):
        root, chord = chords[r // 16]
        third = 3 if chord == MINOR else 4
        rows[r][3] = cell(root + (12 if r % 4 == 2 else 0), BASS, 0x40 if r % 4 == 2 else 0x30) if r % 2 == 0 or r % 16 == 15 else EMPTY
        if bits: rows[r][5] = cell(root + 24 + (0, 7, 12, 7 + third + 5, 12, 7, third, 19)[(r * 3 + r // 8) % 8], ARP, 0x40 if r % 4 == 0 else 0x26)
    return ['|'.join(r) for r in rows]
SPARK = [(0, 78), (3, 81), (6, 85), (10, 83), (12, 81), (16, 78), (19, 81), (22, 86), (28, 85), (32, 83), (35, 80), (38, 76), (44, 80), (48, 81), (51, 80), (54, 78), (60, None)]
RELAY = [(0, 85), (6, 86), (8, 85), (12, 81), (16, 78), (24, 81), (28, 83), (32, 85), (38, 88), (40, 85), (44, 81), (48, 80), (52, 83), (56, 80), (60, 77)]
LOGIC = [(0, 66), (2, 66), (6, 69), (8, 73), (14, 71), (16, 69), (18, 69), (22, 66), (24, 62), (32, 64), (34, 64), (38, 68), (40, 71), (46, 73), (48, 71), (56, 68), (62, None)]
OVER = [(0, 90), (8, 88), (12, 85), (16, 86), (24, 85), (28, 81), (32, 88), (40, 86), (44, 83), (48, 85), (56, 80), (60, 77)]
LOOP, TURN, DARK = [FS, FS, D, E], [D, E, FS, CS], [FS, HM, D, CS]
circuits = dict(song, Title="Updraft: the Circuits", Tempo=150, Order=list(range(10)), Instruments=chips, Patterns=[
    machine(LOOP, beat=False, riser=True, fill=True),                           # up
    machine(LOOP, stabs=True, lead=SPARK, crash=True),                          # right, down
    machine(TURN, stabs=True, lead=RELAY),
    machine(DARK, stabs=True, lead=LOGIC, crash=True, fill=True),               # right
    machine(LOOP, stabs=True, lead=OVER, crash=True),                           # up, the long one
    machine(TURN, stabs=True, lead=RELAY, fill=True),
    machine([FS, D, HM, CS], pad=True, beat=False, lead=LOGIC),                 # aslant and round: a breath
    machine(DARK, stabs=True, riser=True, fill=True),
    machine(LOOP, stabs=True, lead=SPARK, crash=True),                          # across
    machine(TURN, stabs=True, lead=OVER, crash=True, fill=True)])
(OUT / 'circuits.amostrk').write_text(json.dumps(circuits, indent=1))
for name in ('updraft', 'boss', 'title', 'ice', 'circuits'): subprocess.run(['dotnet', 'run', '--project', str(ROOT / 'src/Nova68.Convert'), '--', str(OUT / f'{name}.amostrk'), str(OUT / f'{name}.n68s')], check=True)
