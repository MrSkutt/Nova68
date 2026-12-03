# AlbCompare

Jämför Nova 68:s ljudchip med synthen i AMOS Like Basic (ChiptuneSynth) sampel för sampel.

Varje fall är ett trackerinstrument som spelar en ton och sedan släpps:
- **ALB** renderar fallet med `RenderSong`.
- **Nova** går via konverterarens `InstrumentCompiler` till ljudchipets register.

Jämförelsen prövar alltså både chipet och konverteraren.

Fallen är dels handskrivna instrument som täcker alla funktioner, dels alla instrument i ALB:s bibliotek och låtar som inte har tabell, kuvert med punkter eller takt efter låten. De tre sköts per tick av spelaren och inte av chipet.

- **Bit för bit lika:** det blir det när instrumentets värden går jämnt upp i 16.16 (heltal, halvor, kvartar och så vidare).
- **Övriga värden:** volymer som 18,7 % och LFO-takter som 0,8 Hz avrundas till närmaste 1/65536. Skillnaden blir då som mest omkring 7·10⁻⁴ (−63 dB). Störst är den för sync och ring, där en flank kan flyttas ett sampel.
- **Senast:** de handskrivna fallen och 89 av 145 instrument var bit för bit lika, och inget skilde mer än 7·10⁻⁴.

## Hela låtar

`dotnet run -c Release -- songs [namn]` spelar ALB:s låtar på två sätt och jämför dem sampel för sampel:
- **ALB:** med `RenderSong`.
- **Nova:** konverterade med `nova68-convert` och spelade av ROM:ens 68k-spelare i en Nova-maskin i 44,1 kHz.

Det finns två hjälpmedel för felsökning:
- `ONLY=n` låter båda spela bara kanal *n*.
- `REGS=sekunder` visar röst 0:s register runt en tidpunkt.

Senaste resultatet för de 17 låtarna:

| Skillnad | Låtar |
| --- | --- |
| 0, bit för bit | sfx, shadow_play, snake |
| under 10⁻⁶ | glass_labyrinth, pixel_rush, steel_sprint |
| under 10⁻³ | acid_sunrise, deep_space, forest_morning, forest_song, frog_hop, game_over, solar_system, victory |
| 1,8–3,3 · 10⁻³ | neon_horizon, raster_dream, winter_evening |

De största skillnaderna kommer från instrument med PWM-takter som 0,7 Hz, som avrundas i 16.16. Samma kanaler är bit för bit lika när takten är ett heltal.

Kräver att `AmosLikeBasic` ligger bredvid `Nova 68`. Projektet ingår inte i lösningen.

```sh
cd tools/AlbCompare && dotnet run -c Release
DUMP="Sync Lead" dotnet run -c Release   # visar var ett fall först skiljer sig
dotnet run -c Release -- songs           # hela låtar
ONLY=3 dotnet run -c Release -- songs raster_dream
```
