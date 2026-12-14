# Writes overdrive.amostrk, the demo's song, in AMOS Like Basic's tracker format, and the
# converted overdrive.n68s:  python3 tools/assets/examples/asm/overdrive/make_song.py  (then nova68-convert, see the end)
import os; os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', '..', '..', '..', 'HD', 'examples', 'asm', 'overdrive'))  # writes beside its data, in HD/examples/asm/overdrive
import json, subprocess, os

NOTES = ['C-', 'C#', 'D-', 'D#', 'E-', 'F-', 'F#', 'G-', 'G#', 'A-', 'A#', 'B-']
def note(n): return NOTES[n % 12] + str(n // 12 - 1)
EMPTY = '--- .. .. ...'
def cell(n=None, ins=0, vol=None, fx=None):
    if n is None and not fx and vol is None: return EMPTY
    s = (note(n) if isinstance(n, int) else (n or '---')) + ' '
    s += f'{ins:02X} ' if ins else '.. '
    s += f'{vol:02X} ' if vol is not None else '.. '
    return s + (fx or '...')

KICK, SNARE, HAT, BASS, ARP, LEAD, PAD, CRASH = 1, 2, 3, 4, 5, 6, 7, 8
instruments = [
    {"Name": "Kick", "Wave": "Sine", "Volume": 0.26, "Attack": 0, "Decay": 220, "Sustain": 0, "Release": 50,
     "Table": ["+28", "+18", "+10", "+5", "+2", "+1", "0"]},
    {"Name": "Snare", "Wave": "Noise", "Volume": 0.2, "Attack": 0, "Decay": 150, "Sustain": 0, "Release": 50,
     "Filter": "Band", "Cutoff": 2600, "Resonance": 25},
    {"Name": "Hat", "Wave": "Noise", "Volume": 0.07, "Attack": 0, "Decay": 30, "Sustain": 0, "Release": 15,
     "Filter": "High", "Cutoff": 9000, "Pan": 35},
    {"Name": "Drive Bass", "Wave": "Sawtooth", "Volume": 0.17, "Attack": 1, "Decay": 90, "Sustain": 50, "Release": 40,
     "Filter": "Low", "Cutoff": 500, "Resonance": 55, "FilterEnvDepth": 2400, "FilterEnvAttack": 1, "FilterEnvDecay": 110,
     "Osc2Wave": "Square", "Osc2Semitones": -12, "Osc2Mix": 35},
    {"Name": "Chip Arp", "Wave": "Pulse", "Volume": 0.07, "Attack": 1, "Decay": 0, "Sustain": 100, "Release": 60,
     "PulseWidth": 25, "PwmDepth": 15, "PwmRate": 2, "Pan": -40, "EchoMix": 25, "EchoSyncRows": 3, "EchoFeedback": 35},
    {"Name": "Saw Lead", "Wave": "Sawtooth", "Volume": 0.09, "Attack": 3, "Decay": 250, "Sustain": 80, "Release": 180,
     "Osc2Wave": "Sawtooth", "Osc2Detune": 14, "Osc2Mix": 50, "Filter": "Low", "Cutoff": 4200, "Resonance": 15, "Pan": 20,
     "Lfo1": {"Target": "Pitch", "Shape": "Sine", "Depth": 16, "Rate": 6, "SyncRows": 0, "Delay": 220, "Retrigger": True},
     "EchoMix": 28, "EchoSyncRows": 3, "EchoFeedback": 40},
    {"Name": "Pad", "Wave": "Sawtooth", "Volume": 0.04, "Attack": 500, "Decay": 0, "Sustain": 100, "Release": 800,
     "Osc2Wave": "Sawtooth", "Osc2Detune": 9, "Osc2Mix": 50, "Filter": "Low", "Cutoff": 1500,
     "Lfo1": {"Target": "Pan", "Shape": "Sine", "Depth": 60, "Rate": 0.3, "SyncRows": 0, "Delay": 0, "Retrigger": False}},
    {"Name": "Crash", "Wave": "Noise", "Volume": 0.1, "Attack": 0, "Decay": 900, "Sustain": 0, "Release": 400,
     "Filter": "High", "Cutoff": 5000, "Pan": -20},
]

# Dm – Bb – F – C, 16 rows each
CHORDS = [(50, 'J37'), (46, 'J47'), (53, 'J47'), (48, 'J47')]
ROWS = 64

def pattern(drums=True, bass=True, arp=True, pad=True, lead=None, fill=False, crash=False):
    rows = [[EMPTY] * 8 for _ in range(ROWS)]
    for r in range(ROWS):
        root, arpfx = CHORDS[r // 16]
        step = r % 16
        if drums:
            if step in (0, 4, 8, 12) or (fill and r >= 56 and r % 2 == 1):
                rows[r][0] = cell(36, KICK)
            if step in (4, 12) or (fill and r >= 60):
                rows[r][1] = cell(50, SNARE)
            rows[r][2] = cell(84, HAT, 0x30 if step % 2 == 0 else 0x14)
        if bass:
            rows[r][3] = cell(root - 12 + (12 if step % 4 == 2 else 0), BASS)
        if arp and step % 2 == 0:
            rows[r][4] = cell(root + 12, ARP, None, arpfx)
        if pad and step == 0:
            rows[r][6] = cell(root + 12, PAD)
    if crash: rows[0][7] = cell(73, CRASH)
    if lead:
        for r, n in lead:
            rows[r][5] = cell(n, LEAD) if n != '===' else '=== .. .. ...'
    return ['|'.join(row) for row in rows]

A = [(0, 74), (4, 77), (8, 81), (12, 79), (14, 77), (16, 74), (20, 70), (24, 74), (28, 77),
     (32, 72), (36, 77), (40, 81), (44, 84), (48, 83), (52, 79), (56, 76), (60, '===')]
B = [(0, 86), (6, 84), (8, 81), (12, 77), (16, 82), (22, 81), (24, 77), (28, 74), (32, 77),
     (36, 81), (40, 84), (44, 81), (48, 79), (50, 81), (52, 83), (56, 84), (62, '===')]

patterns = [
    pattern(drums=False, bass=False, pad=True),                  # 0 the start: arps and pad
    pattern(fill=True),                                          # 1 the drive comes in
    pattern(lead=A, crash=True),                                 # 2 lead A
    pattern(lead=B, fill=True),                                  # 3 lead B
    pattern(drums=False, arp=False, lead=A[:9]),                 # 4 a break with the bass
]
song = {"Format": "AmosTracker", "Version": 1, "Title": "Overdrive", "Speed": 6, "Tempo": 140,
        "Channels": 8, "Instruments": instruments, "Order": [0, 1, 2, 3, 2, 3, 4, 1, 2, 3], "Patterns": patterns}
json.dump(song, open('overdrive.amostrk', 'w'), indent=1)
print('overdrive.amostrk written')
