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

*Kommer senare: tile-lager, sprites, radlistan ("copper"), blitter, ljud och input.*
