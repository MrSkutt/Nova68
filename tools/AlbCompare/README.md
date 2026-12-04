# AlbCompare

Compares Nova 68's sound chip with the synth in AMOS Like Basic (ChiptuneSynth), sample by sample.

Each case is a tracker instrument that plays a note and is then released:
- **ALB** renders the case with `RenderSong`.
- **Nova** goes through the converter's `InstrumentCompiler` to the sound chip's registers.

So the comparison tests both the chip and the converter.

The cases are hand-written instruments covering every feature, plus every instrument in ALB's library and songs that has no table, point envelope or song-synced timing. Those three are handled per tick by the player, not by the chip.

- **Bit for bit:** that is what you get when the instrument's values fit 16.16 exactly (whole numbers, halves, quarters and so on).
- **Other values:** volumes such as 18.7 % and LFO rates such as 0.8 Hz are rounded to the nearest 1/65536. The difference is then at most about 7·10⁻⁴ (−63 dB). It is largest for sync and ring, where an edge can move by one sample.
- **Latest run:** the hand-written cases and 89 of 145 instruments matched bit for bit, and none differed by more than 7·10⁻⁴.

## Whole songs

`dotnet run -c Release -- songs [name]` plays ALB's songs in two ways and compares them sample by sample:
- **ALB:** with `RenderSong`.
- **Nova:** converted with `nova68-convert` and played by the ROM's 68k player in a Nova machine at 44.1 kHz.

There are two debugging aids:
- `ONLY=n` makes both play only channel *n*.
- `REGS=seconds` shows voice 0's registers around a point in time.

Latest result for the 17 songs:

| Difference | Songs |
| --- | --- |
| 0, bit for bit | sfx, shadow_play, snake |
| below 10⁻⁶ | glass_labyrinth, pixel_rush, steel_sprint |
| below 10⁻³ | acid_sunrise, deep_space, forest_morning, forest_song, frog_hop, game_over, solar_system, victory |
| 1.8–3.3 · 10⁻³ | neon_horizon, raster_dream, winter_evening |

The largest differences come from instruments with PWM rates such as 0.7 Hz, which are rounded in 16.16. The same channels match bit for bit when the rate is a whole number.

Requires `AmosLikeBasic` to sit next to `Nova 68`. The project is not part of the solution.

```sh
cd tools/AlbCompare && dotnet run -c Release
DUMP="Sync Lead" dotnet run -c Release   # shows where a case first differs
dotnet run -c Release -- songs           # whole songs
ONLY=3 dotnet run -c Release -- songs raster_dream
```
