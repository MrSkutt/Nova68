# The Nova 68 manual

The chapters of the manual, which `tools/build_manual.py` builds into `docs/Nova 68 - Manual.pdf` (not kept in the repository: the latest is [on the web page](https://mrskutt.github.io/Nova68/manual.pdf), and each release has its own): a book for A4, to print on both sides and bind. The figures are drawn by `tools/make_figures.py`, the cover picture by `tools/make_cover.py`. The script copies the chapters onto the drive too, into `HD/system/manual`, where NovaOS's Help reads them (a test checks that the two are the same).
- [Welcome](00-welcome.md)

**Part 1 – Getting started**

- [Getting started](11-getting-started.md)
- [Your first game](12-first-game.md)
- [Make it your own](13-make-it-your-own.md)

**Part 2 – The machine**

- [The machine at a glance](21-overview.md)
- [Video](22-video.md)
- [The blitter](23-blitter.md)
- [Sound](24-sound.md)
- [Input](25-input.md)
- [The system, the timer and files](26-system.md)

**Part 3 – Assembler**

- [The 68040 in brief](31-68040.md)
- [The assembler](32-assembler.md)
- [Recipes](33-recipes.md)
- [The system ROM](34-rom.md)
- [Songs and the tracker player](35-songs.md)

**Part 4 – Nova 68 Basic**

- [Nova 68 Basic](41-basic.md)
- [Graphics, sprites and tiles](42-basic-graphics.md)
- [Sound and music in Basic](43-basic-sound.md)
- [Input, files and errors](44-basic-input-files.md)

**Part 5 – Reference**

- [The examples](51-examples.md)
- [Design notes](52-design.md)
- [Quick reference](53-quick-reference.md) (made from the SDK by the build)
- [Glossary](54-glossary.md)
