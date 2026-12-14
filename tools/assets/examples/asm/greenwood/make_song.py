# Writes greenwood.amostrk, the game's tune, in AMOS Like Basic's tracker format, and the
# converted greenwood.n68s:  python3 tools/assets/examples/asm/greenwood/make_song.py
# A light walk through the forest in G major: plucked chords, a wooden flute, a soft bass
# and brushed drums. G – Em – C – D, 16 rows a chord.
import os; os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', '..', '..', '..', 'HD', 'examples', 'asm', 'greenwood'))  # writes beside its data, in HD/examples/asm/greenwood
import json, os, subprocess

NOTES = ['C-', 'C#', 'D-', 'D#', 'E-', 'F-', 'F#', 'G-', 'G#', 'A-', 'A#', 'B-']
def note(n): return NOTES[n % 12] + str(n // 12 - 1)
EMPTY = '--- .. .. ...'
def cell(n=None, ins=0, vol=None, fx=None):
    if n is None and not fx and vol is None: return EMPTY
    s = (note(n) if isinstance(n, int) else (n or '---')) + ' '
    s += f'{ins:02X} ' if ins else '.. '
    s += f'{vol:02X} ' if vol is not None else '.. '
    return s + (fx or '...')

KICK, HAT, BASS, PLUCK, FLUTE, PAD, BELL, SHAKER = 1, 2, 3, 4, 5, 6, 7, 8
instruments = [
    {"Name": "Soft Kick", "Wave": "Sine", "Volume": 0.22, "Attack": 0, "Decay": 180, "Sustain": 0, "Release": 40,
     "Table": ["+20", "+12", "+6", "+3", "+1", "0"]},
    {"Name": "Brush", "Wave": "Noise", "Volume": 0.05, "Attack": 2, "Decay": 60, "Sustain": 0, "Release": 30,
     "Filter": "High", "Cutoff": 7000, "Pan": 30},
    {"Name": "Wood Bass", "Wave": "Triangle", "Volume": 0.2, "Attack": 2, "Decay": 260, "Sustain": 40, "Release": 80,
     "Osc2Wave": "Sine", "Osc2Semitones": -12, "Osc2Mix": 40},
    {"Name": "Pluck", "Wave": "Pulse", "Volume": 0.06, "Attack": 1, "Decay": 220, "Sustain": 0, "Release": 120,
     "PulseWidth": 30, "Filter": "Low", "Cutoff": 2600, "FilterEnvDepth": 1800, "FilterEnvAttack": 1, "FilterEnvDecay": 160,
     "Pan": -35, "EchoMix": 30, "EchoSyncRows": 3, "EchoFeedback": 35},
    {"Name": "Wood Flute", "Wave": "Sine", "Volume": 0.1, "Attack": 40, "Decay": 300, "Sustain": 75, "Release": 220,
     "Osc2Wave": "Triangle", "Osc2Semitones": 12, "Osc2Mix": 18, "Pan": 15,
     "Lfo1": {"Target": "Pitch", "Shape": "Sine", "Depth": 14, "Rate": 5, "SyncRows": 0, "Delay": 260, "Retrigger": True},
     "EchoMix": 26, "EchoSyncRows": 6, "EchoFeedback": 30},
    {"Name": "Moss Pad", "Wave": "Triangle", "Volume": 0.05, "Attack": 600, "Decay": 0, "Sustain": 100, "Release": 900,
     "Osc2Wave": "Sawtooth", "Osc2Detune": 8, "Osc2Mix": 25, "Filter": "Low", "Cutoff": 1300,
     "Lfo1": {"Target": "Pan", "Shape": "Sine", "Depth": 50, "Rate": 0.25, "SyncRows": 0, "Delay": 0, "Retrigger": False}},
    {"Name": "Bell", "Wave": "Sine", "Volume": 0.06, "Attack": 0, "Decay": 500, "Sustain": 0, "Release": 300,
     "Osc2Wave": "Sine", "Osc2Semitones": 19, "Osc2Mix": 25, "Pan": -20, "EchoMix": 35, "EchoSyncRows": 3, "EchoFeedback": 45},
    {"Name": "Shaker", "Wave": "Noise", "Volume": 0.025, "Attack": 6, "Decay": 40, "Sustain": 0, "Release": 20,
     "Filter": "Band", "Cutoff": 9000, "Pan": -30},
]

CHORDS = [(55, 'J47'), (52, 'J37'), (48, 'J47'), (50, 'J47')]     # G Em C D
ROWS = 64

def pattern(drums=True, bass=True, pluck=True, pad=True, melody=None, bells=False, fill=False):
    rows = [[EMPTY] * 8 for _ in range(ROWS)]
    for r in range(ROWS):
        root, arp = CHORDS[r // 16]
        step = r % 16
        if drums:
            if step in (0, 6, 10) or (fill and r >= 60): rows[r][0] = cell(36, KICK)
            if step % 4 == 2: rows[r][1] = cell(84, HAT, 0x30)
            if step % 2 == 1: rows[r][7] = cell(90, SHAKER, 0x20 if step % 4 == 1 else 0x14)
        if bass and step in (0, 6, 8, 14):
            rows[r][2] = cell(root - 12 + (7 if step == 14 else 0), BASS)
        if pluck and step % 2 == 0:
            rows[r][3] = cell(root + 12 + (0 if step % 4 == 0 else 7), PLUCK, None, arp)
        if pad and step == 0:
            rows[r][5] = cell(root + 12, PAD)
        if bells and step == 12:
            rows[r][6] = cell(root + 24 + 7, BELL)
    if melody:
        for r, n in melody:
            rows[r][4] = cell(n, FLUTE) if n != '===' else '=== .. .. ...'
    return ['|'.join(row) for row in rows]

# G major pentatonic: G A B D E
A = [(0, 74), (4, 79), (8, 81), (10, 79), (12, 83), (16, 81), (20, 79), (24, 76), (28, 74),
     (32, 72), (36, 76), (40, 79), (44, 76), (48, 74), (52, 78), (56, 81), (60, 79)]
B = [(0, 83), (4, 86), (6, 83), (8, 81), (12, 79), (16, 79), (20, 76), (22, 79), (24, 81), (28, 76),
     (32, 72), (36, 74), (38, 76), (40, 79), (44, 81), (48, 78), (52, 81), (54, 79), (56, 78), (60, '===')]

patterns = [
    pattern(drums=False, bass=False, pluck=True, pad=True, bells=True),   # 0 the forest wakes
    pattern(melody=A),                                                    # 1
    pattern(melody=B, bells=True),                                        # 2
    pattern(drums=False, melody=A[:8], bells=True),                       # 3 a clearing
    pattern(melody=B, fill=True),                                         # 4
]
song = {"Format": "AmosTracker", "Version": 1, "Title": "Greenwood", "Speed": 6, "Tempo": 112,
        "Channels": 8, "Instruments": instruments, "Order": [0, 1, 2, 1, 2, 3, 4, 2], "Patterns": patterns}
json.dump(song, open('greenwood.amostrk', 'w'), indent=1)
print('greenwood.amostrk written')

# Converted with nova68-convert from the source tree, if it is there
here = os.getcwd()
convert = os.path.join(here, '../../../../src/Nova68.Convert')
if os.path.isdir(convert):
    subprocess.run(['dotnet', 'run', '--project', convert, '--', 'greenwood.amostrk', 'greenwood.n68s'], check=True, cwd=here)
