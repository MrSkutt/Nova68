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

Avbrotten är nivåstyrda. Ett avbrott ligger kvar tills det kvitteras i IRQ_PENDING, så en avbrottsrutin måste kvittera innan `rte`:

```asm
vbl:    move.l  #$40,$ff000010      ; kvittera nivå 6
        rte
```

## Video – $FF01 0000

| Offset | Namn | Stl | Åtkomst | Beskrivning |
| --- | --- | --- | --- | --- |
| $00 | VID_MODE | W | RW | Grafikläge 0–3 (se nedan). Ogiltiga värden blir 0 |
| $02 | VID_CTRL | W | RW | Bit 0 = bitmapplagret på |
| $04 | VID_BITMAP | L | RW | Framebufferns adress i RAM |
| $08 | VID_WIDTH | W | R | Bredd i pixlar i aktuellt läge |
| $0A | VID_HEIGHT | W | R | Höjd i pixlar i aktuellt läge |
| $0C | VID_BACKDROP | L | RW | Bakgrundsfärg `$00RRGGBB`, syns när bitmapplagret är av |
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
- Palettens alfa används inte än. Den är till för tile- och spritelagren.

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

*Kommer senare: tile-lager, sprites, radlistan ("copper"), blitter, ljud och input.*
