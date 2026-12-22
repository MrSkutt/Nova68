# Third-party components

Nova 68 is MIT licensed (see [LICENSE](LICENSE)). These parts keep their own licences:

- **native/musashi:** the Musashi 680x0 emulator by Karl Stenerud, MIT licence (see [native/musashi/readme.txt](native/musashi/readme.txt)). Nova 68 has added the 68881/68882 transcendental instructions (FTAN, FATAN, FETOX, FLOGN and so on) to `m68kfpu.c`, and an unknown FPU instruction gives an F-line exception instead of stopping the emulator. FINT, FINTRZ and FMOD are corrected (FMOD gave the IEEE remainder, as FREM does). Its `softfloat/` folder is SoftFloat Release 2b by John R. Hauser, as adapted for MAME, under the licence stated in its source files.
- **rom/font8x8.s:** generated from font8x8 by Daniel Hepper, public domain, based on IBM's public domain VGA fonts.
- **HD/examples/asm/demo/font.png:** the big font of the demo and Overdrive, a classic from an Atari ST and Amiga demo of the late 1980s (the picture carries the name Terror Bytes); its author is unknown. Kept as it was found, as a greeting to the scene. `nova_font.png` beside it is drawn for Nova 68 and is MIT licensed with the rest.
- **HD/examples/asm/christmas/title.bin and letters.bin:** the Christmas demo's letters, drawn from Great Vibes by The Great Vibes Pro Project Authors under the SIL Open Font License 1.1, and Mountains of Christmas by Tart Workshop (Font Diner, Inc) under the Apache License 2.0, as Google Fonts gives it out (the font's own text names the SIL Open Font License). The fonts and their licences are in `tools/assets/examples/asm/christmas/fonts`.
- **src/Nova68.Editor/Assets/Fonts:** the fonts of the editor's themes. JetBrains Mono (the code font) by The JetBrains Mono Project Authors under the SIL Open Font License 1.1; the retro fonts Topaz and TopazPlus by dMG/t!s^dS! under GPL with the font exception, and C64 Pro Mono by Style, which may be included unmodified in software given away for free. See [LICENSES.md](src/Nova68.Editor/Assets/Fonts/LICENSES.md); in a release, `licenses/fonts`.
- **Avalonia and AvaloniaEdit** (the editor), MIT licence, and **SDL3** (the machine window), zlib licence, through **ppy.SDL3-CS** (MIT licence), come as NuGet packages. Avalonia's **Inter** font (Avalonia.Fonts.Inter) is under the SIL Open Font License 1.1.
- **SkiaSharp** and **Svg.Skia** (pictures and the editor's SVG previews), MIT licence, come as NuGet packages.
- **SSH.NET** (Term's SSH and the Browser's SFTP), MIT licence, comes as a NuGet package.
- **NLayer** (the MP3 decoder the host plays MP3s with), MIT licence, comes as a NuGet package.
- **SharpCompress** (the archives NovaOS reads and makes: zip, 7z, rar, tar, gz, bz2, xz, arc, arj …), MIT licence, comes as a NuGet package. LHA is read by Nova 68's own `src/Nova68.Archives/Lha.cs`, after Haruhiko Okumura's ar002.
- Musashi's `m68k_in.c` has one more line in STOP, which tells the host how many cycles the CPU waits there (`SYS_IDLE_COUNT`).
