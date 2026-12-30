#!/usr/bin/env python3
"""Makes the word lists NovaOS's Write checks its spelling against (HD/system/words):

  English.txt   from SCOWL (Spell Checker Oriented Word Lists) by Kevin Atkinson, 2020.12.07: American,
                British, Canadian and Australian spelling, names of days, countries and people, contractions
  Svenska.txt   from Den stora svenska ordlistan by Göran Andersson, version 2.42, as LibreOffice has it

A list is plain text, UTF-8: first lines beginning with #, then a word a line, sorted by their
bytes. A word that always begins with a capital has it. After a word there may be marks:

  ?   a rarer one: suggested after the others
  !   never suggested
  =   it may have an s after it, too (which is not in the list then)
  <   it may be the first part of a word put together of several, or, with three letters or more, one in the
      middle (a letter three times where two meet is written twice)
  >   it may be the last part of one
  ;   it is only a part, or stands before a hyphen: not a word alone
  /   not a word, though it could be put together

With the line #compounds at the top words put together of those in the list are known; those that are
left out of it where that is enough. In English one with 's is left out where the word without it is there.

    python3 tools/assets/system/make_words.py [folder for what is fetched]
"""
import collections, os, re, sys, tarfile, tempfile, urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "..", "..", "HD", "system", "words")
SCOWL = "https://downloads.sourceforge.net/project/wordlist/SCOWL/2020.12.07/scowl-2020.12.07.tar.gz"
DSSO = "https://raw.githubusercontent.com/LibreOffice/dictionaries/44f958e5773b8701b64af9aaba0c728d2418542b/sv_SE/dictionaries/"
COMMON, ALL = 35, 60
# Small Swedish words, and others often written, that few compounds are made of
SMALL = """alla allt alltid alltså andra annan annat ännu är åt att av bäst bättre bara blev bli blir blivit bör borde bort
borta bra både båda då där därför de dem den denna deras dess dessa det detta dig din dina dit ditt dock du efter
eftersom egen eget egna egentligen ej eller emot en enligt ens er era ert ett fanns får fått få fem fick finns fler flera
flesta fram från framför fyra för före först första förstås gå gång gånger går gärna gått ge ger gett genast genom gick
gjorde gjort god göra gör gott ha hade han hans har hela heller helst hellre hem hemma henne hennes hej här hit hos hur
hon honom i ibland icke idag igår igen igenom ihop imorgon in inför inga ingen ingenting inget innan inne inom inte intill
intressant ja jag ju just kan kanske klart knappast kom komma kommer kommit kör köra kunde kunna kunnat kvar låt långt länge
lika liksom lite liten litet lilla ligger låg man många med medan mellan men mer mera mest mig min mina mindre minst mitt
mot mycket måste nära när någon någonting något några nämligen nej ner ni nio nog nu ny nya nytt nästa nästan oavsett och
också ofta olika om omkring ordentligt oss på precis redan rolig roligt roliga runt så såg sade säga säger sagt samma
samt sätt sedan sen ser sett sex sig sin sina sist sista sitt själv sju ska skall skrev skriva skriver skrivit skulle
slut snabbt snart som står stod stor stora stort strax ta tack tar tagit tala tex tidigare till tillbaka tillsammans tio
tog tre trots tror trött två tycker under upp ut utan utanför ute va vad vän vänster var vår våra vara varandra vare varför
varit varje vårt vem vet veta vi vid vidare vill vilja vilka vilken vilket visst åtta även över överallt äta äter åka åker
hälsningar hälsa vänligen vänlig önskar gillar gillade spela spelar jobbar jobba handla köpa köper köpte tänka
tänker tänkte försöka försöker börja börjar började sluta slutar fortsätta fortsätter hjälpa hjälper hjälpte förstå
förstår trevlig trevligt vacker vackert viktig viktigt viktiga möjlig möjligt svår svårt lätt enkel enkelt snygg snyggt""".split()
OURS_SWEDISH = """Nova= NovaOS Atari= Amiga= Commodore= Motorola= tracker<>= trackern>= trackers= sprajt<>= sprajten>= sprajtar>=
sprajtarna>= blitter<>= blittern>= demoscen= demoscenen= joystick<>= chiptune<>= rasterlinje<>=""".split()
OFTEN = 4           # a Swedish word that is a part of so many others (it, or another form of it) is no rare one
LONGEST = 47        # bytes, as many letters as Write looks up
PART, PARTS = 3, 4  # a part in the middle or last: its letters at least; a word: its parts at most
OURS = """Nova NovaOS Atari Amiga Commodore Motorola pixel pixels sprite sprites blitter blitters bitmap bitmaps palette
palettes tracker trackers demo demos joystick joysticks emulator emulators assembler assemblers subroutine subroutines
scroller scrollers rasters raster chiptune chiptunes website websites blog blogs online offline app apps smartphone
smartphones laptop laptops email emails wifi google podcast podcasts screenshot screenshots internet""".split()


def fetched(folder, name, url):
    path = os.path.join(folder, name)
    if not os.path.exists(path):
        print("fetching", url)
        with urllib.request.urlopen(url) as r, open(path + ".part", "wb") as f:
            f.write(r.read())
        os.replace(path + ".part", path)
    return path


def scowl(folder):
    path = fetched(folder, "scowl.tar.gz", SCOWL)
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


def forms(folder):
    """Hunspell's list with its endings written out → the words, the first parts, the last parts, those never
    suggested, those that are wrong; for each form what it is a form of"""
    rules = collections.defaultdict(list)
    with open(fetched(folder, "sv_SE.aff", DSSO + "sv_SE.aff"), encoding="utf-8") as f:
        for line in f:
            p = line.split()
            if len(p) < 4 or p[0] != "SFX" or (len(p) == 4 and p[3].isdigit()):
                continue
            ending, _, flags = p[3].partition("/")
            rules[p[1]].append(("" if p[2] == "0" else p[2], "" if ending == "0" else ending, flags,
                                re.compile("(?:%s)$" % (p[4] if len(p) > 4 else "."))))
    letters = re.compile(r"[A-Za-z\u00c0-\u00d6\u00d8-\u00f6\u00f8-\u00ff]+")
    words, first, last, hidden, wrong = set(), set(), set(), set(), set()
    base = collections.defaultdict(set)
    with open(fetched(folder, "sv_SE.dic", DSSO + "sv_SE.dic"), encoding="utf-8") as f:
        for line in f:
            entry = re.match(r"((?:\\/|[^/\t\n])+)(?:/(\S+))?", line)
            if not entry or entry[1].isdigit():
                continue
            word, flags = entry[1], entry[2] or ""

            def put(form, flags, ends):
                if not letters.fullmatch(form) or len(form) > LONGEST:
                    return
                base[form].add(word.lower())
                if "Z" not in flags and "\u00a4" not in flags:
                    words.add(form)
                    if hide:
                        hidden.add(form)
                if "X" in flags:
                    first.add(form)
                if ends:
                    last.add(form)

            if "%" in flags:
                wrong.add(word)
                continue
            hide = "!" in flags
            put(word, flags, "Y" in flags)
            for flag in flags:
                for strip, ending, more, fits in rules.get(flag, ()):
                    if word.endswith(strip) and fits.search(word):
                        put(word[:len(word) - len(strip)] + ending, more, "Y" in more or ("Y" in flags and "Z" not in more))
    return words, first, last, hidden, wrong, base


def compound(word, first, last, with_s):
    """Its parts, if it can be put together as Write does it, or None"""
    n = len(word)

    def ends(i, parts, before):  # the rest, from letter i on
        starts = [i - 1] if i > 1 and word[i - 1] == word[i - 2] else []
        if not starts or word[i] != word[i - 1]:
            if not (i + 1 < n and word[i - 1] == word[i] == word[i + 1]):
                starts.append(i)
        for at in starts:
            rest = word[at:]
            if len(rest) < PART:
                continue
            if rest != before and (rest in last or (rest[-1] == "s" and rest[:-1] in last and rest[:-1] in with_s)):
                return [rest]
            if parts < PARTS:
                for j in range(PART, len(rest) - PART + 2):
                    more = rest[:j] in first and ends(at + j, parts + 1, rest[:j])
                    if more:
                        return [rest[:j]] + more
        return None

    for i in range(2, n - PART + 2):
        more = word[:i] in first and ends(i, 2, word[:i])
        if more:
            return [word[:i]] + more
    return None


def swedish(folder):
    words, first, last, hidden, wrong, base = forms(folder)
    with_s = {w[:-1] for w in words if w.endswith("s") and w[:-1] in words}
    listed = {w for w in words if not (w[-1] == "s" and w[:-1] in with_s)}
    joined = {w: compound(w, first, last, with_s) for w in listed if len(w) > 4}
    often = collections.Counter(b for parts in joined.values() if parts for part in parts for b in base[part])
    joined = {w for w, parts in joined.items() if parts and w not in first}
    listed -= joined
    ends = last & listed | {w for w in last if w not in words}
    listed |= {w for w in joined if not compound(w, first, ends, with_s)}  # (made of those left out)
    out = {}
    for w in listed | first | ends:
        if w not in listed and w in words and w not in first:
            continue
        out[w] = (("<" if w in first else "") + (">" if w in last else "") + ("=" if w in with_s else "")
                  + ("!" if w in hidden else "") + ("" if w in words else ";")
                  + ("" if w in SMALL or any(often[b] >= OFTEN for b in base[w]) else "?"))
    for w in OURS_SWEDISH:
        out.setdefault(w.rstrip("<>="), w[len(w.rstrip("<>=")):])
    for w in wrong - words:
        if letters_only(w) and compound(w, first, last & listed, with_s):
            out[w] = "/"
    return out


def letters_only(word):
    return bool(re.fullmatch(r"[A-Za-z\u00c0-\u00ff]+", word)) and len(word) <= LONGEST


def write(name, title, words):  # (its licence is beside it: SCOWL.md, Svenska.md)
    os.makedirs(OUT, exist_ok=True)
    lines = sorted((w.encode(), mark.encode()) for w, mark in words.items())
    with open(os.path.join(OUT, name), "wb") as f:
        f.write(b"#" + title.encode() + b"\n" + b"".join(w + mark + b"\n" for w, mark in lines))
    print(name, len(lines), "words,", os.path.getsize(os.path.join(OUT, name)), "bytes,", sum("?" not in m for m in words.values()), "common")


def main():
    folder = sys.argv[1] if len(sys.argv) > 1 else tempfile.mkdtemp(prefix="nova68-words-")
    os.makedirs(folder, exist_ok=True)
    write("English.txt", "English", english(folder))
    write("Svenska.txt", "Svenska\n#compounds\n# From Den stora svenska ordlistan 2.42 by Göran Andersson, under LGPL 3: see Svenska.md", swedish(folder))


if __name__ == "__main__":
    main()
