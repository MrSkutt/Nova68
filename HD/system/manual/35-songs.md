# Songs and the tracker player

Songs from the tracker (in the editor, Music → Tracker…, or in AMOS Like Basic) are saved as `.amostrk` and converted to `.n68s`, a binary format that the ROM's 68k player reads directly (MusicPlay in [The system ROM](34-rom.md#the-tracker-player)). The tracker in the editor writes the `.n68s` beside the song each time it saves; from the command line `nova68-convert` does it:

```sh
dotnet run --project src/Nova68.Convert -- song.amostrk [song.n68s] [--samples folder]
```

- **Byte order:** everything is big endian.
- **Offsets:** all offsets count from the start of the file, so the player just adds the file's address.
- **Instruments:** the instruments are precomputed the same way `CompileInstrument` in AMOS Like Basic does it. The player copies their register image to the sound chip's voice and only handles what happens per tick.

MOD, XM, YM and SID files, and `.amostrk` songs, need not be converted first: the host makes them `.n68s` as they are loaded (the SONG command in [The system](26-system.md), which NovaOS and Basic's `TRACK LOAD` use). A YM or a SID song becomes the player's second kind of song, a register stream (below); an MP3 the third, a sound the host decodes (below).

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
| $2C | W | The position the player starts at (0: the first) |
| $2E | W | … and the row in its pattern (0); see MusicPlay |
| $30 | – | Reserved up to $40 |

If the song has its own order per channel ("channel order"), the patterns are already composed, one per unique position in the order list, just as AMOS Like Basic does before playing.

## Patterns

A pattern starts with its number of rows (W, 1–256). Then come the rows, and each row has one cell per channel. A cell is 8 bytes:

| Offset | Contents |
| --- | --- |
| 0 | Note: 0 = none, $FF = release the note, otherwise a MIDI number (C-4 = 60) |
| 1 | Instrument: 0 = none, otherwise 1–255 |
| 2 | Volume: $FF = none, otherwise 0–64 |
| 3 | Effect: the character (`'0'`–`'9'`, `'A'`–`'Z'`), 0 = none; what each does is under [The effects](11-getting-started.md#the-effects). `S` is a marker for the program, not heard (ROM 0.18: MusicSync in [The system ROM](34-rom.md)). `X` accents the row's note, `Z` holds it and slides into the next (ROM 0.19, below) |
| 4 | The effect's parameter |
| 5 | Effect 2: the character, 0 = none. Played at its row (the cutoff, a volume, a jump …), after the first; what an effect does on the row's other ticks (a vibrato, a slide) only the first effect does |
| 6 | Effect 2's parameter |
| 7 | 0 |

**Accents and slides** (ROM 0.19), as a TB-303 has them for each step:

- `X00` accents the note on its row as much as its instrument says, `Xxx` by xx / 255 (the chip's ACCENT in [Sound](24-sound.md)).
- `Z00` holds the row's note, past its instrument's gate and over empty rows, until the channel's next note, which is not struck: the voice glides there in the instrument's time, `Zxx` in xx ms (the chip's GLIDE). If the note has been let go before that, the next is struck as usual. A slide goes over from one pattern to the next, and round when the song loops.
- A note of an instrument with a gate is let go after so many percent of its row, at the nearest tick, but at least a tick.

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
| $2C | W | Choke group, 0 = none (ROM 0.17): a note of the instrument cuts the notes of the group's instruments in the other channels, as a closed hi-hat cuts an open one |
| $2E | W | A drum kit's sound: its pad, 1–16, 0 = none (ROM 0.18, for MusicSync) |
| $30 | W | How much of its row a note is held before it is let go by itself, percent, 0 = until something lets it go (ROM 0.19) |
| $32 | W | How much `X00` accents a note, percent (ROM 0.19) |
| $34 | L | How long `Z00`'s slide takes, ms, 16.16 (ROM 0.19) |
| $38 | – | Reserved up to $40 |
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

## Register streams

A song that is a sound chip's registers rather than notes, a YM song from the Atari ST, is played as a register stream: for each frame the values written to Nova 68's voices, at the stream's frames a second. The player starts it as a song (MusicPlay), from the same file name `.n68s`, and writes each frame's values on the timer's tick.

| Offset | Size | Contents |
|--------|------|----------|
| $00 | L | `N68R` |
| $04 | W | Version: 1 |
| $06 | W | The voices it writes to, from 0 (silenced when it starts and stops) |
| $08 | L | Frames a second, 16.16 |
| $0C | W | Its length in seconds (what NovaOS shows as positions) |
| $10 | L | Number of frames |
| $14 | L | Offset of the first frame |
| $18 | L | Offset of the frame it goes round to when it loops (0 = it does not) |
| $1C | L | That frame's number |
| $20 | W | Which of its file's tunes it is, from 1 (a SID's; 0 for a file of one) |
| $22 | W | How many tunes its file has (0 or 1: one) |
| $24 | W | Flags: bit 0, it plays on the YM2149 (silenced when it stops) |
| $28 | L | Offset of its title (zero-terminated) |

Then its samples (signed 8 bits, each on an even address) and the frames. A frame is a word, the number of writes, and that many writes of six bytes: the voice (`$30` for the YM2149, whose registers are $3000 into the sound chip's block), the register's offset divided by 4 (bit 7 set when the value is an offset in the song, such as a sample's address), and the value as the register takes it. A word $FFFF after the last frame ends the stream. MusicPos gives the second and the frame in it.

## NovaOS's tracker: the image

NovaOS's tracker (*Apps → Tracker*, `HD/system/apps/tracker.s`) edits `.amostrk` songs in the machine, but has no JSON reader, and no instrument compiler: the host reads a song into an image that the 68k code edits as it is (TRACKREAD), writes it back into the file (TRACKWRITE), and makes what is to be heard of it an `.n68s` (TRACKSONG; see [The system](26-system.md)). Every pattern has a place of its own, so nothing is moved in memory as patterns grow, are made, or are copied. What the image does not hold, the instruments above all, comes after the patterns as the song's JSON, and goes back into the file as it was, but for what the tracker changes in an instrument (TRACKINSTGET and TRACKINSTSET give and take its parameters in a block, `IP_…`). `nova68.i` names its parts `TRK_…`. The tracker's 303 Line and Drum Groove (`tracker_make.i`) are blocks of their own (`TMB_…`), drawn and changed by the 68k code and made and written by the host (TRACKMAKE). A ProTracker or FastTracker 2 module (`.mod`, `.xm`) is read into the image too, as the editor's tracker reads one (the same import that plays it): a new song whose instruments are its samples, which the host keeps until the song is saved and then writes beside it as WAV files, in `Samples/<module>/`, where the song names them. It plays in the tracker exactly as the module does in the player.

| Offset | Size | Contents |
| --- | --- | --- |
| $00 | L | `N68T` |
| $04 | W | Version, 1 |
| $06 | W | Channels, 3–32 |
| $08 | W | Speed, 1–31 |
| $0A | W | Tempo, 32–255 |
| $0C | W | Positions in the order list, 1–256 |
| $0E | W | Patterns, 1–256 |
| $10 | W | Instruments (their names at $600) |
| $12 | W | Flags: bit 0 channels have patterns of their own at some positions (the table at $10FE800; the image is its full $1102800 bytes long then), bit 1 a song for the YM chip (not played here) |
| $14 | L | The JSON's length, with its 0 |
| $18 | W | What TRACKSONG makes: 0 the song, 1 a pattern (looped), 2 a note, 3 a position (looped: its pattern, with the channels' own there) |
| $1A | W | The song from this position, the pattern, the note (MIDI, on the first channel, let go after four rows), the position |
| $1C | W | … from this row, –, with this instrument, from this row |
| $20 | 64 B | The title, UTF-8, ending with 0 |
| $60 | L | A 303's line tried in the song (its block's address, 0 none): TRACKSONG has it in what is heard, though it is not in the image |
| $64 | L | A drum groove tried, the same |
| $100 | 256 B | The song's file on the drive (`/Music/a.amostrk`), empty for one not saved yet; its samples are looked for from there |
| $200 | 256 × W | The order list: a pattern for each position |
| $400 | 256 × W | Each pattern's rows, 1–256 |
| $600 | 255 × 32 B | The instruments' names, UTF-8, ending with 0 |
| $2800 | 256 × 64 KB | The patterns: each 256 rows of 32 cells, a cell as in an `.n68s` (8 bytes) |
| $1002800 | – | The JSON of the rest, ending with 0 (at most 1008 KB) |
| $10FE800 | 256 × 32 × W | For each position the pattern each channel plays there instead of the position's, + 1; 0: the position's. Only there, and only looked at, with bit 0 of the flags |

## Sounds the host decodes: MP3

An MP3 is not played by the CPU at all: the host decodes it (with NLayer) and hands the sound chip its frames, 16-bit stereo at the MP3's rate, through the chip's stream (see [Sound](24-sound.md)). SONG gives a program an `N68P` header with a ring of 8192 frames after it; MusicPlay sets the stream on that ring and asks the host to play it (SOUNDPLAY), and from then on the host fills each half of the ring as the chip finishes playing it. MusicPos asks the host where it is (SOUNDPOS: the second and the frame in it), and at its end the song stops, as any song does; MusicStop stops it. A program that starts stops it too, as the ring is in memory the program may take.

| Offset | Size | Contents |
|--------|------|----------|
| $00 | L | `N68P` |
| $04 | L | The host's handle for it |
| $08 | L | Frames a second |
| $0C | L | Its length in frames (0 if not known) |
| $10 | L | Offset of its ring (64) |
| $14 | L | The ring's frames (8192) |

It is a cheat, as the computers of the time could not have done it: a 68040 at 100 MHz could decode an MP3 itself, but at a good part of its time.

**A YM song on the YM2149.** A YM song is the chip's registers frame by frame, and plays on the sound chip's own YM2149 ([Sound](24-sound.md#the-ym2149)): each frame the registers that changed, and the envelope's shape whenever the frame writes it (which starts it again, as on the chip), at the song's clock (the ST's 2 MHz, a CPC's 1 MHz …), its channels a little apart (A left, B in the middle, C right). The effects of YM5 and YM6, which ST players made with the MFP's timers, the chip does itself at the timer's rate: SID voices, digidrums (their samples in the song) and sync buzzers. YM2, YM3, YM3b, YM5 and YM6 files are read, packed by LHA (`-lh5-`, the file's CRC checked) or not.

**A SID song on Nova's voices.** A SID song (`.sid`, PSID or RSID, as the High Voltage SID Collection has them) is a C64 program with its own player. The host runs it on a 6502 of its own (every instruction, the undocumented ones SID players use too, and their cycles) in as much of a C64 as such players use, running on as the C64 does: the SID's registers, both CIAs' timers (the first's interrupts an IRQ, the second's an NMI), the VIC's raster line and its interrupt, and the kernal's interrupt entries and exits as stubs. Init runs first (an RSID song's may never return: it is the program, its own interrupts the music); a PSID song's play routine is then called at its rate, as its driver calls it, whenever the C64 waits (never in the middle of an interrupt); the driver has no code in the C64 (waiting is a return to $0000, where nothing runs), a PSID gets no IRQs of its own (a raster interrupt its init turns on is never acknowledged), and a play routine that never returns runs on as the program, its own loops its timing, as it would in its interrupt. The SID's registers are taken half way between two calls, and its three voices go to three of Nova's, which were made after them: the same four waves and their combinations (noise with another wave is silent, as the SID's soon is), ring modulation and sync from the voice before (which runs on while it is silent), the ADSR envelope with the SID's own times and its curve (`ENV_CURVE`: decay and release fast at first, then ever slower), its notes started and let go where the chip's own envelope, followed cycle by cycle, starts and lets them go, and the filter on the voices routed to it: the outputs its mode bits name added together, its cut-off as the song's SID goes (the 6581's, slowly and then steeply, unless the file says it was made for the 8580, whose cut-off goes up evenly), its resonance a Q from 0.707 to 1.7. It plays the song's first tune, or the one asked for (SONG's ARG3; in NovaOS's player ↑ and ↓), as long as HVSC's `Songlengths.md5` says when it is in a `DOCUMENTS` folder above the song (otherwise three minutes, at most ten). So the chip's envelope bug is followed too: a rate set below where its counter is makes it count on to its wrap first, so a note starts up to 33 ms late (or not at all, let go before), a release lowered waits as long before it falls, and a gate set and cleared before the attack's first step wraps the level round to full (a drum some players make so). Digitized sound, the volume register written thousands of times a frame (from NMIs, or in timed loops), is kept with each write's cycle and played as a sample of its own on a fourth voice (16 kHz, its 4 bits held between writes, the DC taken away); its voices then play at full volume. Players that need still more of a C64 (BASIC, the screen, the keyboard, a disk) play part of it, or not at all.

**An SNDH song on an Atari ST of the host's.** An SNDH song (`.sndh`, as the SNDH archive has them, packed by ICE 2.4 or not) is Atari ST music as its own 68000 code, which starts with three jumps: to init (D0 the tune, from 1), to exit and to play. The host runs it as the ST did, on a 68000 of its own (a second Musashi beside the machine's own CPU, in `native/st68`, with 24 address lines) in as much of an ST as such music uses: 4 MB of RAM, the YM2149 at $FF8800 (the same chip as the sound chip's, [Sound](24-sound.md#the-ym2149)), the MFP's four timers and their interrupts on level 6 with its vectors (SID voices, digidrums and sync buzzers are made with them), a VBL fifty times a second and TOS's 200 Hz timer C (counting `_hz_200`), also while init runs, TOS's variables a player reads (its memory, `_membot` to `_memtop`, the screen, `_sysbase` with TOS 2.06's version, the cookie jar low in memory, where players look), and of TOS the calls such music makes: GEMDOS's Super, Malloc, Mxalloc, Mfree and Mshrink (memory from `_membot` up), and Supexec, Giaccess, Xbtimer, Mfpint, Jenabint, Jdisint and Setexc. The host's own few routines sit at the very top of its RAM, where no player goes. The YM answers at odd addresses too (a byte written goes on both halves of the 68000's data bus), and the Microwire's mask turns while its bits are shifted out, as players wait for. It is an STE, and its cookies say so: its DMA sound plays 8-bit samples from RAM (mono or stereo, at 6, 12, 25 or 50 kHz, a frame looped or not, each frame's end counted by timer A in its event mode), and the Microwire sets the volumes and how the YM is mixed in. Init is called with the tune; play at the song's rate (50 times a second, or as its `TC`, `TA`, `TB`, `TD` or `!V` tag says), never in the middle of an interrupt. What its YM and its DMA put out is the sound, which the host plays into the sound chip's stream as it does an MP3's (an `N68P` header, its tune at $20 and how many at $22), for as long as its `TIME` tag says (otherwise three minutes). Its tags (`TITL`, `COMM`, `YEAR`, `RIPP`, `CONV`, `##`, `!#`) are what the player's Info shows. Not there: the Microwire's treble and bass, and the ST's screen and keyboard.
