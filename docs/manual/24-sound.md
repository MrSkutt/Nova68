# Sound

The sound chip has 32 voices with the voice model of the synth in AMOS Like Basic, so songs from its tracker sound the same. Each voice has two oscillators with the SID's combined waveforms, ring modulation and sync, a resonant filter with its own envelope, an ADSR envelope, two LFOs, vibrato and echo, and can play a sample from RAM instead of oscillator 1. The voices are mixed to 48 kHz stereo, with a reverb and a delay that every voice can send to.

Each voice has `$100` bytes of registers, voice *n* at `AUD + n · AUD_VOICE`. All registers are longs. Values with fractions are signed 16.16 fixed point: note 60 is `60<<16`, 50 % is `50<<16`. Registers marked *integer* take plain numbers.

## Playing a note

```asm
        lea     AUD,a0                          ; voice 0
        move.l  #WAVE_SAW,AUD_WAVE(a0)
        move.l  #40<<16,AUD_VOLUME(a0)
        move.l  #5<<16,AUD_ATTACK(a0)           ; ms
        move.l  #200<<16,AUD_DECAY(a0)
        move.l  #60<<16,AUD_SUSTAIN(a0)         ; percent
        move.l  #300<<16,AUD_RELEASE(a0)
        move.l  #FILTER_LOW,AUD_FILTER(a0)
        move.l  #1200<<16,AUD_CUTOFF(a0)        ; Hz
        move.l  #45<<16,AUD_RESONANCE(a0)
        move.l  #57<<16,AUD_PITCH(a0)           ; A3
        move.l  #CMD_KEYON,AUD_CMD(a0)
        ; … later
        move.l  #CMD_KEYOFF,AUD_CMD(a0)         ; the release starts
```

The pitch can be changed at any time, also in fractions of a semitone, and so can every other register: that is how slides, vibrato by hand and filter sweeps are made.

## Samples

With `AUD_SMP_FORMAT` 1 (8 bits) or 2 (16 bits, big endian, signed) the voice plays a sample from `AUD_SMP_ADDR` instead of oscillator 1. `AUD_SMP_RATE` is its own rate; it plays at that rate at the note `AUD_SMP_NOTE`, and higher or lower at other notes. `AUD_LOOP_START` and `AUD_LOOP_END` loop it.

## Music and streamed sound

The ROM's tracker player plays songs from the tracker in AMOS Like Basic (Part 3). For sound the program makes itself, the stream plays a ring buffer in RAM and interrupts on level 4 each time half of it has been played, so the program can fill that half again; the `stream` example plays bytebeat that way.

### Sound – $FF03 0000

The sound chip has 32 voices with the same voice model as the synth in AMOS Like Basic. Each voice is a synth with two oscillators, or plays a sample from RAM instead of oscillator 1. The voices are mixed to 48 kHz 16-bit stereo. Instruments from the tracker in AMOS Like Basic sound the same, which `tools/AlbCompare` checks sample by sample.

Voice *n* is at $FF03 0000 + *n* · $100. All registers are longs.

- **Fixed point:** fractional values are signed 16.16 fixed point (`#60<<16` = 60.0), in the same units as the tracker's instruments: semitones, Hz, ms, percent and cents. Whole numbers are exact.
- **Integers:** registers marked *integer* are plain integers.
- **The right sample:** sound is rendered up to the current CPU cycle before a register changes, so a change is heard on the right sample within the frame.
- **The music itself:** the voices handle everything that happens per sample. Notes, effects, wave tables and point envelopes are handled per tick by a player in 68k code that writes the registers.

| Offset | Name | Unit | Description | After reset |
| --- | --- | --- | --- | --- |
| $00 | CMD | integer | Write: 1 key on, 2 key off, 3 silence at once, 4 clear the echo. Read: bit 0 = the voice is sounding, bits 8–10 = envelope stage (0 off, 1 attack, 2 decay, 3 sustain, 4 release) | – |
| $04 | PITCH | semitones | Pitch with MIDI numbering, A4 = 69. The frequency is 440 · 2^((*n* − 69) / 12) | 60 |
| $08 | VOLUME | percent | Volume 0–100 | 30 |
| $0C | PAN | percent | −100 left, 0 centre, 100 right | 0 |
| $10 | WAVE | integer | Oscillator 1: 0 square, 1 triangle, 2 sawtooth, 3 noise, 4 pulse, 5 reserved, 6 sine, 7 pulse & saw, 8 pulse & triangle, 9 saw & triangle, 10 pulse & saw & triangle (the SID's combined waveforms) | 0 |
| $14 | OSC2 | integer | Bits 0–7: waveform + 1 for oscillator 2, 0 = off. Bits 8–9: 0 mixed in, 1 ring-modulates oscillator 1, 2 syncs oscillator 1 | 0 |
| $18 | OSC2_PITCH | cents | Oscillator 2's pitch relative to the note | 0 |
| $1C | OSC2_MIX | percent | Share of oscillator 2 in the sound | 50 |
| $20 | PULSEWIDTH | percent | Pulse width 1–99 for pulse and the combined waveforms | 25 |
| $24 | PWM_DEPTH | percent | Pulse width modulation 0–49 | 0 |
| $28 | PWM_RATE | Hz | Rate of the pulse width modulation | 0 |
| $2C | ATTACK | ms | | 20 |
| $30 | DECAY | ms | | 50 |
| $34 | SUSTAIN | percent | | 70 |
| $38 | RELEASE | ms | | 100 |
| $3C | FILTER | integer | Bits 0–1: 0 off, 1 low-pass, 2 high-pass, 3 band-pass. Bits 4–6, as the SID's mode bits: the low-pass, band-pass and high-pass outputs added together (low and high: a notch), used instead of bits 0–1 when any is set. Bit 7: the TB-303's low-pass instead of all of them (below). Bit 8: the Amiga's "LED" filter (low-pass at 3.3 kHz) | 0 |
| $40 | CUTOFF | Hz | Cut-off frequency 20–18 000 | 2000 |
| $44 | RESONANCE | percent | 0–98 | 0 |
| $48 | FENV_DEPTH | Hz | Depth of the filter envelope, ±18 000 | 0 |
| $4C | FENV_ATTACK | ms | The filter envelope rises linearly | 5 |
| $50 | FENV_DECAY | ms | and then falls exponentially | 200 |
| $54 | VIB_DEPTH | cents | Vibrato | 0 |
| $58 | VIB_RATE | Hz | | 6 |
| $5C | MOD_SOURCE | integer | Bits 0–7: voice + 1 that ring-modulates this one, bits 8–15: voice + 1 that syncs it. 0 = none. A voice that rings or syncs another keeps its oscillator going while it is silent, as the SID's do | 0 |
| $60 | ECHO_TIME | ms | 1–2000 | 300 |
| $64 | ECHO_FB | percent | How much of the echo comes back, 0–90 | 40 |
| $68 | ECHO_MIX | percent | Echo level, 0 = off. The echo is cleared when it is turned on | 0 |
| $6C | SMP_ADDR | integer | Address of the sample in RAM. A new address starts from the beginning | 0 |
| $70 | SMP_LENGTH | integer | Length in frames | 0 |
| $74 | LOOP_START | integer | Frame | 0 |
| $78 | LOOP_END | integer | Frame. At most LOOP_START means no loop | 0 |
| $7C | SMP_RATE | integer | The sample's own rate in Hz | 44100 |
| $80 | SMP_NOTE | semitones | The note at which the sample plays at its own rate | 60 |
| $84 | SMP_FORMAT | integer | 0 = oscillator, 1 = signed 8-bit, 2 = signed 16-bit (big endian), mono | 0 |
| $88 | SMP_POS | integer | Readable and writable position in the sample, in whole frames | 0 |
| $90 | LFO1 | integer | Bits 0–7 shape: 0 sine, 1 triangle, 2 square, 3 saw up, 4 saw down, 5 random. Bits 8–15 target: 0 off, 1 pitch, 2 volume, 3 cut-off, 4 resonance, 5 pulse width, 6 osc 2 pitch, 7 osc 2 mix, 8 pan. Bit 16: restart on key on | 0 |
| $94 | LFO1_RATE | Hz | 0–100 | 0 |
| $98 | LFO1_DEPTH | see text | Cents for pitch, semitones for cut-off, otherwise percent | 0 |
| $9C | LFO1_DELAY | ms | Time until the LFO reaches full depth after key on | 0 |
| $A0–$AC | LFO2… | | Like LFO1 | |
| $B8 | ENV_CURVE | integer | 0: decay and release fall in a straight line, as in AMOS Like Basic. 1: they fall as the SID's do, fast at first and then ever slower (a step down from 93, 54, 26, 14 and 6 of 255 takes 2, 4, 8, 16 and 30 times as long); DECAY and RELEASE are then the time from full to silent, as the SID's are | 0 |
| $BC | GLIDE | ms | A new PITCH is gone to in this time rather than at once: quickly at first and then ever slower, as the voltage of the TB-303's slide. 0: at once | 0 |
| $C0 | ACCENT | percent | How much the next note struck (key on) is accented; the note keeps its own when this is changed after it | 0 |

**The TB-303's filter.** With bit 7 of FILTER the voice has a ladder of four poles that load each other, as the TB-303's diodes do, and what comes out of it is fed back. It falls by 24 dB an octave, and near the end of RESONANCE it rings at CUTOFF over all the rest, at its very end by itself. It comes before the envelope, so it hears the same level whatever the note's volume. Its filter envelope moves the cut-off by octaves: at its top the cut-off is 1 + FENV_DEPTH / 500 times as high (3500: three octaves).

**An accent** makes a note louder by its own quick envelope (at 100 % about twice as loud as it is struck), and brighter: the cut-off goes up to two octaves higher, by way of a capacitor that charges in some milliseconds and empties more slowly, so that accents close together climb upon each other. The filter envelope of an accented note falls in at most 350 ms.

**Key on** starts the envelope from its current level (without a click) and restarts the filter envelope, the vibrato, the LFOs' delay and LFOs with bit 16. The sample also restarts. The oscillators' phase carries on where it was.

**Global registers**, $FF03 2000:

| Offset | Name | Unit | Description |
| --- | --- | --- | --- |
| $00 | AUD_RATE | integer | The sample rate, 48000 (read) |
| $04 | AUD_MASTER | percent | Master volume, 100 after reset |

Mixing: a voice in the centre is equally loud on both sides. Towards a side, the other side fades out. The sum goes through a soft clip above ±0.75.

#### Reverb and delay

Each voice can send part of its sound to a global reverb and a global delay. They come after the voices' own echo and panning, so a voice's position in the stereo picture carries into the delay. With no sends they are off, and the voices sound exactly as in AMOS Like Basic.

| Offset | Name | Unit | Description | After reset |
| --- | --- | --- | --- | --- |
| voice + $B0 | REVERB_SEND | percent | How much of the voice goes to the reverb | 0 |
| voice + $B4 | DELAY_SEND | percent | How much of the voice goes to the delay | 0 |
| $2010 | REVERB_SIZE | percent | The size of the room | 50 |
| $2014 | REVERB_DAMP | percent | How much the high frequencies are damped | 50 |
| $2018 | REVERB_LEVEL | percent | The reverb's level in the mix, 0–200 | 100 |
| $2020 | DELAY_TIME | ms | 1–2000 | 300 |
| $2024 | DELAY_FB | percent | How much of each repeat comes back, 0–95. The repeats get a little darker | 40 |
| $2028 | DELAY_LEVEL | percent | The delay's level in the mix, 0–200 | 100 |
| $202C | DELAY_MODE | integer | 0 stereo, 1 ping-pong: the repeats alternate left and right | 0 |

The reverb is Freeverb (eight comb filters and four all-pass filters per side). The effects keep running for 12 seconds after the last send is turned off, so the tails ring out.

#### Streaming sound

The program can play its own sound from a ring buffer in RAM, for example a software mixer, a module player or sound made on the fly. The stream is mixed with the voices and goes through the master volume.

| Offset | Name | Unit | Description | After reset |
| --- | --- | --- | --- | --- |
| $2040 | STREAM_CTRL | integer | Bit 0: on. Bit 2: interrupt at each half. Bits 4–5: format, 0 = 16-bit stereo (left first), 1 = 16-bit mono, 2 = 8-bit mono. Read: bit 8 = the second half is playing | 0 |
| $2044 | STREAM_ADDR | integer | The buffer in RAM | 0 |
| $2048 | STREAM_FRAMES | integer | The buffer's length in frames (one sample, or a left and right pair), even | 0 |
| $204C | STREAM_POS | integer | The frame being played. Can be written to start somewhere else | 0 |
| $2050 | STREAM_RATE | integer | The stream's rate in Hz, 0 = the chip's own rate. Other rates are resampled linearly | 0 |
| $2054 | STREAM_VOLUME | percent | 0–200 | 100 |

- **Samples** are signed and big endian, as the 68000 writes them.
- **Double buffering:** with bit 2 set, the chip interrupts on level 4 (vector $70) each time it has played half the buffer, exactly on that sample. The interrupt routine fills the half that was just played: if bit 8 of STREAM_CTRL is set, the second half is playing, so fill the first. Acknowledge with bit 4 in SYS_IRQ_PENDING, and enable the level with bit 4 in SYS_IRQ_ENABLE.
- **The buffer** goes round: after the last frame comes the first.

```asm
        move.l  #stream_irq,(VEC_LEVEL4).w
        lea     AUD+AUD_GLOBAL,a0
        move.l  #buffer,AUD_STREAM_ADDR(a0)
        move.l  #2048,AUD_STREAM_FRAMES(a0)
        move.l  #8000,AUD_STREAM_RATE(a0)
        move.l  #STREAM_ON|STREAM_IRQ|STREAM_MONO8,AUD_STREAM_CTRL(a0)
        or.l    #1<<IRQ_STREAM,SYS+SYS_IRQ_ENABLE
```

See [HD/examples/asm/stream](../../HD/examples/asm/stream/stream.s) and [HD/examples/asm/effects](../../HD/examples/asm/effects/effects.s).

### What is heard, in RAM

The chip can copy what it plays, as it is heard (the voices, the stream and the effects, after the master volume), into a ring in RAM: a 16-bit sample (both sides together, big endian) for each of its samples. A program draws a scope from it, or a spectrum; NovaOS's player does both.

| Offset | Name | Unit | Description | After reset |
| --- | --- | --- | --- | --- |
| $2060 | TAP_ADDR | integer | The ring in RAM, 0 = none | 0 |
| $2064 | TAP_FRAMES | integer | Its length in samples | 0 |
| $2068 | TAP_POS | integer | Where the next sample goes: the newest is just before it. Can be written | 0 |

At 48 000 samples a second, a frame adds 800 samples: a ring of 2048 holds the last two and a half frames.

### The mixer

After everything a program sets, the chip has a mixer of its own, as a real mixing desk sits after the instruments: a strip for each source with its fader, its mute and solo buttons and a meter of what comes through it, and the master's fader and mute after them all, with a meter for each side. It is for the one listening: NovaOS's volume in the menu bar is the master's fader, and its mixer (*Apps → Mixer*) has all the strips. Programs set their voices' and the chips' volumes as before, and a reset leaves the mixer as it was, as a real mixer's knobs stay where they were. When a strip is solo, only the solo strips are heard.

The strips, in the order they come: the 32 voices (`MIX_VOICE`, 0–31), the YM's A, B and C (`MIX_YM`, 32–34), the stream (`MIX_STREAM`, 35), and the reverb's and the delay's returns (`MIX_REVERB`, `MIX_DELAY`, 36 and 37). A voice's sends to the effects come after its fader.

| Offset | Name | Unit | Description | At first |
| --- | --- | --- | --- | --- |
| $2100 | MIX_MASTER | percent | The master's fader: all that is heard | 100 |
| $2104 | MIX_MASTER_FLAGS | integer | `MIX_MUTED` (1): nothing heard | 0 |
| $2108 | MIX_LEVEL_L | percent (R) | The loudest the left side has been since it was last read, of full scale; reading starts it again from 0 | |
| $210C | MIX_LEVEL_R | percent (R) | The same, the right side | |
| $2200 + strip × $10 | MIX_GAIN | percent | The strip's fader | 100 |
| + $4 | MIX_FLAGS | integer | `MIX_MUTED` (1), `MIX_SOLO` (2) | 0 |
| + $8 | MIX_LEVEL | percent (R) | The loudest since it was last read, after the fader | |

A meter read each frame, as NovaOS's mixer reads them, shows the frame's loudest: its LEDs light up to it, and fall slowly back.

## The YM2149

Beside its voices the sound chip has a YM2149, the Atari ST's sound chip (General Instrument's AY-3-8910 as Yamaha made it), as the ST has it: three square waves, a noise and an envelope, each channel at one of 16 levels or at the envelope's (32 steps, 1.5 dB apart), its tone and the noise mixed in or not. It runs at its own clock, 2 MHz as on the ST, and is mixed with the voices after them; like the real one, what it puts out never goes below 0, so that a level written fast is heard as a sample (as the ST's digitized sound was), and a capacitor takes the DC away. YM songs play on it ([Songs](35-songs.md)).

Its registers are in the sound chip's block, at `AUD + AUD_YM` ($FF03 3000). All are longs; the chip's own sixteen take bits 0–7.

| Offset | Name | Unit | Description | After reset |
| --- | --- | --- | --- | --- |
| $3000 + *n* · 4 | YM *n* | integer | The chip's register *n*, 0–15, as on the ST: 0–5 the tones' periods (12 bits, the frequency is the clock / (16 · period)), 6 the noise's (5 bits), 7 the mixer (a bit set turns a tone, 0–2, or the noise on a channel, 3–5, off), 8–10 the channels' levels (0–15; bit 4: the envelope's), 11–12 the envelope's period (the clock / (256 · period) ramps a second), 13 its shape (0–15; written, even as it was, it starts again), 14–15 the ports, kept | 0, $3F in 7 |
| $3040 | YM_CLOCK | integer | The chip's clock in Hz: 2 000 000 on the ST, 1 000 000 on the Amstrad CPC, 1 773 400 on the ZX Spectrum | 2 000 000 |
| $3044 | YM_VOLUME | percent | Its level in the mix, 0–200. At 100 a channel at its loudest is ±0.25 (a voice at its reset volume is ±0.3) | 100 |
| $3048–$3050 | YM_PAN | percent | Each channel's place, A, B and C a long each: −100 left, 0 both sides (the ST is mono) – 100 right | 0 |
| $3060 + *c* · $10 | YM_FX | integer | The timer effect on channel *c* that ST players made with the MFP's timers, done by the chip: 0 none, 1 a SID voice (the channel's level on and off at the rate), 2 a digidrum (the channel's level a sample at the rate, from its start each time this is written, then its own level again), 3 a sync buzzer (the envelope starting again at the rate) | 0 |
| $3064 + *c* · $10 | YM_FX_RATE | Hz | The effect's rate | 0 |
| $3068 + *c* · $10 | YM_FX_ADDR | integer | A digidrum's sample in RAM: signed 8 bits, −128 silent, 127 the loudest level | 0 |
| $306C + *c* · $10 | YM_FX_LEN | integer | Its length in bytes | 0 |

```asm
        lea     AUD+AUD_YM,a0                   ; channel A: A4, its tone only, at its loudest
        move.l  #284&$FF,0*4(a0)                ; 2 MHz / 16 / 284 = 440 Hz
        move.l  #284>>8,1*4(a0)
        move.l  #$3E,7*4(a0)
        move.l  #15,8*4(a0)
```

The ROM's player silences it when a song that plays on it stops.
