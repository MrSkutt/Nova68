# Songs and the tracker player

Songs from the tracker (in the editor, Music → Tracker…, or in AMOS Like Basic) are saved as `.amostrk` and converted to `.n68s`, a binary format that the ROM's 68k player reads directly (MusicPlay in [The system ROM](34-rom.md#the-tracker-player)). The tracker in the editor writes the `.n68s` beside the song each time it saves; from the command line `nova68-convert` does it:

```sh
dotnet run --project src/Nova68.Convert -- song.amostrk [song.n68s] [--samples folder]
```

- **Byte order:** everything is big endian.
- **Offsets:** all offsets count from the start of the file, so the player just adds the file's address.
- **Instruments:** the instruments are precomputed the same way `CompileInstrument` in AMOS Like Basic does it. The player copies their register image to the sound chip's voice and only handles what happens per tick.

YM songs (maxYMiser) cannot be converted, since Nova 68 has no YM2149 chip.

## Header

| Offset | Size | Contents |
| --- | --- | --- |
| $00 | L | `N68S` |
| $04 | W | Format version, 1 |
| $06 | W | Number of channels, 3–32. Channel *c* plays on the sound chip's voice *c* |
| $08 | W | Speed: ticks per row, 1–31 |
| $0A | W | Tempo: 32–255, giving tempo · 0.4 ticks per second |
| $0C | W | Number of positions in the order list |
| $0E | W | Number of patterns |
| $10 | W | Number of instruments |
| $12 | W | Reserved |
| $14 | L | Offset of the order list: one word per position, the pattern number |
| $18 | L | Offset of the pattern table: one long per pattern, the offset of the pattern |
| $1C | L | Offset of the instruments, 256 bytes each. The default instrument follows them (see below) |
| $20 | L | Offset of the samples |
| $24 | L | Size of the samples in bytes |
| $28 | L | Offset of the title, UTF-8, zero-terminated |
| $2C | – | Reserved up to $40 |

If the song has its own order per channel ("channel order"), the patterns are already composed, one per unique position in the order list, just as AMOS Like Basic does before playing.

## Patterns

A pattern starts with its number of rows (W, 1–256). Then come the rows, and each row has one cell per channel. A cell is 8 bytes:

| Offset | Contents |
| --- | --- |
| 0 | Note: 0 = none, $FF = release the note, otherwise a MIDI number (C-4 = 60) |
| 1 | Instrument: 0 = none, otherwise 1–255 |
| 2 | Volume: $FF = none, otherwise 0–64 |
| 3 | Effect: the character (`'0'`–`'9'`, `'A'`–`'Z'`), 0 = none |
| 4 | The effect's parameter |
| 5 | Effect 2: the character, 0 = none |
| 6 | Effect 2's parameter |
| 7 | 0 |

## Instruments (256 bytes)

| Offset | Size | Contents |
| --- | --- | --- |
| $00 | W | Flags: bit 0 sample, bit 1 volume envelope, bit 2 pan envelope, bit 3 LFO 1 in time with the song, bit 4 LFO 2 in time with the song, bit 5 echo in time with the song |
| $02 | W | Starting volume for a note with the instrument, 0–64 |
| $04 | D | The instrument's volume 0–1, IEEE double |
| $0C | L | Pan in percent, 16.16 |
| $10 | L | Fade-out after release in ms, 16.16, 0 = none |
| $14 | W | LFO 1's period in rows (when bit 3 is set) |
| $16 | W | LFO 2's period in rows (when bit 4 is set) |
| $18 | W | The echo's time in rows (when bit 5 is set) |
| $1A | W | The table's loop step, −1 = stay on the last step |
| $1C | W | Number of table steps |
| $1E | W | Reserved |
| $20 | L | Offset of the table, 0 = none |
| $24 | L | Offset of the volume envelope, 0 = none |
| $28 | L | Offset of the pan envelope, 0 = none |
| $2C | – | Reserved up to $40 |
| $40 | 40 × L | Register image for the voice registers $10–$AC, in the registers' units (see [Sound](24-sound.md)). SMP_ADDR is an offset in the file |
| $E0 | 32 | The name, UTF-8, padded with zeros |

**The default instrument** comes straight after the song's instruments, i.e. as instrument number count + 1. The player uses it for instrument numbers that do not exist and for notes played before the channel has had an instrument, just like DefaultInstrument in AMOS Like Basic.

**The register image** has the same values the voice gets in AMOS Like Basic. With a volume envelope the attack is 1.5 ms, decay 0, sustain 100 % and release 5 ms, so that the point envelope decides.

**In time with the song.** When an LFO or the echo runs in time with the song, the image holds 0 for the rate and time. The player then computes them from the tempo and speed: the LFO rate is tempo · 0.4 / speed / rows Hz, and the echo time is rows · speed · 2500 / tempo ms.

### Table steps (16 bytes)

One step per tick from the start of the note.

| Offset | Size | Contents |
| --- | --- | --- |
| 0 | B | Flags: bit 0 waveform, bit 1 pulse width, bit 2 osc 2 pitch |
| 1 | B | Waveform (WAVE) |
| 2 | W | 0 |
| 4 | L | Pitch in semitones from the note, 16.16 |
| 8 | L | Pulse width in percent, 16.16 |
| 12 | L | Osc 2 pitch in cents, 16.16 |

### Envelopes

| Size | Contents |
| --- | --- |
| W | Number of points, at least 2 |
| W | Sustain point, −1 = none |
| W | First point of the loop, −1 = none |
| W | Last point of the loop, −1 = none |
| *n* × (W, W) | The points: tick from the start of the note (the first is 0) and level 0–64. For pan, 0 is left, 32 centre and 64 right |

## Samples

The samples follow each other, each starting on an even address. The instrument's SMP_ADDR points at its sample, and SMP_FORMAT gives the format.

- **8-bit mono:** 8-bit mono WAV files are stored as signed 8 bits and play exactly as in AMOS Like Basic.
- **Others:** everything else (16, 24 and 32 bits, and stereo) becomes 16-bit mono, mixing the channels just as AMOS Like Basic does.
- **Missing files:** a sample that cannot be found becomes empty and silent, as in AMOS Like Basic, and the converter warns.

**Where files are looked for:** an absolute path is used as it is. A relative path, for example `Sound/Samples/choir.wav`, is looked for in the song's folder and the folders above it, and then in the folders given with `--samples`.
