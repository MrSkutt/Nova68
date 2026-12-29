#!/usr/bin/env python3
"""Writes title.amostrk and fight.amostrk, the game's music, in AMOS Like Basic's tracker format, and the converted .n68s:
    python3 tools/assets/examples/asm/threemoons/make_song.py [another folder]

Two pieces in D for a sound chip with everything a home computer's had and a little more. The title's is slow: a koto, a flute
and a drum by the water. The fight's runs: a bass in sixteenths whose filter opens and shuts, pulse waves that never stand still,
chords played as arpeggios a tick a note, and a lead that slides and shakes. Their tunes are in the scale of the koto, D E flat G A
B flat, until the fight's second part, which goes out into B flat major and back over A.

A tune is written as notes with how many rows they last: "A5.3 Bb5.3 -.2" (- is a rest). ~ before a note slides to it from the one
before, and a note of four rows or more is shaken towards its end.
"""
import json, subprocess, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[5]
OUT = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / 'HD/examples/asm/threemoons'
NOTES = ['C-', 'C#', 'D-', 'D#', 'E-', 'F-', 'F#', 'G-', 'G#', 'A-', 'A#', 'B-']
STEP = {'C': 0, 'D': 2, 'E': 4, 'F': 5, 'G': 7, 'A': 9, 'B': 11}
EMPTY, OFF, ROWS = '--- .. .. ...', '=== .. .. ...', 64
def cell(n, ins, vol=None, fx=None): return f"{NOTES[n % 12]}{n // 12 - 1} {ins:02X} {'..' if vol is None else f'{vol:02X}'} {fx or '...'}"
def only(fx, vol=None): return f"--- .. {'..' if vol is None else f'{vol:02X}'} {fx}"
def midi(name):
    n = STEP[name[0]] + {'b': -1, '#': 1}.get(name[1], 0)
    return n + 12 * (int(name[-1]) + 1)

KICK, SNARE, HAT, OPEN, TAIKO, GONG, BASS, ARP, KOTO, LEAD, SECOND, FLUTE, PAD, SWEEP, ZAP = range(1, 16)
VIB = lambda depth, rate, delay: {"Target": "Pitch", "Shape": "Sine", "Depth": depth, "Rate": rate, "SyncRows": 0, "Delay": delay, "Retrigger": True}
instruments = [
    {"Name": "Kick", "Wave": "Sine", "Volume": 0.30, "Attack": 0, "Decay": 170, "Sustain": 0, "Release": 40, "Table": ["+31", "+19", "+10", "+5", "+2", "+1", "0"]},
    {"Name": "Snare", "Wave": "Noise", "Volume": 0.15, "Attack": 0, "Decay": 140, "Sustain": 0, "Release": 60, "Filter": "Band", "Cutoff": 2100,
     "Resonance": 20, "Osc2Wave": "Triangle", "Osc2Semitones": 0, "Osc2Mix": 35, "Pan": 5, "ReverbSend": 14},
    {"Name": "Hat", "Wave": "Noise", "Volume": 0.040, "Attack": 0, "Decay": 32, "Sustain": 0, "Release": 20, "Filter": "High", "Cutoff": 8800, "Pan": 28, "Choke": 1},
    {"Name": "Open Hat", "Wave": "Noise", "Volume": 0.042, "Attack": 0, "Decay": 210, "Sustain": 0, "Release": 60, "Filter": "High", "Cutoff": 7600, "Pan": 28, "Choke": 1},
    {"Name": "Taiko", "Wave": "Sine", "Volume": 0.30, "Attack": 0, "Decay": 520, "Sustain": 0, "Release": 200, "Osc2Wave": "Noise", "Osc2Mix": 9,
     "Table": ["+9", "+5", "+3", "+1", "0"], "Pan": -12, "ReverbSend": 42},
    {"Name": "Gong", "Wave": "Sine", "Volume": 0.10, "Attack": 4, "Decay": 4200, "Sustain": 0, "Release": 2500, "Osc2Wave": "Square", "Osc2Semitones": 6.4,
     "Osc2Mode": "Ring", "Osc2Mix": 55, "Filter": "Low", "Cutoff": 1500, "ReverbSend": 60},
    {"Name": "Running Bass", "Wave": "Pulse", "PulseWidth": 38, "PwmDepth": 22, "PwmRate": 0.7, "Volume": 0.17, "Attack": 1, "Decay": 130, "Sustain": 40,
     "Release": 35, "Osc2Wave": "Sawtooth", "Osc2Semitones": -12, "Osc2Mix": 42, "Filter": "Low", "Cutoff": 480, "Resonance": 46, "FilterEnvDepth": 1500,
     "FilterEnvAttack": 1, "FilterEnvDecay": 90},
    {"Name": "Arpeggio", "Wave": "Pulse", "PulseWidth": 25, "PwmDepth": 18, "PwmRate": 1.6, "Volume": 0.046, "Attack": 1, "Decay": 260, "Sustain": 45, "Release": 60,
     "Pan": 36, "EchoMix": 22, "EchoSyncRows": 3, "EchoFeedback": 35},
    {"Name": "Koto", "Wave": "Triangle", "Volume": 0.15, "Attack": 0, "Decay": 520, "Sustain": 0, "Release": 260, "Osc2Wave": "Pulse", "Osc2Semitones": 12, "Osc2Mix": 26,
     "Filter": "Low", "Cutoff": 1100, "Resonance": 14, "FilterEnvDepth": 4200, "FilterEnvAttack": 0, "FilterEnvDecay": 110, "Table": ["+1", "0"], "Pan": -30,
     "ReverbSend": 26, "EchoMix": 24, "EchoSyncRows": 3, "EchoFeedback": 34},
    {"Name": "Lead", "Wave": "Pulse", "PulseWidth": 42, "PwmDepth": 30, "PwmRate": 1.1, "Volume": 0.105, "Attack": 2, "Decay": 320, "Sustain": 72, "Release": 110,
     "Osc2Wave": "Sawtooth", "Osc2Detune": 9, "Osc2Mix": 34, "Filter": "Low", "Cutoff": 5200, "Resonance": 10, "Lfo1": VIB(16, 6.2, 220),
     "EchoMix": 22, "EchoSyncRows": 3, "EchoFeedback": 36, "ReverbSend": 10},
    {"Name": "Second", "Wave": "Pulse", "PulseWidth": 22, "PwmDepth": 12, "PwmRate": 1.9, "Volume": 0.060, "Attack": 3, "Decay": 280, "Sustain": 65, "Release": 120,
     "Filter": "Low", "Cutoff": 3400, "Pan": 24, "Lfo1": VIB(12, 5.4, 260), "EchoMix": 20, "EchoSyncRows": 4, "EchoFeedback": 30},
    {"Name": "Flute", "Wave": "Triangle", "Volume": 0.17, "Attack": 70, "Decay": 400, "Sustain": 78, "Release": 260, "Osc2Wave": "Noise", "Osc2Mix": 5,
     "Filter": "Low", "Cutoff": 3000, "Pan": 10, "Lfo1": VIB(26, 4.8, 480), "ReverbSend": 52, "EchoMix": 18, "EchoSyncRows": 6, "EchoFeedback": 30},
    {"Name": "Strings", "Wave": "Sawtooth", "Volume": 0.026, "Attack": 420, "Decay": 0, "Sustain": 100, "Release": 700, "Osc2Wave": "Sawtooth", "Osc2Detune": 13,
     "Osc2Mix": 50, "Filter": "Low", "Cutoff": 1500, "ReverbSend": 40},
    {"Name": "Riser", "Wave": "Noise", "Volume": 0.085, "Attack": 1600, "Decay": 0, "Sustain": 100, "Release": 60, "Filter": "Band", "Cutoff": 500, "Resonance": 46,
     "FilterEnvDepth": 6200, "FilterEnvAttack": 1700, "FilterEnvDecay": 200},
    {"Name": "Crash", "Wave": "Noise", "Volume": 0.085, "Attack": 0, "Decay": 1300, "Sustain": 0, "Release": 400, "Filter": "High", "Cutoff": 4300, "Pan": -14, "ReverbSend": 20},
]
MINOR, MAJOR, FOURTH = 'J37', 'J47', 'J57'
# a chord: its root for the bass, and the arpeggio that makes it
DM, EB, GM, AM, A, BB, C, F, DS = (38, MINOR), (39, MAJOR), (43, MINOR), (45, MINOR), (45, MAJOR), (46, MAJOR), (36, MAJOR), (41, MAJOR), (38, FOURTH)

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

def pattern(chords, bass='run', drums='full', arp=None, koto=None, lead=None, second=None, shift2=0, flute=None, pad=False, crash=False, gong=False, riser=False, fill=False, sweep=None, taiko=()):
    rows = [[EMPTY] * 8 for _ in range(ROWS)]
    for r in range(ROWS):
        (root, chord), s = chords[r // 16], r % 16
        if drums == 'full':
            if s in (0, 6, 8, 11) if r // 16 % 2 else s in (0, 6, 8): rows[r][0] = cell(36, KICK)
            if s in (4, 12): rows[r][0] = cell(54, SNARE)
            if r % 2 == 0: rows[r][1] = cell(84, OPEN if s in (6, 14) else HAT, None if s % 4 == 2 else 0x24)
            elif s in (3, 13): rows[r][1] = cell(84, HAT, 0x14)
        elif drums == 'kick':
            if s % 4 == 0: rows[r][0] = cell(36, KICK)
            if s % 4 == 2: rows[r][1] = cell(84, HAT)
        if fill and r >= 52 and r % 2 == 0 or fill and r >= 60: rows[r][0] = cell(54 + (r - 52) // 3, SNARE, 0x18 + (r - 52) * 3)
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
        for r in range(0, ROWS, 1):
            note = rows[r][2]
            rows[r][2] = note[:-3] + f'G{a + (b - a) * r // (ROWS - 1):02X}'
    for r, v in taiko: rows[r][1] = cell(38, TAIKO, v)
    if koto: tune(rows, 4, koto, KOTO)
    if lead: tune(rows, 5, lead, LEAD)
    if second: tune(rows, 6, second, SECOND, shift=shift2)
    if flute: tune(rows, 5, flute, FLUTE, slide='312')
    if crash: rows[0][7] = cell(72, ZAP)
    if gong: rows[0][6] = cell(45, GONG)
    return ['|'.join(row) for row in rows]

def write(name, title, tempo, order, patterns):
    song = {"Format": "AmosTracker", "Version": 1, "Title": title, "Speed": 6, "Tempo": tempo, "Channels": 8, "Instruments": instruments, "Order": order, "Patterns": patterns}
    (OUT / f'{name}.amostrk').write_text(json.dumps(song, indent=1))
    subprocess.run(['dotnet', 'run', '--project', str(ROOT / 'src/Nova68.Convert'), '--', str(OUT / f'{name}.amostrk'), str(OUT / f'{name}.n68s')], check=True)

# --- The fight ---
RIFF = "D5.2 A4.1 Bb4.2 A4.1 D5.2 Eb5.2 D5.1 A4.2 G4.1 A4.2 | "
RIFF2 = "D5.2 A4.1 Bb4.2 A4.1 G5.2 Eb5.2 D5.1 Bb4.2 A4.1 G4.2 | "
STRIDE = ("A5.3 Bb5.3 A5.2 G5.2 A5.6 | D5.3 Eb5.3 D5.2 A4.6 G4.2 | A5.3 Bb5.3 D6.2 Bb5.2 A5.2 G5.4 | ~A5.10 -.2 G5.2 Eb5.2")
STRIDE2 = ("D5.3 Eb5.3 G5.2 A5.2 Bb5.6 | A5.3 G5.3 Eb5.2 D5.6 A4.2 | D6.3 Eb6.3 D6.2 Bb5.2 A5.2 G5.4 | Eb5.4 G5.4 ~D5.6 -.2")
OPENS = ("D5.6 F5.2 Bb5.4 A5.4 | G5.6 E5.2 C6.4 Bb5.4 | A5.6 F5.2 D6.4 C6.4 | ~A5.8 G5.2 F5.2 E5.2 D5.2")
OPENS2 = ("F5.6 G5.2 Bb5.4 D6.4 | E6.6 D6.2 C6.4 G5.4 | F6.4 E6.2 D6.2 C6.4 A5.4 | ~C#6.6 E6.2 ~A6.6 -.2")
UNDER = ("Bb4.6 D5.2 F5.4 F5.4 | E5.6 C5.2 G5.4 G5.4 | F5.6 D5.2 A5.4 A5.4 | F5.8 E5.2 D5.2 C5.2 A4.2")
UNDER2 = ("D5.6 E5.2 G5.4 Bb5.4 | C6.6 Bb5.2 G5.4 E5.4 | A5.4 C6.2 A5.2 A5.4 F5.4 | A5.6 C#6.2 E6.6 -.2")
SOLO = ("D6.1 Eb6.1 D6.1 A5.1 Bb5.1 A5.1 G5.1 Eb5.1 D5.2 G5.2 A5.4 | Bb5.1 A5.1 G5.1 A5.1 Bb5.1 D6.1 Eb6.2 ~G6.6 -.2 | "
        "A6.1 G6.1 Eb6.1 D6.1 G6.1 Eb6.1 D6.1 Bb5.1 Eb6.1 D6.1 Bb5.1 A5.1 D6.1 Bb5.1 A5.1 G5.1 | A5.2 ~Bb5.2 ~A5.4 D5.2 A5.2 D6.2 Eb6.2")
SOLO2 = ("F6.3 E6.1 D6.2 C6.2 Bb5.1 C6.1 D6.1 F6.1 ~G6.4 | E6.3 D6.1 C6.2 Bb5.2 G5.1 C6.1 E6.1 G6.1 ~Bb6.4 | "
         "A6.1 F6.1 D6.1 A5.1 F6.1 D6.1 A5.1 F5.1 D6.1 E6.1 F6.1 G6.1 A6.4 | C#6.2 E6.2 A6.2 G6.2 ~E6.2 ~C#6.2 A5.4")
FAR = ("-.4 D5.4 ~Eb5.4 ~D5.4 | A4.12 G4.4 | Bb4.4 A4.4 G4.4 ~Eb4.4 | ~D4.14 -.2")
DRUM = [(0, 64), (3, 34), (6, 48), (8, 58), (14, 40), (16, 64), (19, 34), (22, 48), (24, 58), (28, 40), (30, 50),
        (32, 64), (35, 34), (38, 48), (40, 58), (46, 40), (48, 64), (50, 44), (52, 54), (54, 44), (56, 64), (58, 50), (60, 64), (62, 64)]
HOME, WALK = [DM, DM, DM, DS], [DM, EB, GM, DM]
OUTWARD, BACK = [BB, C, DM, F], [BB, C, DM, A]
fight = [
    pattern(HOME, drums=None, sweep=(70, 150), taiko=DRUM, gong=True),                                                  # 0 the bass alone, with a drum
    pattern(HOME, drums='kick', koto=RIFF * 3 + RIFF2, sweep=(130, 175), riser=True, fill=True),                        # 1 and the koto
    pattern(HOME, koto=RIFF * 3 + RIFF2, arp='beat', crash=True),                                                       # 2 off
    pattern(WALK, lead=STRIDE, arp='beat', koto=RIFF * 3 + RIFF2),                                                      # 3 the tune
    pattern(WALK, lead=STRIDE2, arp='beat', koto=RIFF * 3 + RIFF2, fill=True),                                          # 4
    pattern(OUTWARD, lead=OPENS, second=UNDER, arp='run', crash=True),                                                  # 5 out
    pattern(BACK, lead=OPENS2, second=UNDER2, arp='run', fill=True),                                                    # 6 and back
    pattern([DM, EB, DM, DM], bass='long', drums=None, flute=FAR, pad=True, taiko=DRUM[:-6], gong=True),                # 7 the sea a while
    pattern([DM, DM, EB, A], bass='pulse', drums='kick', koto=RIFF * 3 + RIFF2, sweep=(90, 190), riser=True, fill=True),  # 8
    pattern(WALK, lead=SOLO, arp='run', crash=True),                                                                    # 9 fingers
    pattern(BACK, lead=SOLO2, arp='run', fill=True),                                                                    # 10
    pattern(WALK, lead=STRIDE, second=STRIDE, shift2=-12, arp='run', crash=True),                                       # 11 the tune, wide
]
write('fight', 'Three Moons: the fight', 138, [0, 1, 2, 3, 4, 5, 6, 3, 4, 7, 8, 9, 10, 11, 4, 5, 6], fight)

# --- The title ---
FALLS = ("D4.2 A4.2 D5.2 Eb5.2 D5.4 A4.4 | Bb4.2 A4.2 G4.2 A4.2 D4.8 | Eb4.2 Bb4.2 Eb5.2 G5.2 Eb5.4 Bb4.4 | A4.2 G4.2 Eb4.2 G4.2 D4.8")
FALLS2 = ("G4.2 D5.2 G5.2 A5.2 G5.4 D5.4 | Eb5.2 D5.2 Bb4.2 A4.2 G4.8 | A4.2 D5.2 A5.2 Bb5.2 A5.4 D5.4 | Eb5.2 D5.2 Bb4.2 G4.2 A4.8")
BREATH = ("A4.10 Bb4.2 ~A4.4 | G4.4 A4.4 ~D4.8 | Bb4.8 D5.4 ~Eb5.4 | ~D5.6 Bb4.2 ~A4.6 -.2")
BREATH2 = ("D5.8 Eb5.4 G5.4 | ~A5.12 G5.4 | Eb5.6 D5.2 Bb4.4 A4.4 | G4.4 ~A4.10 -.2")
SLOW, SLOW2 = [DM, DM, EB, DM], [GM, GM, DM, A]
BEAT = [(0, 56), (10, 26), (16, 44), (26, 26), (28, 34), (32, 56), (42, 26), (48, 44), (56, 30), (60, 38)]
title = [
    pattern(SLOW, bass=None, drums=None, koto=FALLS, pad=True, gong=True),
    pattern(SLOW, bass=None, drums=None, koto=FALLS, flute=BREATH, pad=True, taiko=BEAT),
    pattern(SLOW2, bass='long', drums=None, koto=FALLS2, flute=BREATH2, pad=True, taiko=BEAT),
    pattern(SLOW, bass='pulse', drums=None, koto=FALLS, arp='beat', pad=True, taiko=BEAT, sweep=(60, 130)),
    pattern(SLOW2, bass='pulse', drums=None, koto=FALLS2, lead=None, flute=BREATH2, arp='beat', pad=True, taiko=BEAT, sweep=(130, 70)),
]
write('title', 'Three Moons', 96, [0, 1, 2, 3, 4], title)
