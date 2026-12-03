# Nova 68 SDK

Include-filer för program till Nova 68.

| Fil | Innehåll |
| --- | --- |
| `nova68.i` | ROM-API:ts funktionsnummer, fillägen och makrot `rom`. Inkluderar `hardware.i` |
| `hardware.i` | Hårdvaruregister, vektorer och felkoder. Delas med system-ROM:en |

```sh
vasmm68k_mot -Ftos -m68040 -quiet -I sdk -o prog.n68 prog.s
dotnet run --project src/Nova68.Host -- prog.n68
```

Se [examples/hello](../examples/hello/hello.s), [examples/synth](../examples/synth/synth.s), [docs/rom.md](../docs/rom.md) och [docs/registers.md](../docs/registers.md).
