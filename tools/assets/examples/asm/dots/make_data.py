# Makes the data of the dots demo: python3 tools/assets/examples/asm/dots/make_data.py
#   font.bin   64 characters, ASCII 32–95, as four 16 × 16 tiles each (left and right of the upper half, then of the
#              lower), from Nova 68's own big font (../demo/nova_font.png, drawn by make_font.py beside this folder);
#              the bevel's colours are 241–246, the core, which has the raster colours, 247
#   music.bin  the tune for the YM2149, a frame after the other: which registers change, and to what (dots.s plays it)
#   drums.bin  its two drums, signed bytes at 8 kHz: the kick, then the snare
import math, os, random, struct, zlib

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, '..', '..', '..', '..', '..', 'HD', 'examples', 'asm', 'dots')
FONT = os.path.join(OUT, '..', 'demo', 'nova_font.png')

# --- The font ------------------------------------------------------------------------------------------------------

def read_png(path):
    d = open(path, 'rb').read()
    p, idat, w, h = 8, b'', 0, 0
    while p < len(d):
        n = struct.unpack('>I', d[p:p + 4])[0]
        kind, body = d[p + 4:p + 8], d[p + 8:p + 8 + n]
        p += 12 + n
        if kind == b'IHDR':
            w, h, bits, ctype = struct.unpack('>IIBB', body[:10])
            assert (bits, ctype) == (4, 3)
        elif kind == b'IDAT': idat += body
    raw, stride = zlib.decompress(idat), w // 2
    rows = []
    for y in range(h):
        line = raw[y * (stride + 1):(y + 1) * (stride + 1)]
        assert line[0] == 0                                 # (make_font.py filters no line)
        rows.append([v for b in line[1:] for v in (b >> 4, b & 15)])
    return rows

def font():
    px = read_png(FONT)
    cells = {chr(65 + i): (i // 10, i % 10) for i in range(26)}
    cells.update({'!': (2, 6), '?': (2, 7), ':': (2, 8), ';': (2, 9)})
    cells.update({str(i): (3, i) for i in range(10)})
    cells.update({'(': (4, 1), ')': (4, 2), '.': (4, 5), "'": (4, 6), '"': (4, 9), ',': (5, 0), '-': (5, 1)})
    cells.update({'%': (4, 0), '$': (4, 3), '&': (4, 4), '@': (4, 7), '#': (4, 8)})     # a note, a diamond, lightning …
    out = bytearray(64 * 4 * 256)
    for ch, (r, c) in cells.items():
        for y in range(25):
            for x in range(32):
                v = px[r * 25 + y][c * 32 + x]
                if v:
                    yy = y + 3
                    tile = (ord(ch) - 32) * 4 + (yy >> 4) * 2 + (x >> 4)
                    out[tile * 256 + (yy & 15) * 16 + (x & 15)] = 240 + v
    return out

# --- The tune ------------------------------------------------------------------------------------------------------
# A: the lead, a SID voice; B: the chords, as fast arpeggios, and the hi-hat's noise; C: the bass, the envelope's saw,
# under the drums, which are samples. A step is 7 frames (128 beats a minute), a bar 16 steps, the tune 32 bars.

STEP, CLOCK = 7, 2_000_000
_ = 0
CHORDS = {'Am': (57, 60, 64), 'F': (53, 57, 60), 'C': (55, 60, 64), 'G': (55, 59, 62), 'E': (56, 59, 64), 'Em': (55, 59, 64),
          'Dm': (57, 62, 65)}
ROOTS = {'Am': 33, 'F': 29, 'C': 36, 'G': 31, 'E': 28, 'Em': 28, 'Dm': 38}

VERSE = [('Am', [76, _, _, 76, 74, _, 72, _, 74, _, 76, _, _, _, 69, _]),
         ('F',  [77, _, _, 77, 76, _, 74, _, 72, _, 74, _, _, _, 72, _]),
         ('C',  [76, _, _, 76, 79, _, 76, _, 74, _, 72, _, _, _, 67, _]),
         ('G',  [74, _, _, 74, 76, _, 74, _, 71, _, 72, _, 74, _, _, _]),
         ('Am', [76, _, _, 76, 74, _, 72, _, 74, _, 76, _, _, _, 81, _]),
         ('F',  [79, _, 77, _, 76, _, 77, _, _, _, 72, _, 74, _, 72, _]),
         ('C',  [76, _, _, 72, 79, _, _, _, 76, _, 74, _, 72, _, 74, _]),
         ('E',  [71, _, _, _, 72, _, 71, _, 68, _, _, _, 71, _, _, _])]
CHORUS = [('F',  [81, _, _, _, _, _, 79, _, 77, _, _, _, 76, _, 77, _]),
          ('G',  [79, _, _, _, _, _, 77, _, 76, _, _, _, 74, _, 76, _]),
          ('Em', [79, _, _, _, 76, _, _, _, 71, _, _, _, 76, _, _, _]),
          ('Am', [72, _, _, _, _, _, _, _, 69, _, 72, _, 76, _, 81, _]),
          ('F',  [81, _, _, _, _, _, 84, _, 81, _, 79, _, 77, _, 79, _]),
          ('G',  [83, _, _, _, _, _, 79, _, 74, _, _, _, 79, _, 83, _]),
          ('Am', [84, _, _, 83, _, _, 81, _, _, _, 76, _, _, _, 81, _]),
          ('E',  [80, _, _, _, _, _, _, _, 76, _, 80, _, 83, _, _, _])]
QUIET = [_] * 16
INTRO = [('Am', QUIET), ('F', QUIET), ('C', QUIET), ('G', QUIET)]
BREAK = [('Dm', [69, _, _, _, _, _, _, _, 74, _, _, _, 77, _, _, _]), ('Am', [76, _, _, _, _, _, _, _, 72, _, _, _, 69, _, _, _]),
         ('F',  [72, _, _, _, _, _, _, _, 69, _, _, _, 65, _, _, _]), ('E', [68, _, _, _, 71, _, _, _, 74, _, _, _, 76, _, _, _])]
# the bars, and what plays in them: L the lead, D drums, B the bass
SONG = ([(b, 'B') for b in INTRO[:2]] + [(b, 'BD') for b in INTRO[2:]] + [(b, 'BDL') for b in VERSE] + [(b, 'BDL') for b in CHORUS]
        + [(b, 'BL') for b in BREAK] + [(b, 'BDL') for b in VERSE])
BASS = [0, None, 0, 12, None, 0, None, 12, 0, None, 0, 12, None, 7, 12, None]
KICK, SNARE = {0, 7, 10}, {4, 12}
HATS = [0, 0, 11, 0, 0, 0, 13, 0, 0, 0, 11, 0, 0, 9, 13, 0]
GATE = [12, 9, 8, 11, 9, 8, 12, 9, 10, 8, 11, 9, 8, 11, 9, 8]

def hz(note): return 440.0 * 2 ** ((note - 69) / 12)
def period(f): return max(1, min(4095, round(CLOCK / 16 / f)))

def music():
    frames, lead, held, bass_on = [], 0, 0, None
    for bar, ((chord, notes), parts) in enumerate(SONG):
        for step in range(16):
            for f in range(STEP):
                r, drum = {}, None
                # A, the lead: falling a little while it is held, trembling after a while
                if 'L' not in parts: lead = 0
                elif f == 0 and notes[step]: lead, held = notes[step], 0
                shake = 0.0 if held < 14 else 0.11 * math.sin((held - 14) * 0.62) * min(1, (held - 14) / 14)
                f_lead = hz(lead + shake) if lead else 220.0
                p = period(f_lead)
                r[0], r[1] = p & 255, p >> 8
                r[8] = 0 if not lead else max(9, 15 - held // 6)
                sid = f_lead * (1.0045 if held < 20 else 1.003)
                held += 1
                # B, the chord: a note a frame, louder and softer with the steps; the hi-hat takes its first frames
                tones = CHORDS[chord]
                note = (tones + (tones[1] + 12,))[(step * STEP + f) % 4] + (12 if 'D' in parts else 0)
                p = period(hz(note))
                r[2], r[3] = p & 255, p >> 8
                r[9] = max(0, GATE[step] - (f >= 4) * 2 - (2 if 'L' in parts else 0))
                mixer = 0b111000
                if 'D' in parts and HATS[step] and f < 2:
                    r[9], mixer = HATS[step] - f * 4, 0b101010
                r[6] = 2 if step % 4 == 2 else 5
                # C, the bass: the envelope's saw at its pitch, the tone an octave over it in the chorus's bars
                b = BASS[step] if 'D' in parts or step % 8 in (0, 3, 6) else None
                if f == 0: bass_on = b
                if bass_on is not None:
                    n = ROOTS[chord] + 12 + bass_on
                    e, p = max(1, round(CLOCK / 256 / hz(n))), period(hz(n))
                    r[4], r[5], r[11], r[12] = p & 255, p >> 8, e & 255, e >> 8
                    r[10] = 0x10
                    if f == 0: r[13] = 8
                    if f == STEP - 1: r[10] = 0
                else:
                    r[10] = 0
                mixer |= 0b000100                       # C's own tone off: the envelope is the sound
                r[7] = mixer
                if 'D' in parts and f == 0:
                    drum = 1 if step in KICK else 2 if step in SNARE else None
                    if bar % 8 == 7 and step >= 13: drum = 2
                frames.append((r, sid, drum))
    out, last, last_sid = bytearray(), {}, None
    for i, (r, sid, drum) in enumerate(frames):
        rate = round(sid * 65536)
        if i == 0: r = {**{k: 0 for k in range(13)}, **r}
        changed = {k: v for k, v in r.items() if k == 13 or i == 0 or last.get(k) != v}
        mask = sum(1 << k for k in changed) | (rate != last_sid) << 14 | (drum is not None) << 15
        body = bytes(changed[k] for k in sorted(changed))
        out += struct.pack('>H', mask) + body + b'\0' * (len(body) & 1)
        if rate != last_sid: out += struct.pack('>I', rate)
        if drum is not None: out += struct.pack('>H', drum)
        last.update(r); last_sid = rate
    return out, len(frames)

def drums():
    rnd, rate = random.Random(68), 8000
    kick, phase = [], 0.0
    for i in range(1100):
        t = i / rate
        phase += (48 + 190 * math.exp(-t * 38)) / rate
        a = math.exp(-t * 17)
        kick.append(-128 + a * 118 + a * 118 * math.sin(2 * math.pi * phase) * min(1, (1100 - i) / 80))
    snare, low = [], 0.0
    for i in range(1000):
        t = i / rate
        n = rnd.uniform(-1, 1); low += (n - low) * 0.75
        a = math.exp(-t * 26)
        v = 0.72 * low + 0.5 * math.sin(2 * math.pi * 196 * t) * math.exp(-t * 30)
        snare.append(-128 + a * 115 + a * 115 * max(-1, min(1, v)))
    return [bytes(max(-128, min(127, round(v))) & 255 for v in s) for s in (kick, snare)]

open(os.path.join(OUT, 'font.bin'), 'wb').write(font())
tune, count = music()
open(os.path.join(OUT, 'music.bin'), 'wb').write(tune)
kick, snare = drums()
open(os.path.join(OUT, 'drums.bin'), 'wb').write(kick + snare)
print(f'the tune {count} frames ({count / 60:.0f} s), {len(tune)} bytes; the kick {len(kick)}, the snare {len(snare)} bytes')
