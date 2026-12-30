# Sound and music in Basic

## Sound effects and samples

| Command | Does |
|---|---|
| `PLAY LASER`, `PLAY EXPLOSION`, `PLAY JUMP`, `PLAY COIN`, `PLAY BLIP`, `PLAY HIT`, `PLAY POWERUP` | AMOS Like Basic's sound effects, made exactly as its ChiptuneSynth makes them |
| `SAM PLAY "sound.wav"` | Plays a WAV file once |
| `SAM LOOP "sound.wav"` | Plays it over and over |
| `SAM STOP ["sound.wav"]` | Stops that sound, or all the effects and samples |
| `TRACK SFX LOAD "sfx.amostrk"` | A sound bank: a tracker file whose instruments are the sounds (the editor's *Music → Sound Effects* makes one: [Sound effects](11-getting-started.md#sound-effects)) |
| `TRACK SFX instrument, note [, ms]` | Plays an instrument of the bank (a name or a number from 1) at a note (`"C-4"`, `"C4"` or 60), held for ms if given |
| `TRACK SFX VOLUME 0–1`, `TRACK SFX STOP` | The volume of all the sound effects; silences them |

The effects, the WAV files and the bank's sounds are made into samples **when the program is compiled**, so the names and notes must be written out. A `TRACK SFX` sound is recorded by playing the note with the ROM's tracker player in a machine of its own, so it sounds exactly as in the tracker; how long it lasts is as in AMOS Like Basic (a sound with sustain 0 until it fades, one with a table until the table ends, otherwise a quarter of a second). A fourth value, the channel, is accepted and not needed. `HD/examples/basic/sounds/sfx.amostrk` is AMOS Like Basic's bank of eleven sounds. WAV files can be 8 or 16 bits, mono or stereo (made mono), at any rate. Up to eight sounds play at once, on the sound chip's voices 24–31; a ninth takes the voice of the oldest. Songs use the voices from 0, so effects play over the music.

## Speech

`SAY` speaks English, as the speech programs of the 1980s did: the words become phonemes by the letter-to-sound rules of the Naval Research Laboratory (1976), and a formant synthesizer speaks them, with a voice that falls at the end of a sentence and rises before a question mark.

```basic
SAY "Hello. I am Nova sixty eight."
SAY "Score " + STR$(S)
SAY VOICE 100, 1, 1, 0 : SAY "I am a robot."
SAY "[HH EH L OW]"
SAY VOICE "Eleanor" : SAY "And this is a voice of today."
```

| Command | Does |
|---|---|
| `SAY words$` | Speaks the words: any string, made into speech as the program runs |
| `SAY VOICE [pitch [, speed [, throat [, melody]]]]` | The voice of the next ones: its pitch in Hz (110), its speed (1; 0.5 half as fast), the size of its throat (1; 1.2 a smaller one, a child's or a woman's), and how much its pitch moves (1; 0 none, a robot's). Those left out are as they were at the start; `SAY VOICE` alone gives the whole default voice back |
| `SAY VOICE "Eleanor" [, speed]` | A modern voice for the next ones, a woman's, easy to understand; her speed is her only setting (1; 1.2 a little faster) |

Numbers are read as words (`1986` as a year, *nineteen eighty six*), and punctuation makes pauses. A word the rules read wrong can be written as phonemes in brackets, separated by spaces: the vowels `IY IH EH AE AA AO AH UH UW ER AX` and `EY AY OW AW OY`, the consonants `P B T D K G F V TH DH S Z SH ZH HH M N NG L R W WH Y CH JH`, and `_` for the space between words. The speech plays on the voices of the sound effects (24–31) and is made by the host into one of two buffers of 512 KB in the free RAM, taken at the first `SAY`, almost 12 seconds each: a `SAY` stops the one before the one before it. In assembler the same is HOST_SAY ([The system](26-system.md)). `HD/examples/basic/speech.bas` speaks in all these voices and says what you type.

**Eleanor** is a small neural network that the host runs on the computer's processor. The program and the machine's memory hold only the sound she makes, 48 KB a second, in the same two buffers (almost 11 seconds each). She knows how a quarter of a million words are said, reads abbreviations letter by letter (`HP`, `CPU`), and puts weight on a word in LARGE LETTERS. Words she does not know, and phonemes in brackets, she says by the same rules as the old voice.

In a game: write `SAY VOICE "Eleanor"` at the start, and she is fetched while the title shows (a second, perhaps). A short line then takes her two to four frames to make, the first time; the lines said last are kept and come at once. So let her say a line where a little pause does not matter, or in assembler make all the lines before the game starts and play them as any sounds. In the browser there is no Eleanor yet, and on a Mac she needs macOS 13.4 or later: where she cannot run, the old voice says her words.

## Music with the synth

Eight channels play melodies written as notes in text, as in AMOS Like Basic. Channel n is the sound chip's voice 15 + n (16–23), beside songs (from voice 0) and sound effects (24–31).

```basic
PLAY BPM 132
PLAY WAVE 1, "Square" : PLAY WAVE 4, "Drums"
PLAY MUSIC 1, "C5:8 E5:8 G5:8 E5:8 F5:8 A5:8 G5:4"
PLAY LOOP 4, "BD:8 HH SD HH"
WAIT MUSIC 1
```

A note is a name (`C D E F G A B`, with `#` or `b`), an octave (4 is the middle, `A4` is 440 Hz) and a length after `:` (1, 2, 4, 8, 16, 32; a dot makes it half as long again). A note without an octave or length keeps the previous one's. `R` is a rest. On a `"Drums"` channel the notes are `BD SD HH OH CY TM`. The notes can be in a variable.

| Command | Does |
|---|---|
| `PLAY BPM tempo` | Beats a minute (120 to start with) |
| `PLAY WAVE ch, "wave"` | `"Square"`, `"Pulse"`, `"Triangle"`, `"Sawtooth"`, `"Sine"`, `"Noise"` or `"Drums"` |
| `PLAY MUSIC ch, notes$`, `PLAY LOOP ch, notes$` | Plays the notes once, or over and over |
| `PLAY STOP [ch]`, `WAIT MUSIC [ch]` | Stops a channel or all; waits until it (or all) has finished |
| `PLAYING(ch)`, `ANYPLAYING()` | 1 while it (or any) plays |
| `PLAY VOLUME ch, 0–1` | The channel's volume |
| `PLAY ADSR ch, attack, decay, sustain, release` | The envelope: ms, ms, percent, ms |
| `PLAY GATE ch, percent` | How much of each note's length it is held (90) |
| `PLAY PULSE ch, width [, depth, rate]` | The pulse width in percent, and how it swings |
| `PLAY FILTER ch, "LOW" / "HIGH" / "BAND" / "OFF", Hz, resonance` | The filter |
| `PLAY FILTERENV ch, depth [, attack, decay]` | The filter opens by depth Hz on each note |
| `PLAY VIBRATO ch, cents, Hz` | The pitch wobbles |
| `PLAY GLIDE ch, ms`, `PLAY BEND ch, semitones` | Glides from note to note; moves the pitch |
| `PLAY ARP ch, "0 4 7", steps a second` | Plays each note as a chord, step by step (`""` turns it off) |
| `PLAY RING ch, source`, `PLAY SYNC ch, source` | Ring modulation and sync from another channel (0 off) |
| `PLAY OSC2 ch, "wave", semitones, cents, mix` | A second oscillator (`"OFF"` turns it off) |
| `PLAY LFO ch, 1 or 2, "target", "shape", depth, rate` | An LFO on `PITCH`, `VOLUME`, `CUTOFF`, `RESONANCE`, `PULSE`, `OSC2`, `OSC2MIX` or `PAN`; shapes `SINE`, `TRIANGLE`, `SQUARE`, `SAWUP`, `SAWDOWN`, `RANDOM` |
| `PLAY ECHO ch, mix [, ms, feedback]`, `PLAY PAN ch, −100–100` | Echo and stereo |

The words in quotation marks are checked when the program is compiled.

### Effects in the notes

The settings can also go inside the notes, in braces, where the melody reaches them; they take no time. Several are separated by `;`:

```basic
PLAY MUSIC 2, "{FILTER LOW, 300, 40} C3:8 C3 C4 C3 {CUT 3000} C3 C3 C4 C3 {SWEEP 300, 1000} C3 C3 C4 C3"
PLAY MUSIC 3, "{ARP 0 4 7} C4:2 {ARP 0 3 7} A3:2 {WAVE PULSE; PULSE 12; VIBRATO 30} F3:2 G3:2"
```

They are the commands without the channel and the quotation marks: `WAVE`, `VOLUME`, `ADSR`, `GATE`, `PULSE`, `FILTER`, `FILTERENV`, `VIBRATO`, `GLIDE`, `BEND`, `RING`, `SYNC`, `OSC2` (`{OSC2 SAW 0 10 50}`, `{OSC2 OFF}`), `LFO` (`{LFO 1 CUTOFF TRIANGLE 18 2}`, `{LFO 1 OFF}`), `ECHO` and `PAN`, and also:

| Effect | Does |
|---|---|
| `{FADE volume, ms}` | The volume glides there |
| `{CUT Hz}`, `{RES resonance}` | Only the filter's frequency or resonance |
| `{SWEEP Hz, ms}` | The filter's frequency glides there |
| `{ARP 0 4 7}`, `{ARP}` | An arpeggio, or none |
| `{ARPRATE steps}` | The arpeggio's steps a second |

What an effect sets stays after the melody, as with the command, so a looping melody best sets its sound at its start.

## The YM2149

The sound chip's YM2149, the Atari ST's chip ([Sound](24-sound.md#the-ym2149)), is played through its registers, as on the ST: the tones' periods (the frequency is 2 000 000 / (16 · period)), the noise's, the mixer, the levels and the envelope.

```basic
YM 0, 28 : YM 1, 1         ' channel A: period 256 + 28 = 284, 440 Hz
YM 7, $3E                  ' only A's tone
YM 8, 15                   ' at its loudest
WAIT 1000
YM OFF
```

| Command | Does |
|---|---|
| `YM register, value` | Writes the chip's register 0–15 (13, the envelope's shape, starts it again even when it is the same) |
| `YM(register)` | What the register holds |
| `YM VOLUME percent` | Its level in the mix (100 to start with) |
| `YM CLOCK Hz` | Its clock: 2 000 000 as on the ST, 1 000 000 as on the Amstrad CPC |
| `YM OFF` | Silent: the levels 0, the tones and the noise off, no effect |

The timer effects (a SID voice, a digidrum, a sync buzzer) and each channel's place are registers of their own, for `LOKE` (`AUD_YM_FX` and `AUD_YM_PAN` in [Sound](24-sound.md#the-ym2149)).
