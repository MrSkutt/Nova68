# Nova 68 SDK

Include files for Nova 68 programs.

| File | Contents |
| --- | --- |
| `nova68.i` | The ROM API's function numbers, file modes and the `rom` macro. Includes `hardware.i` |
| `hardware.i` | Hardware registers, vectors and error codes. Shared with the system ROM |

```sh
dotnet run --project src/Nova68.Host -- prog.s          # assemble and run
dotnet run --project src/Nova68.Asm -- prog.s           # only assemble, to prog.n68
rmac -p -m68040 -i sdk -o prog.n68 prog.s
```

The built-in assembler finds the SDK by itself. vasm works too: `vasmm68k_mot -Ftos -m68040 -quiet -I sdk -o prog.n68 prog.s`. See `nova68.i` for what it takes for source code to work in both.

See [examples/asm/hello](../examples/asm/hello/hello.s), [examples/asm/synth](../examples/asm/synth/synth.s), [examples/asm/music](../examples/asm/music/music.s), [examples/asm/sprites](../examples/asm/sprites/sprites.s), [examples/asm/copper](../examples/asm/copper/copper.s), [examples/asm/blitter](../examples/asm/blitter/blitter.s), [examples/asm/input](../examples/asm/input/input.s), [docs/assembler.md](../docs/assembler.md), [docs/rom.md](../docs/rom.md) and [docs/registers.md](../docs/registers.md).
