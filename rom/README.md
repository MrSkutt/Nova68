# System-ROM

68k-källkod för Nova 68:s system-ROM, beskriven i [docs/rom.md](../docs/rom.md).

| Fil | Innehåll |
| --- | --- |
| `nova68.s` | ROM:en: uppstart, textskärm, undantag och TRAP #1-API:t |
| `font8x8.s` | Systemtypsnittet, 8×8 Latin-1 (font8x8, public domain) |
| `nova68.rom` | Den byggda ROM:en, incheckad |

Byggs tills vidare med vasm, senare med Nova68.Assembler. Hårdvarudefinitionerna delas med programmen och ligger i `sdk/hardware.i`.
`dotnet build` bygger om ROM:en när källfilerna ändrats, om `vasmm68k_mot` finns i PATH:

```sh
vasmm68k_mot -Fbin -m68040 -quiet -I../sdk -o nova68.rom nova68.s
```

vasm finns inte i Homebrew. Ladda ner källkoden från http://sun.hasenbraten.de/vasm/
och bygg med `make CPU=m68k SYNTAX=mot`.
