# Writes christmas.amostrk, the Christmas demo's music, and the christmas.n68s made from it:
#   python3 tools/assets/examples/asm/christmas/make_song.py
#
# Four old tunes that belong to everyone, arranged here: Silent Night (Gruber, 1818), O Tannenbaum, We Wish You a Merry
# Christmas and Jingle Bells (Pierpont, 1857). A beat is four rows; each beat has the marker S01, a bar's first S02, and the
# demo's lights go by them.
import json, os, subprocess
root = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', '..', '..', '..'))
out = os.path.join(root, 'HD', 'examples', 'asm', 'christmas')
library = os.path.join(root, 'src', 'Nova68.Editor', 'Assets', 'Instruments')
NAMES = ['C-', 'C#', 'D-', 'D#', 'E-', 'F-', 'F#', 'G-', 'G#', 'A-', 'A#', 'B-']
C4, D4, E4, F4, G4, A4, B4, C5, D5, E5, F5, G5, A5 = 60, 62, 64, 65, 67, 69, 71, 72, 74, 76, 77, 79, 81
REST = None
def lib(path, **more): return {**json.load(open(os.path.join(library, path + '.amosinst'))), **more}
instruments = [
    lib('Pluck/Music Box', Volume=.21, EchoMix=30, EchoSyncRows=3, EchoFeedback=35),
    lib('Brass & Strings/Flute', Volume=.13, EchoMix=20, EchoSyncRows=4, EchoFeedback=30),
    lib('Keys/Toy Piano', Volume=.16, Pan=15),
    lib('Pluck/Harp', Volume=.15, Pan=-25, EchoMix=25, EchoSyncRows=3, EchoFeedback=30),
    lib('Pad/Glass Pad', Volume=.055),
    lib('Pad/Warm Pad', Volume=.035, Cutoff=900),
    {"Name": "Soft Bass", "Wave": "Triangle", "Volume": .2, "Attack": 4, "Decay": 500, "Sustain": 40, "Release": 200, "Filter": "Low", "Cutoff": 700, "Resonance": 5},
    {"Name": "Sleigh Bells", "Wave": "Noise", "Volume": .045, "Attack": 1, "Decay": 110, "Sustain": 0, "Release": 70, "Filter": "High", "Cutoff": 9000, "Resonance": 30, "Pan": 20},
    {"Name": "Church Bell", "Wave": "Sine", "Volume": .1, "Attack": 1, "Decay": 2600, "Sustain": 0, "Release": 1500, "Osc2Wave": "Sine", "Osc2Semitones": 19, "Osc2Detune": 12, "Osc2Mix": 35, "EchoMix": 40, "EchoSyncRows": 6, "EchoFeedback": 40},
]
BOX, FLUTE, TOY, HARP, GLASS, WARM, BASS, SLEIGH, BELL = range(1, 10)
MAJOR, MINOR, SEVENTH = (0, 4, 7), (0, 3, 7), (0, 4, 10)
CHORD = {'C': (48, MAJOR), 'F': (53, MAJOR), 'G': (43, MAJOR), 'G7': (43, SEVENTH), 'Am': (45, MINOR), 'Dm': (50, MINOR), 'D': (50, MAJOR), 'E': (52, MAJOR), 'Em': (52, MINOR)}

rows = []                                                                               # all of the song's, nine channels
def cell(n, ins, vol=None, fx=None):
    name = '---' if n is None else n if isinstance(n, str) else NAMES[n % 12] + str(n // 12 - 1)
    return f"{name} {f'{ins:02X}' if ins else '..'} {f'{vol:02X}' if vol is not None else '..'} {fx or '...'}"
EMPTY = cell(None, 0)

def part(tune, chords, beats, tempo, lead, second, style, pickup=0, bells=0):
    """A tune, (note, rows) one after another, over a chord a bar: lead and second are (instrument, transposed, volume)."""
    bar, at = beats * 4, len(rows)
    for _ in range(len(chords) * bar): rows.append([EMPTY] * 9)
    end = len(rows)
    def put(r, ch, n, ins, vol=None):
        if at <= r < end: rows[r][ch] = cell(n, ins, vol)
    tones = lambda name: [(CHORD[name][0] + i) % 12 for i in CHORD[name][1]]
    r = at - pickup
    for n, long in tune:
        if n is not None and r >= at:
            put(r, 0, n + lead[1], lead[0], lead[2])
            if second:
                under = n - 3                                                           # the chord's note next under the tune's
                have = tones(chords[(r - at) // bar])
                while under % 12 not in have: under -= 1
                put(r, 1, (under if second[1] < 90 else n) + second[1] % 90, second[0], second[2])
        r += long
    for b, name in enumerate(chords):
        root_note, kind = CHORD[name]
        first = at + b * bar
        chord = [root_note + 12 + i for i in kind]
        low = root_note - 12 if root_note > 47 else root_note
        if style != 'jingle' and (b == 0 or chords[b - 1] != name or b % 4 == 0):
            for i, n in enumerate(chord): put(first, 2 + i, n, GLASS if style == 'quiet' else WARM)
        if style == 'quiet':
            put(first, 5, low, BASS, 0x30)
            up = [chord[0], chord[1], chord[2], chord[0] + 12, chord[2], chord[1]]
            for i in range(bar // 2): put(first + i * 2, 6, up[i % 6], HARP, 0x34 if i == 0 else 0x22)
        elif style == 'waltz':
            put(first, 5, low, BASS, 0x38)
            for i in range(1, beats):
                put(first + i * 4, 6, chord[1], HARP, 0x2C); put(first + i * 4 + 1, 6, chord[2], HARP, 0x24)
            if bells:
                for i in range(beats): put(first + i * 4, 7, 72, SLEIGH, 0x40 if i == 0 else 0x24)
        else:
            put(first, 5, low, BASS, 0x40); put(first + 8, 5, low + 7, BASS, 0x34)
            for i in (4, 12):
                for k, n in enumerate(chord): put(first + i, 2 + k, n + 12, HARP, 0x20)
            for i in range(0, 16, 2): put(first + i, 7, 72, SLEIGH, 0x40 if i % 8 == 0 else 0x2C if i % 4 == 0 else 0x16)
        for i in range(beats):                                                          # the beat, for the lights
            c = rows[first + i * 4][7].split(' '); rows[first + i * 4][7] = ' '.join(c[:3] + ['S02' if i == 0 else 'S01'])
        if bells and b % bells == 0: put(first, 8, chord[0] + 24, BELL, 0x28)
    c = rows[at][8].split(' '); rows[at][8] = ' '.join(c[:3] + [f'F{tempo:02X}'])
    cuts.append((at, end, bar))
cuts = []

silent = [(G4, 6), (A4, 2), (G4, 4), (E4, 12)] * 2 + [(D5, 8), (D5, 4), (B4, 12), (C5, 8), (C5, 4), (G4, 12)] \
    + [(A4, 8), (A4, 4), (C5, 6), (B4, 2), (A4, 4), (G4, 6), (A4, 2), (G4, 4), (E4, 12)] * 2 \
    + [(D5, 8), (D5, 4), (F5, 6), (D5, 2), (B4, 4), (C5, 12), (E5, 12), (C5, 4), (G4, 4), (E4, 4), (G4, 6), (F4, 2), (D4, 4), (C4, 24)]
silent_chords = 'C C C C G G C C F F C C F F C C G G7 C C C G7 C C'.split()
fir = [(C5, 3), (C5, 1), (C5, 6), (D5, 2), (E5, 3), (E5, 1), (E5, 6), (E5, 2), (D5, 2), (E5, 2), (F5, 4), (B4, 4), (D5, 4), (C5, 4)]
tannenbaum = [(G4, 4)] + fir + [(G4, 4)] + fir + [(REST, 2), (G5, 2)] \
    + [(G5, 2), (E5, 2), (A5, 6), (G5, 2), (G5, 4), (F5, 4), (REST, 2), (F5, 2), (F5, 2), (D5, 2), (G5, 6), (F5, 2), (F5, 4), (E5, 4), (G4, 4)] + fir + [(REST, 4)]
wish = [(C5, 4), (C5, 2), (D5, 2), (C5, 2), (B4, 2), (A4, 4), (A4, 4), (A4, 4), (D5, 4), (D5, 2), (E5, 2), (D5, 2), (C5, 2), (B4, 4), (G4, 4), (G4, 4),
        (E5, 4), (E5, 2), (F5, 2), (E5, 2), (D5, 2), (C5, 4), (A4, 4), (G4, 2), (G4, 2), (A4, 4), (D5, 4), (B4, 4), (C5, 8), (G4, 4)]
tidings = [(C5, 4), (C5, 4), (C5, 4), (B4, 8), (B4, 4), (C5, 4), (B4, 4), (A4, 4), (G4, 8), (D5, 4), (E5, 4), (D5, 4), (C5, 4), (G5, 4), (G4, 4), (G4, 2), (G4, 2),
           (A4, 4), (D5, 4), (B4, 4), (C5, 8), (G4, 4)]
wish_chords = 'C F D G E Am G7 C'.split()
sleigh = [(G4, 4), (E5, 4), (D5, 4), (C5, 4), (G4, 12), (G4, 2), (G4, 2), (G4, 4), (E5, 4), (D5, 4), (C5, 4), (A4, 16), (A4, 4), (F5, 4), (E5, 4), (D5, 4), (B4, 16),
          (G5, 4), (G5, 4), (F5, 4), (D5, 4), (E5, 16), (G4, 4), (E5, 4), (D5, 4), (C5, 4), (G4, 16), (G4, 4), (E5, 4), (D5, 4), (C5, 4), (A4, 12), (A4, 4),
          (A4, 4), (F5, 4), (E5, 4), (D5, 4), (G5, 4), (G5, 4), (G5, 4), (G5, 4), (A5, 4), (G5, 4), (F5, 4), (D5, 4), (C5, 8), (G5, 8)]
jingle = [(E5, 4), (E5, 4), (E5, 8), (E5, 4), (E5, 4), (E5, 8), (E5, 4), (G5, 4), (C5, 6), (D5, 2), (E5, 16),
          (F5, 4), (F5, 4), (F5, 6), (F5, 2), (F5, 4), (E5, 4), (E5, 4), (E5, 2), (E5, 2)]
bells = jingle + [(E5, 4), (D5, 4), (D5, 4), (E5, 4), (D5, 8), (G5, 8)] + jingle + [(G5, 4), (G5, 4), (F5, 4), (D5, 4), (C5, 16)]

part([], 'C C F G7'.split(), 3, 92, (BOX, 12, 0x30), None, 'quiet')
part(silent, silent_chords, 3, 92, (BOX, 12, 0x38), (BOX, 0, 0x1C), 'quiet', bells=8)
part(tannenbaum, 'C C G7 C C C G7 C C F G7 C C C G7 C'.split(), 3, 104, (FLUTE, 0, 0x3C), (TOY, 90 + 12, 0x20), 'waltz', pickup=4)
part([(G4, 4)] + wish + tidings + wish[:-1], wish_chords + 'C G Am G C C G7 C'.split() + wish_chords, 3, 168, (TOY, 12, 0x34), (BOX, 0, 0x24), 'waltz', pickup=4, bells=4)
part(sleigh, 'C C C F Dm G G7 C C C C F Dm G G7 C'.split(), 4, 196, (TOY, 12, 0x30), (BOX, 0, 0x24), 'jingle')
part(bells, 'C C C C F C D G C C C C F C G7 C'.split(), 4, 196, (BOX, 12, 0x38), (TOY, 0, 0x28), 'jingle', bells=4)

patterns = []
for at, end, bar in cuts:                                                               # four bars a pattern
    for r in range(at, end, bar * 4): patterns.append(['|'.join(row) for row in rows[r:min(end, r + bar * 4)]])
song = {"Format": "AmosTracker", "Version": 1, "Title": "Christmas", "Speed": 6, "Tempo": 92, "Channels": 9, "Instruments": instruments, "Order": list(range(len(patterns))), "Patterns": patterns}
path = os.path.join(out, 'christmas.amostrk')
json.dump(song, open(path, 'w'), indent=1)
subprocess.run(['dotnet', 'run', '--project', os.path.join(root, 'src', 'Nova68.Convert'), '--', path], check=True)
print(f'{len(patterns)} patterns, {len(rows)} rows')
