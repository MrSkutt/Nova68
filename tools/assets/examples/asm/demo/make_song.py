# Writes demo.amostrk, the demo's song, in AMOS Like Basic's tracker format.
# Convert it with: nova68-convert demo.amostrk demo.n68s
import os; os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', '..', '..', '..', 'HD', 'examples', 'asm', 'demo'))  # writes beside its data, in HD/examples/asm/demo
import json

NOTES = ['C-', 'C#', 'D-', 'D#', 'E-', 'F-', 'F#', 'G-', 'G#', 'A-', 'A#', 'B-']
def note(n):                      # MIDI number → "A-3"
    return NOTES[n % 12] + str(n // 12 - 1)

EMPTY = '--- .. .. ...'
def cell(n=None, ins=0, vol=None, fx=None):
    if n is None and not fx and vol is None:
        return EMPTY
    s = (note(n) if isinstance(n, int) else (n or '---')) + ' '
    s += f'{ins:02X} ' if ins else '.. '
    s += f'{vol:02X} ' if vol is not None else '.. '
    s += fx or '...'
    return s

KICK, SNARE, HAT, BASS, ARP, LEAD, PAD, OPENHAT = 1, 2, 3, 4, 5, 6, 7, 8
instruments = [
    {"Name": "Kick", "Wave": "Sine", "Volume": 0.24, "Attack": 0, "Decay": 260, "Sustain": 0, "Release": 60,
     "Table": ["+26", "+16", "+9", "+5", "+2", "+1", "0"]},
    {"Name": "Snare", "Wave": "Noise", "Volume": 0.17, "Attack": 0, "Decay": 170, "Sustain": 0, "Release": 60,
     "Filter": "Band", "Cutoff": 2200, "Resonance": 20, "Pan": -10},
    {"Name": "Hihat", "Wave": "Noise", "Volume": 0.07, "Attack": 0, "Decay": 35, "Sustain": 0, "Release": 20,
     "Filter": "High", "Cutoff": 8000, "Pan": 30},
    {"Name": "Bass", "Wave": "Pulse", "Volume": 0.16, "Attack": 1, "Decay": 120, "Sustain": 60, "Release": 50,
     "PulseWidth": 30, "Filter": "Low", "Cutoff": 900, "Resonance": 45,
     "FilterEnvDepth": 1800, "FilterEnvAttack": 1, "FilterEnvDecay": 140},
    {"Name": "Chip Arp", "Wave": "Square", "Volume": 0.075, "Attack": 1, "Decay": 0, "Sustain": 100, "Release": 80,
     "Pan": -45, "EchoMix": 22, "EchoSyncRows": 3, "EchoFeedback": 35},
    {"Name": "Lead", "Wave": "Pulse", "Volume": 0.10, "Attack": 4, "Decay": 300, "Sustain": 75, "Release": 200,
     "PulseWidth": 22, "PwmDepth": 15, "PwmRate": 0.7, "Pan": 25,
     "Lfo1": {"Target": "Pitch", "Shape": "Sine", "Depth": 18, "Rate": 5.5, "SyncRows": 0, "Delay": 250, "Retrigger": True},
     "EchoMix": 30, "EchoSyncRows": 3, "EchoFeedback": 40},
    {"Name": "Pad", "Wave": "Sawtooth", "Volume": 0.045, "Attack": 600, "Decay": 0, "Sustain": 100, "Release": 900,
     "Osc2Wave": "Sawtooth", "Osc2Detune": 12, "Osc2Mix": 50, "Filter": "Low", "Cutoff": 1400,
     "Lfo1": {"Target": "Pan", "Shape": "Sine", "Depth": 60, "Rate": 0.25, "SyncRows": 0, "Delay": 0, "Retrigger": False}},
    {"Name": "Open Hihat", "Wave": "Noise", "Volume": 0.06, "Attack": 0, "Decay": 180, "Sustain": 0, "Release": 90,
     "Filter": "High", "Cutoff": 6500, "Pan": -30},
]

# Am – F – C – G, 16 rows each: root, and the arpeggio (minor or major)
CHORDS = [(57, 'J37'), (53, 'J47'), (48, 'J47'), (55, 'J47')]
ROWS = 64

def pattern(drums=True, bass=True, arp=True, lead=None, pad=True, fill=False):
    rows = [[EMPTY] * 8 for _ in range(ROWS)]
    for r in range(ROWS):
        root, arpfx = CHORDS[r // 16]
        step = r % 16
        if drums:
            if step in (0, 6, 10) or (fill and r >= 56 and r % 2 == 0):
                rows[r][0] = cell(36, KICK)
            if step in (4, 12) or (fill and r >= 60):
                rows[r][1] = cell(50, SNARE)
            rows[r][2] = cell(84, OPENHAT if step == 14 else HAT, 0x30 if step % 4 == 2 else 0x18)
        if bass:
            pat = [0, 0, 12, 0, 0, 12, 0, 7, 0, 0, 12, 0, 10, 12, 7, 12]
            rows[r][3] = cell(root - 24 + pat[step], BASS)
        if arp and step % 2 == 0:
            rows[r][4] = cell(root + 12, ARP, None, arpfx)
        if pad and step == 0:
            rows[r][6] = cell(root, PAD)
            third = 3 if arpfx == 'J37' else 4
            rows[r][7] = cell(root + third + 12, PAD)
    if lead:
        for r, n in lead:
            rows[r][5] = cell(n, LEAD) if n != '===' else '=== .. .. ...'
    return ['|'.join(row) for row in rows]

# The melody: (row, note) for each half of the tune
A = [(0, 76), (6, 74), (8, 72), (12, 74), (16, 77), (22, 76), (24, 72), (28, 69), (32, 72), (36, 74),
     (40, 76), (46, '==='), (48, 79), (52, 77), (56, 76), (60, 74)]
B = [(0, 81), (4, 79), (8, 76), (12, 79), (16, 77), (20, 76), (24, 77), (28, 81), (32, 79), (38, 76),
     (40, 72), (44, 74), (48, 74), (50, 76), (52, 79), (56, 74), (62, '===')]

patterns = [
    pattern(drums=False, bass=False, arp=True, pad=True),            # 0 intro: arpeggio and pad
    pattern(drums=True, bass=True, arp=True, pad=True, fill=True),   # 1 the beat comes in
    pattern(lead=A),                                                 # 2 melody A
    pattern(lead=B, fill=True),                                      # 3 melody B
    pattern(drums=False, bass=True, arp=False, pad=True, lead=A[:8]),  # 4 break
]
song = {"Format": "AmosTracker", "Version": 1, "Title": "Nova Rainbow", "Speed": 6, "Tempo": 128,
        "Channels": 8, "Instruments": instruments, "Order": [0, 1, 2, 3, 2, 3, 4, 1, 2, 3],
        "Patterns": patterns}
json.dump(song, open('demo.amostrk', 'w'), indent=1)
print('demo.amostrk written')
