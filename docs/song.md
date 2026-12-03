# Nova 68 – låtformatet (.n68s)

Låtar från trackern i AMOS Like Basic (`.amostrk`) konverteras till `.n68s`, ett binärt format som ROM:ens 68k-spelare läser direkt (MusicPlay i [rom.md](rom.md#trackerspelaren)):

```sh
dotnet run --project src/Nova68.Convert -- låt.amostrk [låt.n68s] [--samples mapp]
```

- **Byteordning:** allt är big endian.
- **Offset:** alla offset räknas från filens början, så spelaren lägger bara till filens adress.
- **Instrument:** instrumenten är förberäknade på samma sätt som `CompileInstrument` i AMOS Like Basic gör det. Spelaren kopierar deras registeravbild till ljudchipets röst och sköter bara det som händer per tick.

YM-låtar (maxYMiser) kan inte konverteras, eftersom Nova 68 inte har något YM2149-chip.

## Huvud

| Offset | Stl | Innehåll |
| --- | --- | --- |
| $00 | L | `N68S` |
| $04 | W | Formatversion, 1 |
| $06 | W | Antal kanaler, 3–32. Kanal *c* spelas på ljudchipets röst *c* |
| $08 | W | Speed: tick per rad, 1–31 |
| $0A | W | Tempo: 32–255, ger tempo · 0,4 tick per sekund |
| $0C | W | Antal platser i ordningslistan |
| $0E | W | Antal mönster |
| $10 | W | Antal instrument |
| $12 | W | Reserverat |
| $14 | L | Offset till ordningslistan: ett word per plats, mönstrets nummer |
| $18 | L | Offset till mönstertabellen: ett långord per mönster, offset till mönstret |
| $1C | L | Offset till instrumenten, 256 byte per instrument. Efter dem kommer standardinstrumentet (se nedan) |
| $20 | L | Offset till samplingarna |
| $24 | L | Samplingarnas storlek i byte |
| $28 | L | Offset till titeln, UTF-8, nollavslutad |
| $2C | – | Reserverat till $40 |

Om låten har egna ordningar per kanal ("channel order") är mönstren redan sammansatta, ett per unik plats i ordningslistan, precis som AMOS Like Basic gör innan den spelar.

## Mönster

Ett mönster börjar med antalet rader (W, 1–256). Därefter kommer raderna, och varje rad har en cell per kanal. En cell är 8 byte:

| Offset | Innehåll |
| --- | --- |
| 0 | Ton: 0 = ingen, $FF = släpp tonen, annars MIDI-nummer (C-4 = 60) |
| 1 | Instrument: 0 = inget, annars 1–255 |
| 2 | Volym: $FF = ingen, annars 0–64 |
| 3 | Effekt: tecknet (`'0'`–`'9'`, `'A'`–`'Z'`), 0 = ingen |
| 4 | Effektens parameter |
| 5 | Effekt 2: tecknet, 0 = ingen |
| 6 | Effekt 2:s parameter |
| 7 | 0 |

## Instrument (256 byte)

| Offset | Stl | Innehåll |
| --- | --- | --- |
| $00 | W | Flaggor: bit 0 sampling, bit 1 volymkuvert, bit 2 pankuvert, bit 3 LFO 1 i takt med låten, bit 4 LFO 2 i takt med låten, bit 5 eko i takt med låten |
| $02 | W | Startvolym för en ton med instrumentet, 0–64 |
| $04 | D | Instrumentets volym 0–1, IEEE double |
| $0C | L | Pan i procent, 16.16 |
| $10 | L | Utklingning efter släpp i ms, 16.16, 0 = ingen |
| $14 | W | LFO 1:s period i rader (när bit 3 är satt) |
| $16 | W | LFO 2:s period i rader (när bit 4 är satt) |
| $18 | W | Ekots tid i rader (när bit 5 är satt) |
| $1A | W | Tabellens loop-steg, −1 = stanna på sista steget |
| $1C | W | Antal tabellsteg |
| $1E | W | Reserverat |
| $20 | L | Offset till tabellen, 0 = ingen |
| $24 | L | Offset till volymkuvertet, 0 = inget |
| $28 | L | Offset till pankuvertet, 0 = inget |
| $2C | – | Reserverat till $40 |
| $40 | 40 × L | Registeravbild för röstregistren $10–$AC, i registrens enheter (se [registers.md](registers.md)). SMP_ADDR är en offset i filen |
| $E0 | 32 | Namnet, UTF-8, utfyllt med nollor |

**Standardinstrumentet** ligger direkt efter låtens instrument, alltså som instrument nummer antal + 1. Spelaren använder det för instrumentnummer som inte finns och för toner som spelas innan kanalen har fått något instrument, precis som DefaultInstrument i AMOS Like Basic.

**Registeravbilden** har samma värden som rösten får i AMOS Like Basic. Med ett volymkuvert är attacken 1,5 ms, decay 0, sustain 100 % och release 5 ms, så att kuvertet med punkter bestämmer.

**I takt med låten.** När en LFO eller ekot går i takt med låten innehåller avbilden 0 för takt och tid. Spelaren räknar då själv ut dem från tempo och speed: LFO-takten är tempo · 0,4 / speed / rader Hz, och ekots tid är rader · speed · 2500 / tempo ms.

### Tabellsteg (16 byte)

Ett steg per tick från tonens start.

| Offset | Stl | Innehåll |
| --- | --- | --- |
| 0 | B | Flaggor: bit 0 vågform, bit 1 pulsbredd, bit 2 osc 2:s tonhöjd |
| 1 | B | Vågform (WAVE) |
| 2 | W | 0 |
| 4 | L | Tonhöjd i halvtoner från tonen, 16.16 |
| 8 | L | Pulsbredd i procent, 16.16 |
| 12 | L | Osc 2:s tonhöjd i cent, 16.16 |

### Kuvert

| Stl | Innehåll |
| --- | --- |
| W | Antal punkter, minst 2 |
| W | Sustain-punkt, −1 = ingen |
| W | Loopens första punkt, −1 = ingen |
| W | Loopens sista punkt, −1 = ingen |
| *n* × (W, W) | Punkterna: tick från tonens start (den första är 0) och nivå 0–64. För pan är 0 vänster, 32 mitten och 64 höger |

## Samplingar

Samplingarna ligger efter varandra med jämn start. Instrumentets SMP_ADDR pekar ut sin sampling, och SMP_FORMAT anger formatet.

- **8-bitars mono:** WAV-filer i 8 bitar mono lagras som 8 bitar med tecken och blir exakt som i AMOS Like Basic.
- **Övriga:** allt annat (16, 24 och 32 bitar samt stereo) blir 16 bitar mono, precis som AMOS Like Basic blandar ihop kanalerna.
- **Saknade filer:** en sampling som inte hittas blir tom och tyst, som i AMOS Like Basic, och konverteraren varnar.

**Var filerna letas efter:** en absolut sökväg används som den är. En relativ sökväg, till exempel `Sound/Samples/choir.wav`, letas efter i låtens mapp och mapparna ovanför den, och sedan i mapparna som anges med `--samples`.
