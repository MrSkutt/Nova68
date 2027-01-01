#!/usr/bin/env python3
"""Writes orbs.amostrk, the tune of the balls' demo, in AMOS Like Basic's tracker format, and the converted orbs.n68s:
    python3 tools/assets/examples/asm/orbs/make_song.py [another folder]

A slow tune in D minor for balls that turn in space: strings under everything, chords played as arpeggios, a bass whose filter
opens and shuts, and a lead that glides from note to note. It goes round D minor, B flat, F and C, out over G minor to A, and back.
The kick is the first instrument: the demo asks for its strokes (MusicSync), and the balls swell a little at each.

A tune is written as notes with how many rows they last: "A5.3 C6.3 -.2" (- is a rest). ~ before a note slides to it from the
one before.
"""
import json, subprocess, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[5]
OUT = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / 'HD/examples/asm/orbs'
NOTES = ['C-', 'C#', 'D-', 'D#', 'E-', 'F-', 'F#', 'G-', 'G#', 'A-', 'A#', 'B-']
STEP = {'C': 0, 'D': 2, 'E': 4, 'F': 5, 'G': 7, 'A': 9, 'B': 11}
EMPTY, OFF, ROWS = '--- .. .. ...', '=== .. .. ...', 64
def cell(n, ins, vol=None, fx=None): return f"{NOTES[n % 12]}{n // 12 - 1} {ins:02X} {'..' if vol is None else f'{vol:02X}'} {fx or '...'}"
def only(fx, vol=None): return f"--- .. {'..' if vol is None else f'{vol:02X}'} {fx}"
def midi(name):
    n = STEP[name[0]] + {'b': -1, '#': 1}.get(name[1], 0)
    return n + 12 * (int(name[-1]) + 1)

KICK, SNARE, HAT, OPEN, BASS, ARP, LEAD, SECOND, PAD, SWEEP, CRASH = range(1, 12)
VIB = lambda depth, rate, delay: {"Target": "Pitch", "Shape": "Sine", "Depth": depth, "Rate": rate, "SyncRows": 0, "Delay": delay, "Retrigger": True}
instruments = [
    {"Name": "Kick", "Wave": "Sine", "Volume": 0.30, "Attack": 0, "Decay": 170, "Sustain": 0, "Release": 40, "Table": ["+31", "+19", "+10", "+5", "+2", "+1", "0"]},
    {"Name": "Snare", "Wave": "Noise", "Volume": 0.15, "Attack": 0, "Decay": 140, "Sustain": 0, "Release": 60, "Filter": "Band", "Cutoff": 2100,
     "Resonance": 20, "Osc2Wave": "Triangle", "Osc2Semitones": 0, "Osc2Mix": 35, "Pan": 5, "ReverbSend": 14},
    {"Name": "Hat", "Wave": "Noise", "Volume": 0.040, "Attack": 0, "Decay": 32, "Sustain": 0, "Release": 20, "Filter": "High", "Cutoff": 8800, "Pan": 28, "Choke": 1},
    {"Name": "Open Hat", "Wave": "Noise", "Volume": 0.042, "Attack": 0, "Decay": 210, "Sustain": 0, "Release": 60, "Filter": "High", "Cutoff": 7600, "Pan": 28, "Choke": 1},
    {"Name": "Running Bass", "Wave": "Pulse", "PulseWidth": 38, "PwmDepth": 22, "PwmRate": 0.7, "Volume": 0.17, "Attack": 1, "Decay": 130, "Sustain": 40,
     "Release": 35, "Osc2Wave": "Sawtooth", "Osc2Semitones": -12, "Osc2Mix": 42, "Filter": "Low", "Cutoff": 480, "Resonance": 46, "FilterEnvDepth": 1500,
     "FilterEnvAttack": 1, "FilterEnvDecay": 90},
    {"Name": "Arpeggio", "Wave": "Pulse", "PulseWidth": 25, "PwmDepth": 18, "PwmRate": 1.6, "Volume": 0.050, "Attack": 1, "Decay": 260, "Sustain": 45, "Release": 60,
     "Pan": 36, "EchoMix": 22, "EchoSyncRows": 3, "EchoFeedback": 35},
    {"Name": "Lead", "Wave": "Pulse", "PulseWidth": 42, "PwmDepth": 30, "PwmRate": 1.1, "Volume": 0.105, "Attack": 2, "Decay": 320, "Sustain": 72, "Release": 110,
     "Osc2Wave": "Sawtooth", "Osc2Detune": 9, "Osc2Mix": 34, "Filter": "Low", "Cutoff": 5200, "Resonance": 10, "Lfo1": VIB(16, 6.2, 220),
     "EchoMix": 22, "EchoSyncRows": 3, "EchoFeedback": 36, "ReverbSend": 10},
    {"Name": "Second", "Wave": "Pulse", "PulseWidth": 22, "PwmDepth": 12, "PwmRate": 1.9, "Volume": 0.060, "Attack": 3, "Decay": 280, "Sustain": 65, "Release": 120,
     "Filter": "Low", "Cutoff": 3400, "Pan": -24, "Lfo1": VIB(12, 5.4, 260), "EchoMix": 20, "EchoSyncRows": 4, "EchoFeedback": 30},
    {"Name": "Strings", "Wave": "Sawtooth", "Volume": 0.028, "Attack": 420, "Decay": 0, "Sustain": 100, "Release": 700, "Osc2Wave": "Sawtooth", "Osc2Detune": 13,
     "Osc2Mix": 50, "Filter": "Low", "Cutoff": 1500, "ReverbSend": 40},
    {"Name": "Riser", "Wave": "Noise", "Volume": 0.085, "Attack": 1600, "Decay": 0, "Sustain": 100, "Release": 60, "Filter": "Band", "Cutoff": 500, "Resonance": 46,
     "FilterEnvDepth": 6200, "FilterEnvAttack": 1700, "FilterEnvDecay": 200},
    {"Name": "Crash", "Wave": "Noise", "Volume": 0.085, "Attack": 0, "Decay": 1300, "Sustain": 0, "Release": 400, "Filter": "High", "Cutoff": 4300, "Pan": -14, "ReverbSend": 20},
]
MINOR, MAJOR = 'J37', 'J47'
# a chord: its root for the bass, and the arpeggio that makes it
DM, BB, F, C, GM, A = (38, MINOR), (34, MAJOR), (41, MAJOR), (36, MAJOR), (43, MINOR), (45, MAJOR)

def tune(rows, ch, text, ins, vol=None, shift=0, slide='330'):
    """The notes of text on a channel from its first row, each with its length."""
    r = 0
    for word in text.split():
        if word == '|':
            assert r % 16 == 0, (text, r)
            continue
        name, n = word.rsplit('.', 1)
        n, to = int(n), name.startswith('~')
        if name == '-': rows[r][ch] = OFF
        else:
            note = midi(name.lstrip('~')) + shift
            rows[r][ch] = cell(note, ins, vol, slide if to else None)
            if to and n > 1: rows[r + 1][ch] = only('300')              # (it has two rows to get there)
        r += n
    assert r == ROWS, (text, r)

def pattern(chords, bass='run', drums='full', arp=None, lead=None, second=None, shift2=0, pad=False, crash=False, riser=False, fill=False, sweep=None):
    rows = [[EMPTY] * 8 for _ in range(ROWS)]
    for r in range(ROWS):
        (root, chord), s = chords[r // 16], r % 16
        if drums == 'full':
            if s in (0, 6, 8, 11) if r // 16 % 2 else s in (0, 6, 8): rows[r][0] = cell(36, KICK)
            if s in (4, 12): rows[r][6] = cell(54, SNARE)
            if r % 2 == 0: rows[r][1] = cell(84, OPEN if s in (6, 14) else HAT, None if s % 4 == 2 else 0x24)
            elif s in (3, 13): rows[r][1] = cell(84, HAT, 0x14)
        elif drums == 'kick':
            if s % 4 == 0: rows[r][0] = cell(36, KICK)
            if s % 4 == 2: rows[r][1] = cell(84, HAT)
        if fill and r >= 52 and r % 2 == 0 or fill and r >= 60: rows[r][6] = cell(54 + (r - 52) // 3, SNARE, 0x18 + (r - 52) * 3)
        # the bass: sixteenths on the root, up an octave off the beat, a fifth and a seventh to lead on
        if bass == 'run':
            up = {2: 12, 5: 12, 7: 7, 10: 12, 13: 12, 14: 10, 15: 12}.get(s, 0)
            rows[r][2] = cell(root + up, BASS, 0x40 if s % 4 == 0 else 0x32 if up else 0x28)
        elif bass == 'pulse' and s % 2 == 0: rows[r][2] = cell(root, BASS, 0x40 if s % 8 == 0 else 0x28)
        elif bass == 'long' and s in (0, 10): rows[r][2] = cell(root, BASS, 0x34 if s == 0 else 0x24)
        if arp == 'beat' and s in (0, 3, 6, 10, 12): rows[r][3] = cell(root + 24, ARP, 0x40 if s == 0 else 0x30, chord)
        elif arp == 'run' and r % 2 == 0: rows[r][3] = cell(root + 24 + (12 if s % 8 == 4 else 0), ARP, 0x3C if s % 4 == 0 else 0x24, chord)
        if pad and s == 0: rows[r][7] = cell(root + 12 + (12 if root < 41 else 0), PAD, None, chord)
        if riser and r == 40: rows[r][7] = cell(60, SWEEP)
    if sweep:                                                           # the bass's filter from here to there over the pattern
        a, b = sweep
        for r in range(ROWS):
            note = rows[r][2]
            if note != EMPTY: rows[r][2] = note[:-3] + f'G{a + (b - a) * r // (ROWS - 1):02X}'
    if lead: tune(rows, 4, lead, LEAD)
    if second: tune(rows, 5, second, SECOND, shift=shift2)
    if crash: rows[0][7] = cell(72, CRASH)
    return ['|'.join(row) for row in rows]

GLIDE = ("D5.6 F5.2 A5.4 ~D6.4 | D6.6 Bb5.2 F5.4 ~G5.4 | A5.6 C6.2 F6.4 ~E6.4 | E6.4 C6.4 ~G5.6 -.2")
GLIDE2 = ("F5.4 A5.4 D6.6 C6.2 | Bb5.4 D6.4 F6.6 D6.2 | C6.4 A5.4 F5.4 A5.4 | G5.4 E5.4 ~C5.6 -.2")
UNDER = ("D5.8 F5.8 | F5.8 Bb5.8 | A5.8 C5.8 | E5.8 ~E5.6 -.2")
RISE = ("G5.2 Bb5.2 D6.2 G6.2 ~F6.4 D6.4 | F6.2 D6.2 A5.2 D6.2 ~F6.4 A5.4 | Bb5.2 D6.2 F6.2 Bb6.2 ~A6.4 F6.4 | E6.4 C#6.4 ~A5.6 -.2")
RISE2 = ("Bb5.8 D6.4 G6.4 | A6.8 F6.4 D6.4 | D6.4 F6.4 Bb6.6 A6.2 | ~A6.6 E6.2 ~C#6.6 -.2")
FAR = ("-.4 A5.4 ~D6.8 | F6.12 D6.4 | C6.4 A5.4 F5.4 ~A5.4 | ~G5.14 -.2")
HOME, OUTWARD = [DM, BB, F, C], [GM, DM, BB, A]
song = [
    pattern(HOME, bass=None, drums=None, arp='beat', pad=True),                                         # 0 strings and chords
    pattern(HOME, bass='long', drums='kick', arp='beat', pad=True, lead=FAR, riser=True),               # 1 a kick, and a voice far off
    pattern(HOME, bass='pulse', drums='kick', arp='run', pad=True, lead=GLIDE, crash=True, sweep=(70, 150)),   # 2 the tune
    pattern(HOME, bass='pulse', drums='kick', arp='run', pad=True, lead=GLIDE2, second=UNDER, sweep=(150, 110), fill=True),  # 3
    pattern(OUTWARD, lead=RISE, arp='run', pad=True, crash=True),                                       # 4 out
    pattern(OUTWARD, lead=RISE2, second=RISE, shift2=-12, arp='run', pad=True, fill=True),              # 5
    pattern(HOME, lead=GLIDE, second=GLIDE, shift2=-12, arp='run', pad=True, crash=True),               # 6 the tune, wide
    pattern(HOME, bass='long', drums=None, arp='beat', pad=True, lead=FAR),                             # 7 a breath
]
data = {"Format": "AmosTracker", "Version": 1, "Title": "Orbs", "Speed": 6, "Tempo": 118, "Channels": 8, "Instruments": instruments,
        "Order": [0, 1, 2, 3, 4, 5, 6, 3, 7, 1, 2, 3, 4, 5, 6], "Patterns": song}
(OUT / 'orbs.amostrk').write_text(json.dumps(data, indent=1))
subprocess.run(['dotnet', 'run', '--project', str(ROOT / 'src/Nova68.Convert'), '--', str(OUT / 'orbs.amostrk'), str(OUT / 'orbs.n68s')], check=True)
