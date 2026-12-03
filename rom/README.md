# System-ROM

68k-källkod för Nova 68:s system-ROM, beskriven i [docs/rom.md](../docs/rom.md).

| Fil | Innehåll |
| --- | --- |
| `nova68.s` | ROM:en: uppstart, textskärm, programladdning, undantag och TRAP #1-API:t |
| `font8x8.s` | Systemtypsnittet, 8×8 Latin-1 (font8x8, public domain) |
| `nova68.rom` | Den byggda ROM:en, incheckad |

Hårdvarudefinitionerna delas med programmen och ligger i `sdk/hardware.i`.

Byggs med rmac tills Nova68.Assembler klarar det. `dotnet build` bygger om ROM:en när källfilerna har ändrats:

```sh
rmac -fr -m68040 -i../sdk -o nova68.rom nova68.s
```

Källkoden hålls i en syntax som både rmac och vasm förstår, så `dotnet build -p:RomAssembler=vasm` fungerar också. Det innebär:
- **Makron** skrivs som `macro namn` … `endm`.
- **Sektioner** anges med `text`, `data` och `bss`.
- **Lokala etiketter** får inte heta som storleksändelser eller korta registernamn (`.b`, `.w`, `.l`, `.s`, `.r`, `.x` och liknande).
- **`*`** används inte i uttryck i ROM:en, eftersom rmac inte tillåter det i absolut läge.
