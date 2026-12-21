# Writes the tracker's ready-made drum kits into its instrument library, Assets/Instruments/Kits:
#   python3 tools/assets/instruments/make_kits.py
#
# A kit is an instrument with up to 16 sounds (Nova68.Music.Kits): the note C-2 plays its first, C#2 its second and so
# on, laid out as General MIDI's drums (C-2 the kick, D-2 the snare, F#2 the closed hat, A#2 the open one, C#3 the crash
# …), so a MIDI file's drums and a pad controller's notes play what they should. Each sound is an instrument of the
# chip's (its wave, envelope, filter, and a table of steps a tick each for its pitch falling), played at its own note.
# The kit's own settings are its kick's, so that AMOS Like Basic, which plays no kits, plays a kick for each of its notes.
#
#   808 Style   a deep, long kick, a snare of noise over a tone, cowbell and claves, toms and congas of sine waves
#   909 Style   a punchy kick with a click, a brighter snare, ring-modulated hats and cymbals, toms that drop
#   Analog      a soft rhythm box of the seventies: a short kick, a brushed snare, bongos, a guiro, a tambourine
#   Chip        an 8-bit console's: triangle kicks and toms swept by the table, noise snares and hats, blips and a zap
import json, os

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, '..', '..', '..', 'src', 'Nova68.Editor', 'Assets', 'Instruments', 'Kits')

# General MIDI's drums from C-2 (note 36) on: the short names the pattern shows, unless the sound in the place is
# another (a cowbell where GM has a second snare: CB)
HATS = {'CH', 'PH', 'OH'}
LAYOUT = ['BD', 'RS', 'SD', 'CP', 'S2', 'LT', 'CH', 'FT', 'PH', 'MT', 'OH', 'LM', 'HM', 'CY', 'HT', 'RD']
SHORTS = {'Cowbell': 'CB', 'Low Conga': 'LC', 'Mid Conga': 'MC', 'High Conga': 'HC', 'Maracas': 'MA', 'Claves': 'CL',
          'Brush': 'BR', 'Guiro': 'GU', 'Low Bongo': 'LB', 'High Bongo': 'HB', 'Shaker': 'SH', 'Tambourine': 'TB',
          'Wood Block': 'WB', 'Hat': 'CH', 'Rim': 'RS', 'Blip': 'BL', 'Noise Snare': 'NS', 'Zap': 'ZP', 'Tick': 'TK',
          'Arp Up': 'AU', 'Arp Down': 'AD', 'Coin': 'CO'}

def sound(name, wave, volume, decay, note, **more):
    s = {'Name': name, 'Wave': wave, 'Volume': volume, 'Attack': 0, 'Decay': decay, 'Sustain': 0,
         'Release': more.pop('release', max(20, decay // 4))}
    s.update(more)
    return s, note

def noise(name, volume, decay, note, cutoff, filt='High', **more):
    return sound(name, 'Noise', volume, decay, note, Filter=filt, Cutoff=cutoff, **more)

def kit(name, sounds):
    assert len(sounds) == 16, name
    slots = []
    for place, ((s, note), label) in zip(LAYOUT, sounds):
        short = SHORTS.get(s['Name'], place)
        if short in HATS:
            s = dict(s, Choke=1)            # the hats choke each other: the closed one (and the pedal) cuts the open one
        slots.append({'Name': label or s['Name'], 'Short': short, 'Note': note, 'Sound': s})
    first = dict(slots[0]['Sound'])
    first['Name'] = name
    first['Kit'] = slots
    return first

def drop(steps):  # a pitch falling a tick a step, then held
    return {'Table': [f'{v:+g}' if v else '0' for v in steps]}

# ── 808 Style ─────────────────────────────────────────────────────────────────────
k808 = kit('808 Style', [
    (sound('Kick', 'Sine', 0.75, 750, 33, **drop([14, 8, 5, 3, 2, 1, 0.5, 0])), 'Kick'),
    (sound('Rim Shot', 'Pulse', 0.3, 35, 76, PulseWidth=12, Filter='High', Cutoff=1800, Table=['NOISE +24', 'PULSE']), None),
    (noise('Snare', 0.34, 220, 74, 1300, Osc2Wave='Triangle', Osc2Semitones=-24, Osc2Mix=40), None),
    (noise('Clap', 0.32, 260, 70, 1100, filt='Band', Resonance=35, Table=['NOISE +12', '0', '+12', '0', '+12', '0']), None),
    (sound('Cowbell', 'Square', 0.16, 300, 73, Osc2Wave='Square', Osc2Semitones=7, Osc2Detune=20, Osc2Mix=50,
           Filter='Band', Cutoff=1400, Resonance=40), None),
    (sound('Low Tom', 'Sine', 0.55, 420, 45, **drop([5, 3, 2, 1, 0])), None),
    (noise('Closed Hat', 0.2, 45, 98, 7500), None),
    (sound('Low Conga', 'Sine', 0.45, 200, 62, **drop([4, 2, 1, 0])), None),
    (noise('Maracas', 0.16, 45, 102, 9000, Attack=8), None),
    (sound('Mid Tom', 'Sine', 0.5, 380, 52, **drop([5, 3, 2, 1, 0])), None),
    (noise('Open Hat', 0.18, 380, 98, 7000), None),
    (sound('Mid Conga', 'Sine', 0.42, 180, 67, **drop([4, 2, 1, 0])), None),
    (sound('High Conga', 'Sine', 0.4, 160, 71, **drop([4, 2, 1, 0])), None),
    (noise('Cymbal', 0.17, 1500, 92, 4200, release=700), None),
    (sound('High Tom', 'Sine', 0.48, 340, 57, **drop([5, 3, 2, 1, 0])), None),
    (sound('Claves', 'Sine', 0.36, 55, 99), None),
])

# ── 909 Style ─────────────────────────────────────────────────────────────────────
def metal(name, volume, decay, note, cutoff, **more):  # two squares ring-modulated: a cymbal's clang
    return sound(name, 'Square', volume, decay, note, Osc2Wave='Square', Osc2Semitones=6, Osc2Detune=17, Osc2Mode='Ring',
                 Filter='High', Cutoff=cutoff, **more)

k909 = kit('909 Style', [
    (sound('Kick', 'Sine', 0.8, 380, 36, Table=['NOISE +36', 'SINE +18', '+10', '+6', '+3', '+1', '0']), None),
    (sound('Rim Shot', 'Pulse', 0.32, 30, 79, PulseWidth=8, Filter='High', Cutoff=2200, Table=['NOISE +24', 'PULSE']), None),
    (noise('Snare', 0.36, 260, 78, 700, Osc2Wave='Triangle', Osc2Semitones=-26, Osc2Mix=45,
           Table=['NOISE +4', '+2', '0']), None),
    (noise('Clap', 0.34, 320, 72, 1400, filt='Band', Resonance=40, Table=['NOISE +12', '0', '+12', '0', '+12', '0', '0']), None),
    (noise('Snare 2', 0.34, 180, 82, 1500, Osc2Wave='Triangle', Osc2Semitones=-22, Osc2Mix=30), None),
    (sound('Low Tom', 'Sine', 0.55, 380, 43, **drop([12, 7, 4, 2, 1, 0])), None),
    (metal('Closed Hat', 0.14, 55, 96, 7000), None),
    (sound('Floor Tom', 'Sine', 0.55, 360, 46, **drop([12, 7, 4, 2, 1, 0])), None),
    (metal('Pedal Hat', 0.13, 110, 96, 7000), None),
    (sound('Mid Tom', 'Sine', 0.5, 340, 50, **drop([12, 7, 4, 2, 1, 0])), None),
    (metal('Open Hat', 0.14, 420, 96, 6500), None),
    (sound('Low-Mid Tom', 'Sine', 0.5, 320, 53, **drop([12, 7, 4, 2, 1, 0])), None),
    (sound('High-Mid Tom', 'Sine', 0.48, 300, 56, **drop([12, 7, 4, 2, 1, 0])), None),
    (noise('Crash', 0.18, 1800, 90, 3000, Resonance=15, release=800), None),
    (sound('High Tom', 'Sine', 0.46, 280, 60, **drop([12, 7, 4, 2, 1, 0])), None),
    (metal('Ride', 0.12, 1400, 88, 2600, release=600), None),
])

# ── Analog ────────────────────────────────────────────────────────────────────────
kana = kit('Analog', [
    (sound('Kick', 'Triangle', 0.6, 260, 40, **drop([7, 4, 2, 1, 0])), None),
    (sound('Rim', 'Square', 0.22, 30, 81, Filter='Band', Cutoff=2500, Resonance=50), None),
    (noise('Snare', 0.3, 180, 70, 2000, filt='Band', Osc2Wave='Triangle', Osc2Semitones=-19, Osc2Mix=35), None),
    (noise('Brush', 0.22, 300, 76, 3000, filt='Band', Attack=25), None),
    (noise('Guiro', 0.2, 260, 80, 2600, filt='Band', Resonance=55, Table=['NOISE +7', '0', '+7', '0', '+7', '0', '+7', '0']), None),
    (sound('Low Bongo', 'Sine', 0.45, 180, 57, **drop([3, 2, 1, 0])), None),
    (noise('Hat', 0.16, 40, 100, 9000, filt='Band', Resonance=30), None),
    (sound('High Bongo', 'Sine', 0.42, 150, 64, **drop([3, 2, 1, 0])), None),
    (noise('Shaker', 0.15, 70, 104, 8500, Attack=15), None),
    (sound('Low Conga', 'Triangle', 0.45, 220, 55, **drop([2, 1, 0])), None),
    (noise('Tambourine', 0.15, 220, 100, 6000, Osc2Wave='Square', Osc2Semitones=12, Osc2Mix=25, Osc2Mode='Ring'), None),
    (sound('High Conga', 'Triangle', 0.42, 200, 62, **drop([2, 1, 0])), None),
    (sound('Wood Block', 'Sine', 0.36, 70, 88, Table=['+12', '0']), None),
    (noise('Cymbal', 0.15, 1100, 94, 5000, release=500), None),
    (sound('Cowbell', 'Square', 0.14, 220, 69, Osc2Wave='Square', Osc2Semitones=7, Osc2Detune=12, Osc2Mix=50,
           Filter='Band', Cutoff=1100, Resonance=35), None),
    (sound('Claves', 'Sine', 0.34, 50, 96), None),
])

# ── Chip ──────────────────────────────────────────────────────────────────────────
kchip = kit('Chip', [
    (sound('Kick', 'Triangle', 0.55, 180, 48, Table=['SQUARE +24', 'TRIANGLE +12', '+6', '+2', '-2', '-5', '-8', '-10', '-12']), None),
    (sound('Blip', 'Pulse', 0.2, 60, 84, PulseWidth=25, Table=['+12', '0']), None),
    (sound('Snare', 'Noise', 0.32, 160, 60, Table=['NOISE +12', 'TRIANGLE -5', 'NOISE +10', '+8']), None),
    (sound('Noise Snare', 'Noise', 0.3, 120, 72, Table=['NOISE +12', '+8', '+4', '0']), None),
    (sound('Zap', 'Square', 0.2, 200, 84, Table=['+24', '+18', '+12', '+6', '0', '-6', '-12', '-18']), None),
    (sound('Low Tom', 'Triangle', 0.45, 240, 50, Table=['NOISE +12', 'TRIANGLE +7', '+5', '+3', '+2', '+1', '0', '-1', '-2']), None),
    (sound('Hat', 'Noise', 0.16, 35, 96, Table=['NOISE +12', '0']), None),
    (sound('Floor Tom', 'Triangle', 0.45, 260, 47, Table=['NOISE +12', 'TRIANGLE +7', '+5', '+3', '+2', '+1', '0', '-1', '-2']), None),
    (sound('Tick', 'Pulse', 0.18, 25, 96, PulseWidth=8), None),
    (sound('Mid Tom', 'Triangle', 0.42, 220, 55, Table=['NOISE +12', 'TRIANGLE +7', '+5', '+3', '+2', '+1', '0', '-1', '-2']), None),
    (sound('Open Hat', 'Noise', 0.15, 200, 96), None),
    (sound('Arp Up', 'Pulse', 0.16, 160, 72, PulseWidth=30, Table=['0', '+4', '+7', '+12', '+16', '+19', '+24']), None),
    (sound('Arp Down', 'Pulse', 0.16, 160, 84, PulseWidth=30, Table=['+12', '+7', '+4', '0', '-5', '-8', '-12']), None),
    (sound('Crash', 'Noise', 0.16, 900, 88, Table=['NOISE +12', '+6', '+3', '0'], release=400), None),
    (sound('High Tom', 'Triangle', 0.4, 200, 60, Table=['NOISE +12', 'TRIANGLE +7', '+5', '+3', '+2', '+1', '0', '-1', '-2']), None),
    (sound('Coin', 'Square', 0.18, 300, 83, Table=['0', '0', '0', '+5', '+5']), None),
])

os.makedirs(OUT, exist_ok=True)
for k in (k808, k909, kana, kchip):
    path = os.path.join(OUT, k['Name'] + '.amosinst')
    with open(path, 'w') as f:
        json.dump(k, f, indent=2)
        f.write('\n')
    print(f"{k['Name']}: {len(k['Kit'])} sounds → {os.path.relpath(path)}")
