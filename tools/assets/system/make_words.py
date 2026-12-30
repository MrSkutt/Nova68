#!/usr/bin/env python3
"""Makes the word lists NovaOS's Write checks its spelling against (HD/system/words):

  English.txt   from SCOWL (Spell Checker Oriented Word Lists) by Kevin Atkinson, 2020.12.07: American,
                British, Canadian and Australian spelling, names of days, countries and people, contractions

A list is plain text, UTF-8: first lines beginning with #, then a word a line, sorted by their
bytes. A word with a ? after it is a rarer one: suggested after the others. A word that always
begins with a capital has it; one with 's is left out where the word without it is there.

    python3 tools/assets/system/make_words.py [folder for what is fetched]
"""
import os, re, sys, tarfile, tempfile, urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "..", "..", "HD", "system", "words")
SCOWL = "https://downloads.sourceforge.net/project/wordlist/SCOWL/2020.12.07/scowl-2020.12.07.tar.gz"
COMMON, ALL = 35, 60
OURS = """Nova NovaOS Atari Amiga Commodore Motorola pixel pixels sprite sprites blitter blitters bitmap bitmaps palette
palettes tracker trackers demo demos joystick joysticks emulator emulators assembler assemblers subroutine subroutines
scroller scrollers rasters raster chiptune chiptunes website websites blog blogs online offline app apps smartphone
smartphones laptop laptops email emails wifi google podcast podcasts screenshot screenshots internet""".split()


def scowl(folder):
    path = os.path.join(folder, "scowl.tar.gz")
    if not os.path.exists(path):
        print("fetching", SCOWL)
        with urllib.request.urlopen(SCOWL) as r, open(path + ".part", "wb") as f:
            f.write(r.read())
        os.replace(path + ".part", path)
    kinds = {}
    with tarfile.open(path) as tar:
        for m in tar:
            name = re.fullmatch(r".*/final/(english|american|british|british_z|canadian|australian)-(words|upper|proper-names|contractions|abbreviations)\.(\d+)", m.name)
            if name and m.isfile():
                kinds.setdefault((name[2], int(name[3])), set()).update(tar.extractfile(m).read().decode("iso-8859-1").split("\n"))
    return kinds


def english(folder):
    common, rare = set(OURS), set()
    for (kind, size), words in scowl(folder).items():
        if size > (50 if kind in ("proper-names", "abbreviations") else ALL):
            continue
        (common if size <= COMMON else rare).update(words)
    letters = re.compile(r"[A-Za-z\u00c0-\u00ff]+('[A-Za-z]+)*")
    out = {}
    for words, mark in ((common, ""), (rare, "?")):
        for w in words:
            if letters.fullmatch(w) and len(w.encode()) < 48:
                out.setdefault(w, mark)
    return {w: mark for w, mark in out.items() if not (w.endswith("'s") and w[:-2] in out)}


def write(name, title, words):  # (its licence is beside it, SCOWL.md)
    os.makedirs(OUT, exist_ok=True)
    lines = sorted((w.encode(), mark.encode()) for w, mark in words.items())
    with open(os.path.join(OUT, name), "wb") as f:
        f.write(b"#" + title.encode() + b"\n" + b"".join(w + mark + b"\n" for w, mark in lines))
    print(name, len(lines), "words,", os.path.getsize(os.path.join(OUT, name)), "bytes,", sum(not m for m in words.values()), "common")


def main():
    folder = sys.argv[1] if len(sys.argv) > 1 else tempfile.mkdtemp(prefix="nova68-words-")
    os.makedirs(folder, exist_ok=True)
    write("English.txt", "English", english(folder))


if __name__ == "__main__":
    main()
