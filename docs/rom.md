# Nova 68 – system-ROM

System-ROM:en ligger på $F000 0000 och är skriven i 68k-assembler (`rom/nova68.s`).
Den startar maskinen, visar en textskärm, laddar och kör program, spelar trackerlåtar och erbjuder ett litet API via `TRAP #1`.

## Uppstart

1. Emulatorn läser start-SSP och start-PC från ROM-huvudet. CPU:n startar i supervisor-läge med SR = $2700.
2. ROM:en sätter VBR = 0, nollställer sina variabler och fyller vektortabellen i RAM.
   Alla vektorer från 2 och uppåt går till felskärmen, utom vblank (nivå 6, $78) och TRAP #1 ($84).
3. Videon ställs i läge 1 (640 × 360) med textskärmen som bitmapp, och paletten fylls i.
4. Vblank slås på, avbrotten släpps fram (SR = $2000) och startskärmen visas.
5. ROM:en frågar fil-gränssnittet om ett startprogram (BOOTPATH). Finns ett, laddas och körs det, se [Program](#program).
6. Annars, och när programmet är klart, går ROM:en i tomgång med en blinkande markör.

## ROM-huvud

| Offset | Stl | Innehåll |
| --- | --- | --- |
| $00 | L | Start-SSP ($0001 0000) |
| $04 | L | Start-PC |
| $08 | L | `N68R` |
| $0C | L | Version: övre word = huvudversion, nedre = delversion. 0.1 = `$00000001` |
| $10 | L | Adress till systemtypsnittet: 256 tecken (Latin-1) × 8 byte, bit 7 = vänstra pixeln |
| $14 | L | Första RAM-adress som ROM:en inte använder ($0010 0000) |
| $18 | – | Reserverat (nollor) till $20 |

## RAM som ROM:en använder

| Adress | Innehåll |
| --- | --- |
| $0000 0000 – $0000 03FF | Vektortabellen |
| $0000 0400 – $0000 0FFF | ROM:ens variabler och buffertar (internt, kan ändras mellan versioner) |
| $0000 1000 – $0000 20FF | Trackerspelarens tillstånd (internt) |
| $0000 2100 – $0000 FFFF | Supervisor-stacken, växer nedåt från $0001 0000 |
| $0001 0000 – $0004 83FF | Textskärmens framebuffer, 640 × 360 byte |
| $0010 0000 – | Programmet: text, data och BSS. Därefter ledigt |
| – $07FF FFFF | Programmets stack, växer nedåt från $0800 0000 |

## Textskärmen

80 × 45 tecken à 8 × 8 pixlar i läge 1. Färgerna är palettindex, och standard är text 14 på bakgrund 0.

- Text skrivs som UTF-8 och visas med Latin-1-typsnittet, så å, ä och ö fungerar direkt. Tecken utanför Latin-1 blir `?`.
- Radbrytningen är fördröjd: efter tecken nummer 80 står markören kvar i kolumn 80 tills nästa tecken skrivs.
- När texten går förbi sista raden rullar skärmen upp en rad.
- Styrtecken: 8 backsteg, 9 tabb (var 8:e kolumn), 10 ny rad, 12 rensa skärmen, 13 radstart. Andra ignoreras.

## Palett

| Index | Innehåll |
| --- | --- |
| 0–15 | Standardfärger: 0 svart, 1 mörkblå, 2 blå, 3 ljusblå, 4 cyan, 5 mörkgrön, 6 grön, 7 gul, 8 orange, 9 röd, 10 rosa, 11 lila, 12 brun, 13 grå, 14 ljusgrå, 15 vit |
| 16–231 | Färgkub 6 × 6 × 6: index = 16 + 36·r + 6·g + b, där varje steg är 51 |
| 232–255 | Gråskala från 8 till 238 i steg om 10 |

## API – TRAP #1

Funktionsnumret läggs i D0 och svaret kommer i D0. Alla andra register bevaras.
Ett okänt funktionsnummer ger D0 = −1. Övriga funktioner ger D0 = 0 om inget annat står.

```asm
        include "nova68.i"      ; från sdk/

        lea     hello(pc),a0
        rom     ROM_PRINT       ; moveq #ROM_PRINT,d0 + trap #1
        ...
hello:  dc.b    "Hej världen!",10,0
```

| D0 | Namn | In | Ut |
| --- | --- | --- | --- |
| 0 | Version | – | D0 = ROM-versionen |
| 1 | PutChar | D1.L = Unicode-tecken | – |
| 2 | Print | A0 = nollavslutad UTF-8-sträng | – |
| 3 | Locate | D1.W = kolumn 0–79, D2.W = rad 0–44 (kläms) | – |
| 4 | Cls | – | Skärmen rensas med bakgrundsfärgen och markören hamnar i 0, 0 |
| 5 | SetColor | D1.B = textfärg, D2.B = bakgrundsfärg | – |
| 6 | WaitVbl | – | D0 = vblank-räknaren efter nästa vblank |
| 7 | PrintHex | D1.L = värde, D2 = antal siffror 1–8 | – |
| 8 | PrintDec | D1.L = tal med tecken | – |
| 9 | GetCursor | – | D0 = kolumn << 16 \| rad |
| 10 | SetVblHook | A0 = rutin eller 0 | – |
| 11 | Open | A0 = sökväg, D1 = läge | D0 = handtag eller felkod |
| 12 | Close | D1 = handtag | D0 = 0 eller felkod |
| 13 | Read | D1 = handtag, A0 = buffert, D2 = längd | D0 = antal byte eller felkod |
| 14 | Write | D1 = handtag, A0 = buffert, D2 = längd | D0 = antal byte eller felkod |
| 15 | Seek | D1 = handtag, D2 = position, D3 = varifrån (0–2) | D0 = ny position eller felkod |
| 16 | Exit | D1 = slutkod | Kommer inte tillbaka. D0 = −1 om inget program kör |
| 17 | Load | A0 = sökväg, A1 = buffert, D1 = högst så många byte | D0 = antal lästa byte eller felkod |
| 18 | MusicPlay | A0 = .n68s-låt i RAM, D1 ≠ 0: börja om vid slutet | D0 = 0, eller −22 om det inte är en låt |
| 19 | MusicStop | – | Låtens röster släpps |
| 20 | MusicPos | – | D0 = plats << 16 \| rad, eller −1 om ingen låt spelar |

- **WaitVbl** använder `STOP` och sätter avbrottsmasken till 0 tills anropet är klart. Den får inte anropas från en avbrottsrutin, och vblank måste vara påslaget i IRQ_ENABLE.
- **Filfunktionerna** går direkt till fil-gränssnittet. Lägen och felkoder finns i [registers.md](registers.md#fil--och-värd-gränssnittet--ff05-0000).
- **SetVblHook:** rutinen anropas med `JSR` från ROM:ens vblank-rutin, efter att avbrottet är kvitterat, och avslutas med `RTS`. Alla register sparas runt anropet.

## Program

Ett program är en `.n68`-fil med samma layout som Atari TOS PRG. Därför kan rmac (`-p`), vasm (`-Ftos`), vlink, vbcc och gcc för Atari bygga program direkt:

```sh
rmac -p -m68040 -i sdk -o hello.n68 hello.s
vasmm68k_mot -Ftos -m68040 -quiet -I sdk -o hello.n68 hello.s   # samma sak med vasm
```

| Offset | Stl | Innehåll |
| --- | --- | --- |
| $00 | W | `$601A` |
| $02 | L | Textens storlek |
| $06 | L | Datats storlek |
| $0A | L | BSS-storlek |
| $0E | L | Symboltabellens storlek (hoppas över) |
| $12 | 2 × L | Reserverat |
| $1A | W | 0 = relokeringstabell finns, annars körs programmet utan relokering |
| $1C | – | Text, data, symboler och sist relokeringstabellen |

Relokeringstabellen börjar med offset till första långordet som ska relokeras (0 = inga). Därefter kommer en byte per långord: avståndet till nästa, där 1 betyder "gå 254 byte" och 0 avslutar tabellen.

**Laddning.** Text och data läses till $0010 0000, BSS nollas och tabellens långord får laddadressen tillagd.

**Start.** Programmet startar i supervisor-läge med följande:

| Register | Värde |
| --- | --- |
| SR | $2000, avbrotten påslagna |
| A0 | Laddadressen, $0010 0000 |
| A1 | Första lediga adress efter BSS (jämn) |
| SP | $0800 0000, RAM:ets slut |
| D0–D7 | 0 |

**Slut.** Programmet avslutas med `RTS` (slutkod i D0) eller med Exit (funktion 16). ROM:en sätter då tillbaka vektorerna, videon och avbrotten, rensar skärmen och skriver "Programmet avslutades med kod *n*."

**Laddfel** visas på textskärmen, till exempel "Kunde inte starta prog.n68: filen finns inte". Två felkoder kommer från ROM:en själv: −20 inte ett Nova 68-program och −21 programmet ryms inte i RAM.

## Trackerspelaren

ROM:en spelar låtar från trackern i AMOS Like Basic, konverterade till `.n68s` (se [song.md](song.md)). Låten läses in i RAM, till exempel med Load, och startas med MusicPlay:

```asm
        lea     songfile,a0
        move.l  a5,a1                   ; ledigt RAM
        move.l  #4*1024*1024,d1
        rom     ROM_LOAD
        move.l  a5,a0
        moveq   #1,d1                   ; loopa
        rom     ROM_MUSICPLAY
```

**Hur den fungerar.** Spelaren är 68k-kod i `rom/music.s` och följer trackern i AMOS Like Basic funktion för funktion:
- **Timern:** den drivs av timern på nivå 5 med låtens tempo (TIMER_TEMPO) och ljudsynk, så allt den skriver till ljudchipet hörs på tickens sampel.
- **Räkningen:** tonhöjd, volym, kuvert och pan räknas i FPU:n, som AMOS Like Basic gör med double.
- **Röster:** kanal *c* spelas på ljudchipets röst *c*. Röster ovanför låtens kanaler är lediga för programmet.
- **Medan låten spelar** använder spelaren timern, vektor $74 och nivå 5 i IRQ_ENABLE. Programmet får inte ändra dem då.

**Effekter.** Alla trackerns effekter fungerar:
- **ProTracker:** 0–F, E0–EE.
- **Trackerns egna:** G, H, I, J, K, L, P, R, T, V och W.
- **Övrigt:** volymkolumnen, vågformstabeller, kuvert med punkter för volym och pan, utklingning, samt LFO:er och eko i takt med låten.

**Saknas än:** EFx (ProTrackers "invert loop") och GHOST-lägets Q.

**Jämfört med AMOS Like Basic.** `tools/AlbCompare songs` spelar alla låtarna i AMOS Like Basic i båda och jämför sampel för sampel:
- **Bit för bit lika:** de låtar och kanaler vars instrument har värden som går jämnt upp i 16.16 är bit för bit lika.
- **Övriga:** de skiljer sig med som mest omkring 3·10⁻³. Det beror på att PWM- och LFO-takter som 0,7 Hz avrundas i registren.

## Felskärmen

Ett ohanterat undantag skriver en rad i vitt på rött och stannar maskinen:

```
*** Undantag 4 (otillåten instruktion) vid $00100000 ***
```

Vektorerna 2–11 får namn: bussfel, adressfel, otillåten instruktion, division med noll, CHK, TRAPV, privilegiebrott, trace, line A och line F.

## Bygga

ROM:en byggs med rmac som en del av `dotnet build` (Nova68.Core) när källfilerna har ändrats:

```sh
rmac -fr -m68040 -i../sdk -o nova68.rom nova68.s
```

- **Incheckad ROM:** den byggda `rom/nova68.rom` är incheckad, så en assembler behövs bara när man ändrar i ROM:en.
- **Om rmac saknas** ger bygget en varning och använder den incheckade filen.
- **vasm:** källkoden fungerar också med vasm, via `dotnet build -p:RomAssembler=vasm`.
