# Writes echovalley.amostrk, the demo's song, the echovalley.n68s made from it, and parts.i, where its parts begin:
#   python3 tools/assets/examples/asm/echovalley/make_song.py
#
# The picture goes with it (ROM_MUSICSYNC): the kick (the kit's pad 1) sends a wave through the ground, the snare (pad 3)
# shakes the camera, the arpeggio lights the villages; and the markers, the effect Sxx: S01 the valley at dusk, S02 at
# night, S03 the cave, S04 the light at its end, S05 the city, S06 its dawn, S07 the sea, S08 night there, S2F no text, S30 – S34 the
# end's texts, S10 the title there, S11 away, S20 fading to black, S21 to light.
import json, os, subprocess
root = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', '..', '..', '..'))
out = os.path.join(root, 'HD', 'examples', 'asm', 'echovalley')

NOTES = ['C-', 'C#', 'D-', 'D#', 'E-', 'F-', 'F#', 'G-', 'G#', 'A-', 'A#', 'B-']
def note(n): return NOTES[n % 12] + str(n // 12 - 1)
def cell(n=None, ins=0, vol=None, fx=None, fx2=None):
    s = (note(n) if isinstance(n, int) else (n or '---')) + ' ' + (f'{ins:02X} ' if ins else '.. ') + (f'{vol:02X} ' if vol is not None else '.. ') + (fx or '...')
    return s + (' ' + fx2 if fx2 else '')
EMPTY = cell()

PAD, BASS, ARP, LEAD, KIT, BELL = 1, 2, 3, 4, 5, 6
kit = json.load(open(os.path.join(root, 'src', 'Nova68.Editor', 'Assets', 'Instruments', 'Kits', '808 Style.amosinst')))
instruments = [
    {"Name": "Dusk Pad", "Wave": "Sawtooth", "Volume": 0.045, "Attack": 700, "Decay": 0, "Sustain": 100, "Release": 1600,
     "Osc2Wave": "Sawtooth", "Osc2Detune": 11, "Osc2Mix": 50, "Filter": "Low", "Cutoff": 1100, "Resonance": 10,
     "Lfo1": {"Target": "Cutoff", "Shape": "Sine", "Depth": 30, "Rate": 0.12, "SyncRows": 0, "Delay": 0, "Retrigger": False}},
    {"Name": "River Bass", "Wave": "Sawtooth", "Volume": 0.17, "Attack": 2, "Decay": 260, "Sustain": 45, "Release": 90,
     "Filter": "Low", "Cutoff": 260, "Resonance": 35, "FilterEnvDepth": 1100, "FilterEnvAttack": 1, "FilterEnvDecay": 220,
     "Osc2Wave": "Square", "Osc2Semitones": -12, "Osc2Mix": 45},
    {"Name": "Lantern Arp", "Wave": "Triangle", "Volume": 0.085, "Attack": 1, "Decay": 240, "Sustain": 0, "Release": 160,
     "Osc2Wave": "Pulse", "Osc2Semitones": 12, "Osc2Mix": 25, "Pan": -30, "EchoMix": 45, "EchoSyncRows": 3, "EchoFeedback": 55},
    {"Name": "Far Lead", "Wave": "Sawtooth", "Volume": 0.075, "Attack": 40, "Decay": 300, "Sustain": 75, "Release": 500,
     "Osc2Wave": "Square", "Osc2Detune": 8, "Osc2Mix": 45, "Filter": "Low", "Cutoff": 2400, "Resonance": 12, "Pan": 15,
     "Lfo1": {"Target": "Pitch", "Shape": "Sine", "Depth": 14, "Rate": 5.2, "SyncRows": 0, "Delay": 320, "Retrigger": True},
     "EchoMix": 40, "EchoSyncRows": 3, "EchoFeedback": 45},
    kit,
    {"Name": "Night Bell", "Wave": "Sine", "Volume": 0.1, "Attack": 1, "Decay": 1400, "Sustain": 0, "Release": 900,
     "Osc2Wave": "Sine", "Osc2Semitones": 19, "Osc2Mix": 25, "Pan": 25, "EchoMix": 50, "EchoSyncRows": 6, "EchoFeedback": 50},
]

# F minor: Fm – Db – Ab – Eb, a bar each (16 rows)
CHORDS = [(41, (0, 3, 7, 12)), (37, (0, 4, 7, 12)), (44, (0, 4, 7, 12)), (39, (0, 4, 7, 12))]
ROWS = 64
BD, RS, SD, CP, LT, CH, MT, OH, CY, HT = 36, 37, 38, 39, 41, 42, 45, 46, 49, 50                                    # the kit's pads 1, 2, 3, 4, 6, 7, 10, 11, 14, 15
ARPS = [0, 2, 3, 1, 2, 3, 0, 1]

def pattern(drums=0, bass=0, arp=0, lead=None, bell=None, marks={}, fill=False, crash=False, cave=0):
    rows = [[EMPTY] * 9 for _ in range(ROWS)]
    for r in range(ROWS):
        root_note, chord = CHORDS[r // 16]
        step = r % 16
        if step == 0:                                                                                                  # the pad: two notes and the root
            for c, k in enumerate((0, 1, 2)): rows[r][c] = cell(root_note + 12 + chord[k], PAD)
        if cave and step % 2 == 0 and (cave > 1 or step % 4 == 0) and not (drums > 2 and step % 4 == 0):              # the cave: a bass that drives on (between the kicks)
            rows[r][3] = cell(root_note - 12 + (12 if step in (6, 12) else 0), BASS, 0x40 if step % 4 == 0 else 0x2C)
        elif bass and step in ((0, 6, 8, 14) if bass > 1 else (0,)):
            rows[r][3] = cell(root_note - 12 + (12 if step == 14 else 0), BASS)
        every = {0: 99, 1: 2, 2: 1, 'few': 8, 'some': 4}[arp]                                                          # (rows from note to note)
        if step % every == 0:
            rows[r][4] = cell(root_note + 24 + chord[ARPS[r // every % 8]], ARP, 0x40 if step % 4 == 0 else 0x28)
        if drums:
            if step == 0 or (drums == 2 and step == 10): rows[r][5] = cell(BD, KIT)
            if drums > 2 and step % 4 == 0: rows[r][5] = cell(BD, KIT, 0x20 if step == 8 else 0x2C)                         # (with the snare: softer)
            if cave and step in (3, 6, 11): rows[r][6] = cell({3: MT, 6: LT, 11: HT}[step], KIT, 0x28)
            if step == 8 or (fill and r >= 60 and r % 2 == 0): rows[r][6] = cell(SD, KIT, 0x40 if step == 8 else 0x30)
            if drums > 1 and step % 2 == 0: rows[r][7] = cell(OH if step == 14 else CH, KIT, 0x28 if step % 4 == 0 else 0x14)
    if crash: rows[0][7] = cell(CY, KIT, 0x30)
    for r, n in lead or []: rows[r][8] = cell(n, LEAD) if n != '===' else '=== .. .. ...'
    for r, n in bell or []: rows[r][8] = cell(n, BELL)
    for r, m in marks.items():                                                                                         # (a marker beside what is there)
        c = rows[r][0].split(' ')
        rows[r][0] = ' '.join(c[:3] + [m])
    return ['|'.join(row) for row in rows]

A = [(0, 72), (6, 75), (8, 77), (14, 75), (16, 73), (24, 68), (30, 70), (32, 72), (38, 75), (40, 80), (46, 79), (48, 75), (56, 70), (60, '===')]
B = [(0, 80), (6, 79), (8, 77), (12, 75), (16, 77), (22, 80), (24, 82), (28, 80), (32, 84), (38, 82), (40, 80), (44, 75), (48, 79), (54, 77), (56, 75), (62, '===')]
N = [(0, 84), (6, 80), (12, 77), (16, 85), (22, 80), (32, 84), (38, 80), (44, 75), (48, 82), (54, 79)]

patterns = [
    pattern(arp=1, marks={0: 'S01', 16: 'S10'}),                    # 0 the sun, the title
    pattern(arp=1, bass=1, marks={48: 'S11'}),                      # 1 the river
    pattern(arp=2, bass=2, drums=1, crash=True),                    # 2 the ground moves
    pattern(arp=2, bass=2, drums=2, lead=A, marks={0: 'S01'}),      # 3
    pattern(arp=2, bass=2, drums=2, lead=B, fill=True),             # 4
    pattern(arp=1, bell=N, marks={0: 'S02'}),                       # 5 night, the villages
    pattern(arp=2, bass=1, bell=N, drums=1),                        # 6
    pattern(arp=2, bass=2, drums=2, lead=A, crash=True, marks={54: 'S20'}),   # 7 night, all of it; into the dark
    pattern(arp=1, cave=1, marks={0: 'S03'}),                       # 8 the cave
    pattern(arp=2, cave=2, drums=1, crash=True),                    # 9
    pattern(arp=2, cave=2, drums=3, bell=N, fill=True, marks={16: 'S04', 54: 'S21'}),   # 10 light ahead
    pattern(arp=2, bass=2, drums=2, lead=B, crash=True, marks={0: 'S01', 54: 'S20'}),    # 11 and out in the evening
    pattern(arp='few', marks={0: 'S05'}),                           # 12 the city: a note, and some of its windows are lit
    pattern(arp='some', bass=1, bell=N),                            # 13
    pattern(arp=1, bass=1, bell=N, drums=1),                        # 14 up over the roofs
    pattern(arp=1, bass=2, drums=2, lead=A, crash=True, marks={16: 'S06', 54: 'S21'}),   # 15 dawn
    pattern(arp='few', bell=N, marks={0: 'S07', 12: 'S30', 60: 'S2F'}),                    # 16 the sea, the sun going down
    pattern(arp='some', bass=1, bell=N, marks={8: 'S31', 60: 'S2F'}),                      # 17
    pattern(arp=1, bass=1, lead=A, drums=1, marks={8: 'S32', 60: 'S2F'}),                  # 18
    pattern(arp='some', bass=1, lead=B, marks={0: 'S08', 8: 'S33', 60: 'S2F'}),            # 19 night
    pattern(arp='few', bell=N, marks={8: 'S34', 44: 'S2F', 48: 'S20'}),                    # 20
]
song = {"Format": "AmosTracker", "Version": 1, "Title": "Echo Valley", "Speed": 6, "Tempo": 128, "Channels": 9,
        "Instruments": instruments, "Order": list(range(len(patterns))), "Patterns": patterns}
PARTS = {'NIGHT': 5, 'CAVE': 8, 'CITY': 12, 'SEA': 16}                                    # (where Space goes: a place in the order each)
with open(os.path.join(out, 'parts.i'), 'w') as f:
    f.write('; made by tools/assets/examples/asm/echovalley/make_song.py\n')
    for name, at in PARTS.items(): f.write(f'{"PART_" + name:<16}equ     {at}\n')
path = os.path.join(out, 'echovalley.amostrk')
json.dump(song, open(path, 'w'), indent=1)
subprocess.run(['dotnet', 'run', '--project', os.path.join(root, 'src', 'Nova68.Convert'), '--', path], check=True)
