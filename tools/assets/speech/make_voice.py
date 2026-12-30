#!/usr/bin/env python3
"""Makes the files of SAY's modern voice (src/Nova68.Voice/Data) from what others give out:

  voice.onnx   Kitten TTS 2 Pico, English, 4-bit weights, as it is (KittenML, Apache License 2.0)
  eleanor.bin  the voice Eleanor from the same model's voices_en.npz: 510 x 256 half floats,
               a row for each length of what is said
  symbols.txt  the model's symbols, a line each: its number, a tab, the symbol
  words.txt.gz how some 200 000 English words are said: a line each, sorted by their bytes, "word",
               a tab, its sounds; a third column for a word said otherwise before a pause ("can").
               misaki's dictionaries first (hexgrad, Apache License 2.0), which the model learnt
               from, then the CMU Pronouncing Dictionary as the model brings it

    python3 tools/assets/speech/make_voice.py [folder for what is fetched]

Needs numpy. What is fetched is kept in the folder and not fetched again.
"""
import gzip, io, json, os, sys, tempfile, urllib.request
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "..", "..", "src", "Nova68.Voice", "Data")
MODEL = "https://huggingface.co/KittenML/kitten-tts-2-pico/resolve/main/"
MISAKI = "https://raw.githubusercontent.com/hexgrad/misaki/main/misaki/data/"
VOICES = ["eleanor"]


def fetched(folder, address, name):
    path = os.path.join(folder, name)
    if not os.path.exists(path):
        print("fetching", address + name)
        with urllib.request.urlopen(address + name) as r, open(path + ".part", "wb") as f:
            f.write(r.read())
        os.replace(path + ".part", path)
    return path


def words(folder, symbols):
    """word -> (its sounds, its sounds before a pause or None)"""
    def read(path):
        with open(path, encoding="utf-8") as f:
            return json.load(f)
    out = {}
    lists = [read(fetched(folder, MISAKI, "us_gold.json")), read(fetched(folder, MISAKI, "us_silver.json")),
             read(fetched(folder, MODEL + "g2p/", "cmu_misaki_us.json"))]
    for d in lists:
        for lower in (True, False):                     # a word's own small letters before "Reading", the town
            for word, sounds in d.items():
                if (word == word.lower()) != lower:
                    continue
                last = None
                if isinstance(sounds, dict):
                    last, sounds = sounds.get("None"), sounds["DEFAULT"]
                if not sounds:
                    continue
                key = word if len(word) == 1 and word.isupper() else word.lower().replace("\u2019", "'")
                tidy = lambda s: s and s.replace("\u027e", "T").replace("\u0294", "t")
                sounds, last = tidy(sounds), tidy(last)
                if key in out or "\t" in key or any(c not in symbols for c in sounds + (last or "")):
                    continue
                out[key] = (sounds, last if last != sounds else None)
    return out


def main():
    folder = sys.argv[1] if len(sys.argv) > 1 else tempfile.mkdtemp(prefix="nova68-voice-")
    os.makedirs(folder, exist_ok=True)
    os.makedirs(OUT, exist_ok=True)

    with open(fetched(folder, MODEL, "vocab.json"), encoding="utf-8") as f:
        symbols = json.load(f)
    with open(os.path.join(OUT, "symbols.txt"), "w", encoding="utf-8", newline="\n") as f:
        for symbol, number in sorted(symbols.items(), key=lambda s: s[1]):
            f.write(f"{number}\t{symbol}\n")

    with open(fetched(folder, MODEL, "kitten_tts_2_pico_en_int4.onnx"), "rb") as f, open(os.path.join(OUT, "voice.onnx"), "wb") as g:
        g.write(f.read())

    packs = np.load(fetched(folder, MODEL, "voices_en.npz"))
    for voice in VOICES:
        packs[voice].astype("<f2").tofile(os.path.join(OUT, voice + ".bin"))

    lines = [("\t".join(p for p in (word, *said) if p) + "\n").encode() for word, said in words(folder, symbols).items()]
    lines.sort(key=lambda line: line.split(b"\t")[0])
    packed = io.BytesIO()
    with gzip.GzipFile(filename="", mode="wb", fileobj=packed, compresslevel=9, mtime=0) as z:
        z.write(b"".join(lines))
    with open(os.path.join(OUT, "words.txt.gz"), "wb") as f:
        f.write(packed.getvalue())
    print(len(lines), "words,", sum(map(len, lines)), "bytes,", len(packed.getvalue()), "packed")


if __name__ == "__main__":
    main()
