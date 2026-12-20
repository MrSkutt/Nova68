# Writes grandslide.amostrk, the title's tune, in AMOS Like Basic's tracker format, and the converted
# grandslide.n68s:  python3 tools/assets/examples/asm/grandslide/make_song.py
# An arcade racer's tune in A minor at 140: a four-to-the-floor kick, a backbeat, a pulse bass in eighths,
# power chords, a chip arpeggio and a lead with vibrato and echo. Am – F – C – G, 16 rows a chord.
import os; os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', '..', '..', '..', 'HD', 'examples', 'asm', 'grandslide'))  # writes beside the game, in HD/examples/asm/grandslide
import json, subprocess

NOTES = ['C-', 'C#', 'D-', 'D#', 'E-', 'F-', 'F#', 'G-', 'G#', 'A-', 'A#', 'B-']
def note(n): return NOTES[n % 12] + str(n // 12 - 1)
EMPTY = '--- .. .. ...'
def cell(n=None, ins=0, vol=None, fx=None):
    if n is None and not fx and vol is None: return EMPTY
    s = (note(n) if isinstance(n, int) else (n or '---')) + ' '
    s += f'{ins:02X} ' if ins else '.. '
    s += f'{vol:02X} ' if vol is not None else '.. '
    return s + (fx or '...')

KICK, SNARE, HAT, BASS, STAB, ARP, LEAD, CRASH = 1, 2, 3, 4, 5, 6, 7, 8
instruments = [
    {"Name": "Kick", "Wave": "Sine", "Volume": 0.26, "Attack": 0, "Decay": 170, "Sustain": 0, "Release": 40,
     "Table": ["+24", "+14", "+8", "+4", "+2", "+1", "0"]},
    {"Name": "Snare", "Wave": "Noise", "Volume": 0.11, "Attack": 0, "Decay": 150, "Sustain": 0, "Release": 60,
     "Filter": "Band", "Cutoff": 2600, "Resonance": 20, "Pan": 8},
    {"Name": "Hat", "Wave": "Noise", "Volume": 0.04, "Attack": 1, "Decay": 45, "Sustain": 0, "Release": 25,
     "Filter": "High", "Cutoff": 8000, "Pan": 30},
    {"Name": "Pulse Bass", "Wave": "Pulse", "Volume": 0.15, "Attack": 1, "Decay": 140, "Sustain": 45, "Release": 50,
     "PulseWidth": 24, "Filter": "Low", "Cutoff": 700, "Resonance": 30, "FilterEnvDepth": 1600, "FilterEnvAttack": 1,
     "FilterEnvDecay": 110},
    {"Name": "Power Stab", "Wave": "Sawtooth", "Volume": 0.05, "Attack": 2, "Decay": 220, "Sustain": 25, "Release": 140,
     "Osc2Wave": "Sawtooth", "Osc2Semitones": 7, "Osc2Detune": 6, "Osc2Mix": 45, "Filter": "Low", "Cutoff": 1400,
     "FilterEnvDepth": 2600, "FilterEnvAttack": 2, "FilterEnvDecay": 180, "Pan": -25,
     "EchoMix": 18, "EchoSyncRows": 3, "EchoFeedback": 30},
    {"Name": "Chip Arp", "Wave": "Pulse", "Volume": 0.045, "Attack": 1, "Decay": 90, "Sustain": 30, "Release": 60,
     "PulseWidth": 40, "PwmDepth": 15, "PwmRate": 3, "Pan": 35, "EchoMix": 22, "EchoSyncRows": 3, "EchoFeedback": 35},
    {"Name": "Lead", "Wave": "Pulse", "Volume": 0.085, "Attack": 4, "Decay": 240, "Sustain": 70, "Release": 160,
     "PulseWidth": 45, "Osc2Wave": "Square", "Osc2Semitones": 12, "Osc2Mix": 15, "Pan": -5,
     "Lfo1": {"Target": "Pitch", "Shape": "Sine", "Depth": 18, "Rate": 6, "SyncRows": 0, "Delay": 180, "Retrigger": True},
     "EchoMix": 24, "EchoSyncRows": 3, "EchoFeedback": 38},
    {"Name": "Crash", "Wave": "Noise", "Volume": 0.07, "Attack": 0, "Decay": 900, "Sustain": 0, "Release": 400,
     "Filter": "High", "Cutoff": 4200, "Pan": 20},
]

# each bar's chord: its root (the bass's octave), and the arpeggio that makes the chord of it
CHORDS = [(45, 'J37'), (41, 'J47'), (48, 'J47'), (43, 'J47')]     # Am F C G
ROWS = 64

def pattern(kick=True, snare=True, hats=True, bass=True, stabs=True, arp=True, lead=None, crash=True, fill=False):
    rows = [[EMPTY] * 8 for _ in range(ROWS)]
    for r in range(ROWS):
        root, chord = CHORDS[r // 16]
        step = r % 16
        if kick and (step % 4 == 0 or (fill and r >= 56 and r % 2 == 0)): rows[r][0] = cell(36, KICK)
        if snare and (step in (4, 12) or (fill and r >= 60)): rows[r][1] = cell(50, SNARE, None if step in (4, 12) else 0x28)
        if hats and step % 2 == 0: rows[r][2] = cell(84, HAT, 0x34 if step % 4 == 2 else 0x1C)
        if bass and step % 2 == 0:
            rows[r][3] = cell(root + (12 if step in (6, 14) else 0), BASS)
        if stabs and step in (0, 6, 12):
            rows[r][4] = cell(root + 12, STAB)
        if arp and step % 4 == 0:
            rows[r][5] = cell(root + 24, ARP, None, chord)
    if crash: rows[0][7] = cell(73, CRASH)
    for r, n in lead or []:
        rows[r][6] = cell(n, LEAD) if n != '===' else '=== .. .. ...'
    return ['|'.join(row) for row in rows]

# the tune, in A minor
A = [(0, 76), (3, 74), (6, 72), (8, 74), (10, 76), (12, 69),
     (16, 77), (19, 76), (22, 74), (24, 72), (26, 74), (28, 76),
     (32, 79), (35, 76), (38, 72), (40, 76), (42, 79), (44, 81),
     (48, 83), (51, 81), (54, 79), (56, 74), (58, 76), (60, 79), (63, '===')]
B = [(0, 81), (2, 81), (4, 79), (6, 81), (8, 84), (10, 81), (12, 76), (14, 79),
     (16, 81), (18, 81), (20, 79), (22, 77), (24, 76), (26, 77), (28, 79),
     (32, 79), (34, 79), (36, 76), (38, 79), (40, 84), (42, 83), (44, 79),
     (48, 83), (50, 84), (52, 86), (54, 83), (56, 79), (58, 81), (60, 83), (62, 86)]
BREAK = [(0, 76), (8, 72), (16, 77), (24, 76), (32, 79), (40, 76), (48, 74), (56, 71), (62, '===')]

patterns = [
    pattern(snare=False, stabs=False, lead=None, crash=False),           # 0 the engines warm
    pattern(lead=A),                                                     # 1
    pattern(lead=B),                                                     # 2
    pattern(kick=False, snare=False, bass=False, lead=BREAK),            # 3 a breath
    pattern(lead=B, fill=True),                                          # 4 to the line
]
song = {"Format": "AmosTracker", "Version": 1, "Title": "Grand Slide", "Speed": 6, "Tempo": 140,
        "Channels": 8, "Instruments": instruments, "Order": [0, 1, 2, 1, 2, 3, 4], "Patterns": patterns}
json.dump(song, open('grandslide.amostrk', 'w'), indent=1)
print('grandslide.amostrk written')

# Converted with nova68-convert from the source tree, if it is there
here = os.getcwd()
convert = os.path.join(here, '../../../../src/Nova68.Convert')
if os.path.isdir(convert):
    subprocess.run(['dotnet', 'run', '--project', convert, '--', 'grandslide.amostrk', 'grandslide.n68s'], check=True, cwd=here)
