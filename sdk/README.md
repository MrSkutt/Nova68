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

See [HD/examples/asm/hello](../HD/examples/asm/hello/hello.s), [HD/examples/asm/synth](../HD/examples/asm/synth/synth.s), [HD/examples/asm/music](../HD/examples/asm/music/music.s), [HD/examples/asm/sprites](../HD/examples/asm/sprites/sprites.s), [HD/examples/asm/copper](../HD/examples/asm/copper/copper.s), [HD/examples/asm/blitter](../HD/examples/asm/blitter/blitter.s), [HD/examples/asm/input](../HD/examples/asm/input/input.s), and the manual in [docs/manual](../docs/manual/README.md): the assembler, the ROM and the hardware.
