# Nova 68 – specifikation (utkast)

Dec 3, 2026 · @Mattias Schütt

## Översikt och designprinciper

Nova 68 är en påhittad dator med en äkta 68040-processor, modern grafik och modernt ljud, och en inbyggd utvecklingsmiljö. Den ska kännas som Atari ST eller Amiga att programmera, men utan deras begränsningar och krångel.

- **Äkta 68k:** all kod körs som riktig 68040-maskinkod, så rmac, vasm, vbcc och gcc m68k fungerar direkt.
- **Enkelt framför tidstroget:** inga bitplanes, inga chip- och fast-RAM-uppdelningar, inga cykelexakta tricks. Hårdvaran är förutsägbar och väldokumenterad.
- **Lagom begränsad:** tillräckligt kraftfull för snygga spel och demos, men med fasta ramar (upplösning, kanaler, minne) så att det känns som en maskin och inte som en PC.
- **Allt i en låda:** en egen editor där man skriver, bygger och kör. Den virtuella maskinen startar i ett eget fönster när man kör ett program.
- **Samma beteende överallt:** samma program ska se och låta likadant på Windows, Linux, macOS och i webbläsaren.

## CPU, klocka och minneskarta

Maskinen har en 68040 med FPU på nominellt 100 MHz, 128 MB RAM i en enda platt adressrymd och all hårdvara som minnesmappade register.

- **CPU:** 68040-instruktionsuppsättning inklusive FPU, dvs. 68000 plus 020-tilläggen (32-bitars MUL/DIV, skalat index, bitfält, ojusterad åtkomst). FPU-instruktioner som riktiga 040 emulerar i mjukvara (t.ex. FSIN) finns i "hårdvara". Ingen MMU, så program körs i supervisor- eller user-läge utan virtuellt minne.
- **Tidsbudget:** emulatorn kör en fast cykelbudget per bildruta (cirka 1,67 miljoner cykler vid 60 Hz). Då beter sig programmen likadant på snabba och långsamma datorer.
- **Ett enda RAM:** grafik, ljud och kod delar samma minne. Skärmen och samplingarna kan alltså ligga var som helst i RAM, och registren pekar ut dem.

| Adress | Storlek | Innehåll |
| --- | --- | --- |
| $0000 0000 – $07FF FFFF | 128 MB | RAM (avbrottsvektorer längst ner) |
| $0800 0000 – $EFFF FFFF | – | Reserverat för större RAM i framtiden |
| $F000 0000 – $F00F FFFF | 1 MB | System-ROM (uppstart, rutiner, typsnitt) |
| $FF00 0000 | 64 kB | Systemregister (version, avbrott, timer) |
| $FF01 0000 | 64 kB | Videoregister och palett |
| $FF02 0000 | 64 kB | Blitter |
| $FF03 0000 | 64 kB | Ljud |
| $FF04 0000 | 64 kB | Tangentbord, mus och handkontroller |
| $FF05 0000 | 64 kB | Fil- och värd-gränssnitt |

Registren beskrivs i detalj i [registers.md](registers.md) och system-ROM:en i [rom.md](rom.md).

| Avbrottsnivå | Källa |
| --- | --- |
| 6 | Vertikal blank (varje bildruta) |
| 5 | Programmerbar timer |
| 4 | Ljudbuffert behöver fyllas |
| 3 | Blitter klar |
| 2 | Input-händelse |

## Grafik

Grafiken bygger på upp till fyra lager som läggs ovanpå varandra: en bitmapp, två tile-lager och ett spritelager. Allt ritas i en fast intern upplösning som skalas upp skarpt till fönstret.

| Läge | Upplösning | Färger | Användning |
| --- | --- | --- | --- |
| 0 | 320 × 180 | 256 ur palett | Retro, pixelgrafik |
| 1 | 640 × 360 | 256 ur palett | Standardläge |
| 2 | 640 × 360 | 65 536 (RGB565) | Bilder, mjuka toningar |
| 3 | 1280 × 720 | 256 ur palett | Högupplöst text och verktyg |

- **Palett:** 256 poster med 24-bitars färg plus 8-bitars alfa.
- **Radlistan ("copper"):** en lista i RAM som ändrar vilket videoregister som helst på en viss rad: palett, bakgrundsfärg, scroll, kartor, bitmappspekare och sprites. Det ger delad skärm, färgtoningar, rasterstaplar och sprites som återanvänds längre ner.
- **Bitmapplager:** en pekare till en framebuffer i RAM. Dubbelbuffring sker genom att byta pekare i vblank.
- **Två tile-lager:** 8×8 eller 16×16 tiles, kartor upp till 256×256, mjuk scrollning i båda riktningar och valbar parallax.
- **Sprites:** 256 hårdvarusprites, upp till 64×64 pixlar, med spegling, skalning, rotation, prioritet och genomskinlighet. Inga begränsningar per rad.
- **Blitter:** kopiera, fylla och blanda rektanglar, med maskfärg, alfa och enkel skalning. Den arbetar i bakgrunden och ger avbrott när den är klar.
- **Textläge i ROM:** inbyggt typsnitt och rutiner för utskrift, så att "Hello World" fungerar utan grafikkod.

## Ljud

Ljudchipet har 32 likadana röster med samma röstmodell som synthen i AMOS Like Basic (ChiptuneSynth), så att låtar från trackern där låter exakt likadant. Rösterna mixas till 48 kHz i 16-bitars stereo.

- **Röster (32 st):** varje röst är antingen synth eller sample. Synthen har två oscillatorer (fyrkant med pulsbredd, triangel, sågtand, sinus, brus och SID:ens kombinerade vågformer), ring och sync, filter (lågpass, högpass, bandpass) med eget kuvert, ADSR, två LFO:er, vibrato, eko, panorering och Amigans "LED"-filter.
- **Samplingar:** 8- eller 16-bitars direkt ur RAM, med valfri tonhöjd, volym, panorering och loop-punkter. En sampling ersätter oscillator 1, så samplade instrument kan ändå ha filter, LFO:er och eko.
- **Effekter:** en global reverb och delay som rösterna kan skicka till.
- **Strömmande ljud:** en ringbuffert där programmet kan skriva eget mixat ljud, med avbrott när bufferten behöver fyllas.
- **Uppspelning i ROM:** en tracker-spelare i 68k-assembler, som på Amigan, styr röstregistren varje tick: mönster, rader, ProTracker-effekterna och trackerns egna effekter, vågformstabeller och kuvert. Låtar från AMOS Like Basic (.amostrk) konverteras till ett binärt Nova-format. Registren är öppna, så program kan också skriva egna spelare, till exempel för MOD.

## Input, filer och system-ROM

All kontakt med omvärlden går via enkla register och ett litet ROM-API, så att man aldrig behöver bry sig om diskettformat eller drivrutiner.

- **Tangentbord:** både råa tangentkoder och tecken (UTF-8) i en kö, så att å, ä och ö fungerar direkt.
- **Mus:** absolut position, hjul och tre knappar.
- **Handkontroller:** upp till fyra st, med layout som en Xbox-kontroll. Tangentbordet kan mappas som kontroll.
- **Filer:** en vanlig mapp på värddatorn monteras som enhet. ROM-rutinerna är open, read, write, seek, close och list, och det finns inga diskettimages.
- **System-ROM:** anropas med TRAP #1 och ett funktionsnummer i D0, som GEMDOS på Atari ST. Den innehåller textutskrift, filhantering, minnesallokering, ladda bild (PNG) och ladda ljud (WAV).
- **Programformat:** .n68 har samma layout som Atari TOS PRG (kod, data, BSS och relokering), så rmac, vasm, vlink, vbcc och gcc kan generera det direkt. Programmet laddas till $0010 0000 och startas av ROM:en.

## Utvecklingsmiljö

Utvecklingsmiljön är ett eget fönster med editor, assembler och debugger, ungefär som AMOS eller Devpac. När man kör ett program startar den virtuella maskinen i ett eget fönster bredvid.

1. **Editor:** syntaxfärgning för 68k-assembler och Basic, flera filer i flikar, sök och ersätt. F5 assemblerar och startar maskinen med programmet.
2. **Assembler:** inbyggd, med syntax kompatibel med rmac, vasm och Devpac, så att gamla källkodsexempel går att använda.
3. **Monitor och debugger:** visar register, minne, disassembly och brytpunkter. Man kan stega en instruktion i taget, ta en bildruta i taget och se sprites och paletten live.
4. **Basic, steg två:** en Basic som är tydligt inspirerad av AMOS Like Basic men anpassad till Nova 68, med kommandon som `Sprite`, `Bob`, `Sam Play`, `Track Play` och `Screen`. Den kompileras till 68k-kod, så att Basic och assembler kan blandas, och spelar trackerlåtar och ljudeffekter via ROM:ens spelare.
5. **Externa verktyg:** vbcc eller gcc m68k för C. Emulatorn kan bevaka en mapp och starta om programmet automatiskt när filen ändras.

## Teknisk implementation

Emulatorn byggs som en .NET-lösning i C# och utvecklas i JetBrains Rider. Det färdiga programmet består av två fönster: editorn, byggd i Avalonia, och den virtuella maskinen, byggd med SDL3, som editorn startar när man kör.

| Projekt | Innehåll |
| --- | --- |
| Nova68.Core | CPU, minnesbuss, video, ljud och blitter, utan beroenden mot fönster |
| Nova68.Host | Fönster, ljudutgång och input via SDL3 |
| Nova68.Assembler | Den inbyggda 68k-assemblern |
| Nova68.Rom | System-ROM, skriven i 68k-assembler och byggd med assemblern ovan |
| Nova68.Editor | Editorn i Avalonia (kommer senare) |
| Nova68.Basic | Basic-kompilatorn (steg två) |
| Nova68.Tests | Enhetstester för CPU-instruktioner och hårdvaruregister |

- **CPU-kärna:** först Musashi (C) som ett litet inbyggt bibliotek som anropas från C#. Senare kan en egen C#-kärna skrivas, med Musashi som facit i testerna.
- **Ritning:** Core renderar till en pixelbuffert som Host visar som en textur. Uppskalningen sker med hela heltalsfaktorer och kantutjämning blir valbar.
- **Ljud:** Core fyller en ljudbuffert per bildruta och Host skickar den till ljudkortet.
- **Plattformar:** Windows, Linux och macOS direkt via .NET. Webbläsaren blir ett senare steg.

## Beslut och öppna frågor

| Fråga | Beslut |
| --- | --- |
| Namn | Nova 68 |
| Basic | Tydligt inspirerad av AMOS Like Basic, men anpassad till Nova 68 |
| Editor | Eget fönster i Avalonia, samma ramverk som AMOS Like Basic |
| Maskinens fönster | SDL3 med egen spelloop låst till skärmens uppdatering, för jämn grafik |
| Minne och fart | 128 MB RAM, 100 MHz |
| RAM-modell | Gemensamt RAM för allt, utan emulerad minneskonkurrens |
| Webbversion | Inte i början, Windows, Linux och macOS först |
| Tile-lager och sprites | Två tile-lager (8×8 eller 16×16, kartor upp till 256×256 som går runt) och 256 sprites upp till 64×64 med skalning, vridning, spegling, prioritet 0–3 och alfa. 8 bitar per pixel med palett, index 0 genomskinligt. Ingen gräns per rad |
| Ljudchip | 32 röster med ChiptuneSynths röstmodell (synth eller sample), portad från AMOS Like Basic |
| Tracker-uppspelning | 68k-spelare i ROM (`rom/music.s`, MusicPlay) som styr röstregistren per tick, driven av timern med ljudsynk. .amostrk konverteras till .n68s (se [song.md](song.md)) med `nova68-convert`. Verifierad mot AMOS Like Basic sampel för sampel |
| CPU | 68040 med FPU, emulerad av Musashi. Ingen egen CPU: vi behåller rmac, vasm, vbcc, gcc och befintlig 68k-kunskap |
| Uppstart | Emulatorn sätter SSP och PC från ROM-huvudet vid reset. ROM:en sätter VBR och fyller vektortabellen i RAM |
| ROM-bygge | Byggs med rmac tills Nova68.Assembler klarar det. Källkoden fungerar även i vasm. Den byggda ROM:en är incheckad |
| Programformat | Samma layout som TOS PRG, med fast laddadress och relokering. Startprogrammet kommer från värden via fil-gränssnittet |

## Framtida idéer

Idéer som ska vänta tills grundmaskinen fungerar, i ungefärlig prioritetsordning.

| Idé | Vad det innebär | Prioritet |
| --- | --- | --- |
| 4:3-retroläge | 320 × 240 eller 640 × 480 som visas med svarta kanter på sidorna. | Låg |
| DSP56001-modul | En valfri ljudprocessor som hyllning till Atari Falcon, programmerad i 56k-assembler. Hataris DSP-emulering kan återanvändas, men den är GPL-licensierad. | Låg, vill ha-listan |
| Webbversion | Nova 68 i webbläsaren via WebAssembly. | Låg |
