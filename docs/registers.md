Nu# Nova 68 – hårdvaruregister

Alla register är big endian. Storlek: **B** = byte, **W** = word (16 bitar), **L** = long (32 bitar).
Register kan läsas och skrivas med vilken storlek som helst. En byte- eller word-åtkomst träffar motsvarande del av registret.

## Uppstart

De två första långorden i ROM ($F000 0000) är start-SSP och start-PC, som vektor 0 och 1 på en vanlig 68k.
Vid reset läser emulatorn dem, och CPU:n startar i supervisor-läge med SR = $2700 och VBR = 0.
ROM:en (eller programmet) fyller sedan vektortabellen i RAM från adress 0.

Avbrott använder autovektorer: nivå *n* går till vektor 24 + *n*, alltså adress $60 + 4·*n*.
Vblank (nivå 6) hamnar därför på **$78**.

## Systemregister – $FF00 0000

| Offset | Namn | Stl | Åtkomst | Beskrivning |
| --- | --- | --- | --- | --- |
| $00 | SYS_ID | L | R | `$4E363801`: "N68" + version 1 |
| $10 | IRQ_PENDING | L | R / W1C | Bit *n* = avbrott på nivå *n* väntar. Skriv 1 till en bit för att kvittera |
| $14 | IRQ_ENABLE | L | RW | Bit *n* = nivå *n* får nå CPU:n. Bit 0 används inte |
| $18 | FRAME_COUNT | L | R | Antal bildrutor sedan reset |
| $20 | TIMER_CTRL | L | RW | Bit 0 = timern går, bit 1 = ljudsynk, bit 2 = första ticket direkt vid start. När bit 0 går från 0 till 1 startar räknaren om |
| $24 | TIMER_PERIOD | L | RW | Perioden i ljudsampel (48 kHz), 16.16 fixtal, minst 1. Gäller från nästa tick. 960 efter reset |
| $28 | TIMER_TICKS | L | R | Antal tick sedan timern startades |
| $2C | TIMER_TEMPO | L | RW | ProTracker-tempo (heltal). Sätter perioden till samplingsfrekvensen / (tempo · 0,4), räknat exakt som i AMOS Like Basic. Läses som 0 när perioden har skrivits direkt |

### Timern

Timern ger avbrott på nivå 5 (vektor $74). Den räknar i ljudets sampelklocka och inte i CPU-cykler, så att musik som spelas från timern ligger exakt i takt med ljudet.

- **Tick-räknaren** fungerar som i trackern i AMOS Like Basic: för varje sampel minskar en räknare med 1, och när den når 0 eller under blir det ett tick och perioden läggs till.
- **Första ticket** kommer därför ⌈period⌉ − 1 sampel efter start, och tick *k* kommer ⌈*k* · period⌉ − 1 sampel efter start.
- **Bråkdelsperioder** håller takten utan att glida. ProTrackers tempo *T* ger *T* · 0,4 tick per sekund, alltså perioden 120 000 / *T* sampel. Tempo 125 ger 960 och tempo 128 ger 937,5.
- **Ljudsynk (bit 1):** när timern tickar stannar ljudrenderingen på tickens sampel tills nivå 5 kvitteras i IRQ_PENDING. Allt avbrottsrutinen skriver till ljudchipet före kvitteringen hörs då exakt på tickens sampel, hur lång tid rutinen än tar. Kvittera därför sist i rutinen.

Avbrotten är nivåstyrda. Ett avbrott ligger kvar tills det kvitteras i IRQ_PENDING, så en avbrottsrutin måste kvittera innan `rte`:

```asm
vbl:    move.l  #$40,$ff000010      ; kvittera nivå 6
        rte
```

## Video – $FF01 0000

| Offset | Namn | Stl | Åtkomst | Beskrivning |
| --- | --- | --- | --- | --- |
| $00 | VID_MODE | W | RW | Grafikläge 0–3 (se nedan). Ogiltiga värden blir 0 |
| $02 | VID_CTRL | W | RW | Bit 0 = bitmapplagret på, bit 1 = radlistan på |
| $04 | VID_BITMAP | L | RW | Framebufferns adress i RAM |
| $08 | VID_WIDTH | W | R | Bredd i pixlar i aktuellt läge |
| $0A | VID_HEIGHT | W | R | Höjd i pixlar i aktuellt läge |
| $0C | VID_BACKDROP | L | RW | Bakgrundsfärg `$00RRGGBB`, syns där inget lager täcker |
| $10 | VID_COPPER | L | RW | Radlistans adress i RAM (se nedan) |
| $1000–$13FF | VID_PALETTE | L × 256 | RW | Palett, `$AARRGGBB` per post |

| Läge | Upplösning | Format | Framebuffer |
| --- | --- | --- | --- |
| 0 | 320 × 180 | 1 byte/pixel, palett | 57 600 byte |
| 1 | 640 × 360 | 1 byte/pixel, palett | 230 400 byte |
| 2 | 640 × 360 | 2 byte/pixel, RGB565 | 460 800 byte |
| 3 | 1280 × 720 | 1 byte/pixel, palett | 921 600 byte |

- Framebuffern är rad för rad utan utfyllnad: radlängden är bredd × byte per pixel.
- Bilden ritas i slutet av varje bildruta, och sedan begärs vblank. Om man byter VID_BITMAP i vblank-rutinen blir dubbelbuffringen ren.
- Om framebuffern inte ryms i RAM visas bakgrundsfärgen.
- Bitmapplagret är alltid ogenomskinligt. Palettens alfa används av tile-lagren och sprites.

### Lager och prioritet

Bilden byggs bakifrån och fram:

1. Bakgrundsfärgen
2. Sprites med prioritet 0
3. Bitmapplagret
4. Sprites med prioritet 1
5. Tile-lager 1
6. Sprites med prioritet 2
7. Tile-lager 0
8. Sprites med prioritet 3

- **Ordning inom en prioritet:** en sprite med högre nummer hamnar framför en med lägre.
- **Färger:** tiles och sprites är 8 bitar per pixel med palettindex. Index 0 är alltid genomskinligt. Palettens alfa (`$AA` i `$AARRGGBB`) blandar färgen med det som ligger bakom, där 255 är ogenomskinlig och 0 osynlig. ROM:ens palett har alfa 255. Glöm inte alfa när du skriver egna färger: `$FF5050` är `$00FF5050` och syns inte i tiles och sprites.
- **När registren läses:** de läses när bilden ritas i slutet av varje bildruta. Ändra dem i vblank så blir rörelserna jämna.

### Radlistan ("copper")

Radlistan ändrar videoregister mitt i bilden. Det används till delad skärm med delar som scrollar var för sig, grafik som pekas om, parallax i band, färgtoningar och rasterstaplar, och sprites som återanvänds längre ner.

Listan ligger i RAM, och VID_COPPER pekar ut den. Den är på när bit 1 i VID_CTRL är satt. Varje post är 8 byte:

| Offset | Stl | Innehåll |
| --- | --- | --- |
| 0 | W | Raden posten gäller. $FFFF avslutar listan |
| 2 | W | Registret, som offset i videoblocket ($0000–$3FFF). Bit 14 ($4000) betyder att värdet skrivs som word, annars som långord |
| 4 | L | Värdet. Vid word-skrivning används det nedre wordet |

- **Ordning:** posterna ska ligga i radordning. Alla poster för en rad utförs innan raden ritas, så poster för rad 0 gäller hela bilden från början. Högst 8192 poster per bildruta.
- **Vad som kan ändras:** alla videoregister, alltså lagren, scroll, kartor, tilegrafik, VID_BITMAP, bakgrundsfärg, palett och sprites. Undantagen är VID_MODE, de skrivskyddade storleksregistren och VID_COPPER, som inte byts mitt i bilden.
- **Bara den här bildrutan:** ändringarna gäller bara bildrutan som ritas. Varje bildruta börjar med registren som CPU:n har skrivit, så listan behöver bara innehålla avvikelserna, och CPU:n ser aldrig radlistans värden.
- **Rad *y* visar alltid rad *y* av det som pekas ut:** VID_BITMAP visar rad *y* i framebuffern, och ett tile-lager visar kartrad *y* + TL_SCROLLY. Ska en annan buffert eller karta börja från sin överkant på rad *L*, sätter man VID_BITMAP = bufferten − *L* · radlängd, eller TL_SCROLLY = önskad rad − *L*.
- **När den läses:** listan läses när bilden ritas i slutet av bildrutan. Bygg den i vblank.

### Tile-lager – $FF01 0100 och $FF01 0120

Två lager, *n* = 0 och 1, på $FF01 0100 + *n* · $20.

| Offset | Namn | Stl | Beskrivning |
| --- | --- | --- | --- |
| $00 | TL_CTRL | W | Bit 0 = lagret på, bit 1 = tiles 16 × 16 pixlar (annars 8 × 8) |
| $02 | TL_MAPW | W | Kartans bredd i tiles, 1–256 |
| $04 | TL_MAPH | W | Kartans höjd i tiles, 1–256 |
| $08 | TL_MAP | L | Kartans adress i RAM. Ett word per tile, rad för rad |
| $0C | TL_TILES | L | Tilegrafikens adress. Tile *t* ligger på TL_TILES + *t* · 64 (8 × 8) eller *t* · 256 (16 × 16), rad för rad |
| $10 | TL_SCROLLX | L | Var lagret börjar, i pixlar med tecken |
| $14 | TL_SCROLLY | L | |

- **Kartposten:** bit 0–11 är tilens nummer (0–4095), bit 12 speglar vågrätt och bit 13 lodrätt.
- **Kartan går runt** åt alla håll, så att scrolla i all oändlighet är bara att räkna upp TL_SCROLLX.
- **Parallax** får man genom att scrolla lagren olika fort.

### Sprites – $FF01 2000

256 sprites, *n* = 0–255, på $FF01 2000 + *n* · $20.

| Offset | Namn | Stl | Beskrivning |
| --- | --- | --- | --- |
| $00 | SPR_CTRL | W | Bit 0 = på, bit 1 = spegla vågrätt, bit 2 = spegla lodrätt, bit 4–5 = prioritet 0–3 |
| $02 | SPR_ALPHA | W | Genomskinlighet: 0 ogenomskinlig – 255 osynlig |
| $04 | SPR_X | L | Vänsterkant i pixlar, 16.16 (delpixlar för mjuk rörelse) |
| $08 | SPR_Y | L | Överkant i pixlar, 16.16 |
| $0C | SPR_IMAGE | L | Bildens adress i RAM: 8 bitar per pixel, rad för rad, bredd × höjd byte |
| $10 | SPR_W | W | Bredd 1–64 |
| $12 | SPR_H | W | Höjd 1–64 |
| $14 | SPR_SCALEX | L | Skala, 16.16. 0 räknas som 1,0 |
| $18 | SPR_SCALEY | L | |
| $1C | SPR_ANGLE | W | Vridning medurs, 65536 = ett varv |

- **Skalning och vridning** sker runt spritens mitt, alltså (X + bredd/2, Y + höjd/2). Utan skalning och vridning hamnar bildens övre vänstra hörn på (X, Y).
- **Gränser:** det finns ingen gräns för hur många sprites som får synas på en rad.

## Ljud – $FF03 0000

Ljudchipet har 32 röster med samma röstmodell som synthen i AMOS Like Basic. Varje röst är en synth med två oscillatorer, eller spelar en sampling ur RAM i stället för oscillator 1. Rösterna mixas till 48 kHz i 16-bitars stereo. Instrument från trackern i AMOS Like Basic låter likadant, och det kontrolleras sampel för sampel med `tools/AlbCompare`.

Röst *n* ligger på $FF03 0000 + *n* · $100. Alla register är långord.

- **Fixtal:** bråkvärden är 16.16 fixtal med tecken (`#60<<16` = 60,0), i samma enheter som instrumenten i trackern: halvtoner, Hz, ms, procent och cent. Heltalsvärden blir exakta.
- **Heltal:** register märkta *heltal* är vanliga heltal.
- **Rätt sampel:** ljudet renderas fram till den aktuella CPU-cykeln innan ett register ändras, så en ändring hörs på rätt sampel inom bildrutan.
- **Själva musiken:** rösterna sköter allt som händer per sampel. Toner, effekter, vågformstabeller och kuvert med punkter sköts per tick av en spelare i 68k-kod, som skriver registren.

| Offset | Namn | Enhet | Beskrivning | Efter reset |
| --- | --- | --- | --- | --- |
| $00 | CMD | heltal | Skriv: 1 key on, 2 key off, 3 tysta direkt, 4 töm ekot. Läs: bit 0 = rösten låter, bit 8–10 = kuvertets fas (0 av, 1 attack, 2 decay, 3 sustain, 4 release) | – |
| $04 | PITCH | halvtoner | Tonhöjd med MIDI-numrering, A4 = 69. Frekvensen är 440 · 2^((*n* − 69) / 12) | 60 |
| $08 | VOLUME | procent | Volym 0–100 | 30 |
| $0C | PAN | procent | −100 vänster, 0 mitten, 100 höger | 0 |
| $10 | WAVE | heltal | Oscillator 1: 0 fyrkant, 1 triangel, 2 sågtand, 3 brus, 4 puls, 5 reserverad, 6 sinus, 7 puls & såg, 8 puls & triangel, 9 såg & triangel, 10 puls & såg & triangel (SID:ens kombinerade vågformer) | 0 |
| $14 | OSC2 | heltal | Bit 0–7: vågform + 1 för oscillator 2, 0 = av. Bit 8–9: 0 mixas in, 1 ringmodulerar oscillator 1, 2 synkar oscillator 1 | 0 |
| $18 | OSC2_PITCH | cent | Oscillator 2:s tonhöjd från tonen | 0 |
| $1C | OSC2_MIX | procent | Andel av oscillator 2 i ljudet | 50 |
| $20 | PULSEWIDTH | procent | Pulsbredd 1–99 för puls och de kombinerade vågformerna | 25 |
| $24 | PWM_DEPTH | procent | Pulsbreddsmodulering 0–49 | 0 |
| $28 | PWM_RATE | Hz | Pulsbreddsmoduleringens takt | 0 |
| $2C | ATTACK | ms | | 20 |
| $30 | DECAY | ms | | 50 |
| $34 | SUSTAIN | procent | | 70 |
| $38 | RELEASE | ms | | 100 |
| $3C | FILTER | heltal | Bit 0–1: 0 av, 1 lågpass, 2 högpass, 3 bandpass. Bit 8: Amigans "LED"-filter (lågpass 3,3 kHz) | 0 |
| $40 | CUTOFF | Hz | Brytfrekvens 20–18 000 | 2000 |
| $44 | RESONANCE | procent | 0–98 | 0 |
| $48 | FENV_DEPTH | Hz | Filterkuvertets djup, ±18 000 | 0 |
| $4C | FENV_ATTACK | ms | Filterkuvertet stiger linjärt | 5 |
| $50 | FENV_DECAY | ms | och faller sedan exponentiellt | 200 |
| $54 | VIB_DEPTH | cent | Vibrato | 0 |
| $58 | VIB_RATE | Hz | | 6 |
| $5C | MOD_SOURCE | heltal | Bit 0–7: röst + 1 som ringmodulerar den här, bit 8–15: röst + 1 som synkar den. 0 = ingen | 0 |
| $60 | ECHO_TIME | ms | 1–2000 | 300 |
| $64 | ECHO_FB | procent | Hur mycket av ekot som kommer tillbaka, 0–90 | 40 |
| $68 | ECHO_MIX | procent | Ekots styrka, 0 = av. Ekot töms när det slås på | 0 |
| $6C | SMP_ADDR | heltal | Samplingens adress i RAM. En ny adress startar från början | 0 |
| $70 | SMP_LENGTH | heltal | Längd i ramar | 0 |
| $74 | LOOP_START | heltal | Ram | 0 |
| $78 | LOOP_END | heltal | Ram. Högst LOOP_START betyder ingen loop | 0 |
| $7C | SMP_RATE | heltal | Samplingens egen takt i Hz | 44100 |
| $80 | SMP_NOTE | halvtoner | Tonen där samplingen spelas i sin egen takt | 60 |
| $84 | SMP_FORMAT | heltal | 0 = oscillator, 1 = 8 bitar med tecken, 2 = 16 bitar med tecken (big endian), mono | 0 |
| $88 | SMP_POS | heltal | Läs- och skrivbar position i samplingen, i hela ramar | 0 |
| $90 | LFO1 | heltal | Bit 0–7 form: 0 sinus, 1 triangel, 2 fyrkant, 3 såg upp, 4 såg ner, 5 slump. Bit 8–15 mål: 0 av, 1 tonhöjd, 2 volym, 3 cutoff, 4 resonans, 5 pulsbredd, 6 osc 2:s tonhöjd, 7 osc 2-mix, 8 pan. Bit 16: börja om vid key on | 0 |
| $94 | LFO1_RATE | Hz | 0–100 | 0 |
| $98 | LFO1_DEPTH | se text | Cent för tonhöjd, halvtoner för cutoff, annars procent | 0 |
| $9C | LFO1_DELAY | ms | Tid tills LFO:n nått fullt djup efter key on | 0 |
| $A0–$AC | LFO2… | | Som LFO1 | |

**Key on** startar kuvertet från nuvarande nivå (utan klick) och startar om filterkuvertet, vibratot, LFO:ernas fördröjning och LFO:er med bit 16. Samplingen startar också om. Oscillatorernas fas fortsätter där den var.

**Globala register**, $FF03 2000:

| Offset | Namn | Enhet | Beskrivning |
| --- | --- | --- | --- |
| $00 | AUD_RATE | heltal | Samplingsfrekvensen, 48000 (läs) |
| $04 | AUD_MASTER | procent | Huvudvolym, 100 efter reset |

Mixningen: en röst i mitten är lika stark på båda sidorna. Åt sidan tonas den andra sidan ut. Summan går genom en mjuk klippning över ±0,75.

*Kommer senare: global reverb och delay samt en ringbuffert för strömmande ljud med avbrott.*

## Fil- och värd-gränssnittet – $FF05 0000

En mapp på värddatorn monteras som enhet. Programmet skriver argumenten och sedan kommandot, och svaret finns direkt i HOST_RESULT. Negativa svar är felkoder.

| Offset | Namn | Stl | Åtkomst | Beskrivning |
| --- | --- | --- | --- | --- |
| $00 | HOST_CMD | L | W | Kommandot. Det körs när registret skrivs |
| $04 | HOST_ARG0 | L | RW | Argument 0 |
| $08 | HOST_ARG1 | L | RW | Argument 1 |
| $0C | HOST_ARG2 | L | RW | Argument 2 |
| $10 | HOST_RESULT | L | R | Svar från senaste kommandot |

| Kommando | Namn | ARG0 | ARG1 | ARG2 | Svar |
| --- | --- | --- | --- | --- | --- |
| 1 | OPEN | Sökväg (UTF-8, nollavslutad) | Läge | – | Handtag 1–16 |
| 2 | CLOSE | Handtag | – | – | 0 |
| 3 | READ | Handtag | Buffert | Längd | Antal lästa byte, 0 vid filslut |
| 4 | WRITE | Handtag | Buffert | Längd | Antal skrivna byte |
| 5 | SEEK | Handtag | Position (med tecken) | 0 början, 1 nuvarande, 2 slutet | Ny position |
| 6 | BOOTPATH | Buffert | Buffertens storlek | – | Startprogrammets längd, 0 = inget |

- **Lägen:** 0 läsa, 1 skriva (skapar eller tömmer), 2 läsa och skriva (befintlig fil), 3 lägga till i slutet (skapar om den saknas).
- **Sökvägar** är relativa till den monterade mappen. Både `/` och `\` fungerar som avgränsare, och en inledande `/` betyder enhetens rot. Sökvägar som pekar ut ur mappen ger åtkomstfel.
- **Buffertar** måste ligga helt i RAM.
- **Felkoder:** −1 finns inte, −2 ogiltigt handtag, −3 åtkomst nekad, −4 för många öppna filer, −5 I/O-fel, −6 ogiltigt argument, −7 ingen enhet monterad, −8 okänt kommando.

*Kommer senare: blitter och input.*
