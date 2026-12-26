"""Folio's outline fonts: letters as their outlines, to be drawn at any size (HD/system/fonts/*.n68o).

    python3 tools/assets/system/make_outline_fonts.py

reads TrueType fonts in tools/assets/system/fonts (Tinos, a Times of its own, and Lato, a sans serif, both under
the SIL Open Font License 1.1; fetched from Google Fonts' repository the first time, if they are not there, with
their licences, Tinos-OFL.txt and Lato-OFL.txt) and
writes HD/system/fonts/serif.n68o, serif_bold.n68o, sans.n68o and sans_bold.n68o: the Latin-1 letters and a few
more (– — ‘ ’ ‚ “ ” „ • … €).

An .n68o (big-endian):

    0   "N68O"
    4   W 1, its version
    6   W 1000, the units of its em
    8   W its ascent, W its descent (both above 0), W the gap between its lines
    14  W n, its letters
    16  n × (W the letter's code point, W its advance, L where its outline is): in the code points' order
        then each outline: W its box (x min, y min, x max, y max), then its contours: W 1 x y (a contour
        starts there), W 2 x y (a line to there), W 3 cx cy x y (a curve through cx cy to there), W 0 (its end).
        A contour ends where the next starts; y is up, from the baseline. They fill by the non-zero rule.
"""
import os
import struct
import urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..", "..", "..")
FONTS = os.path.join(HERE, "fonts")
OUT = os.path.join(ROOT, "HD", "system", "fonts")
SOURCE = "https://raw.githubusercontent.com/google/fonts/main/ofl/"
LICENCES = {"tinos": "https://raw.githubusercontent.com/googlefonts/tinos/main/OFL.txt",   # (Google's folder has none)
            "lato": SOURCE + "lato/OFL.txt"}
MADE = [("serif.n68o", "tinos/Tinos-Regular.ttf"), ("serif_bold.n68o", "tinos/Tinos-Bold.ttf"),
        ("sans.n68o", "lato/Lato-Regular.ttf"), ("sans_bold.n68o", "lato/Lato-Bold.ttf")]
CODES = list(range(32, 127)) + list(range(160, 256)) + [0x2013, 0x2014, 0x2018, 0x2019, 0x201A, 0x201C, 0x201D, 0x201E, 0x2022,
                                                        0x2026, 0x20AC]
EM = 1000


class Font:
    def __init__(self, data):
        self.d = data
        n = struct.unpack(">H", data[4:6])[0]
        self.t = {}
        for i in range(n):
            tag, _, off, length = struct.unpack(">4sIII", data[12 + 16 * i:28 + 16 * i])
            self.t[tag.decode()] = (off, length)
        head = self.t["head"][0]
        self.upem = self.u16(head + 18)
        self.long_loca = self.s16(head + 50) == 1
        self.glyphs = self.u16(self.t["maxp"][0] + 4)
        hhea = self.t["hhea"][0]
        self.ascent, self.descent, self.gap = self.s16(hhea + 4), -self.s16(hhea + 6), self.s16(hhea + 8)
        self.metrics = self.u16(hhea + 34)
        self.cmap = self.read_cmap()

    def u16(self, at): return struct.unpack(">H", self.d[at:at + 2])[0]
    def s16(self, at): return struct.unpack(">h", self.d[at:at + 2])[0]
    def u32(self, at): return struct.unpack(">I", self.d[at:at + 4])[0]

    def read_cmap(self):
        base = self.t["cmap"][0]
        best = None
        for i in range(self.u16(base + 2)):
            pid, eid, off = struct.unpack(">HHI", self.d[base + 4 + 8 * i:base + 12 + 8 * i])
            fmt = self.u16(base + off)
            if pid == 3 and eid in (1, 10) and fmt in (4, 12):
                best = (fmt, base + off) if best is None or fmt == 12 else best
        fmt, at = best
        m = {}
        if fmt == 4:
            segs = self.u16(at + 6) // 2
            ends, starts = at + 14, at + 16 + 2 * segs
            deltas, ranges = starts + 2 * segs, starts + 4 * segs
            for s in range(segs):
                end, start = self.u16(ends + 2 * s), self.u16(starts + 2 * s)
                delta, ro = self.s16(deltas + 2 * s), self.u16(ranges + 2 * s)
                for c in range(start, end + 1):
                    if c == 0xFFFF: continue
                    if ro == 0: g = (c + delta) & 0xFFFF
                    else:
                        g = self.u16(ranges + 2 * s + ro + 2 * (c - start))
                        if g: g = (g + delta) & 0xFFFF
                    m[c] = g
        else:
            for k in range(self.u32(at + 12)):
                start, end, g = struct.unpack(">III", self.d[at + 16 + 12 * k:at + 28 + 12 * k])
                for c in range(start, end + 1): m[c] = g + c - start
        return m

    def advance(self, g):
        h = self.t["hmtx"][0]
        return self.u16(h + 4 * min(g, self.metrics - 1))

    def glyph_at(self, g):
        loca, glyf = self.t["loca"][0], self.t["glyf"][0]
        if self.long_loca: a, b = self.u32(loca + 4 * g), self.u32(loca + 4 * g + 4)
        else: a, b = 2 * self.u16(loca + 2 * g), 2 * self.u16(loca + 2 * g + 2)
        return (glyf + a, b - a)

    # The glyph's contours: lists of (x, y, on the curve)
    def contours(self, g, dx=0, dy=0, depth=0):
        at, size = self.glyph_at(g)
        if size == 0 or depth > 8: return []
        n = self.s16(at)
        if n >= 0:
            ends = [self.u16(at + 10 + 2 * i) for i in range(n)]
            points = ends[-1] + 1 if ends else 0
            p = at + 10 + 2 * n
            p += 2 + self.u16(p)
            flags = []
            while len(flags) < points:
                f = self.d[p]; p += 1
                flags.append(f)
                if f & 8:
                    r = self.d[p]; p += 1
                    flags.extend([f] * r)
            xs, ys, v = [], [], 0
            for f in flags:
                if f & 2:
                    b = self.d[p]; p += 1
                    v += b if f & 16 else -b
                elif not f & 16:
                    v += self.s16(p); p += 2
                xs.append(v)
            v = 0
            for f in flags:
                if f & 4:
                    b = self.d[p]; p += 1
                    v += b if f & 32 else -b
                elif not f & 32:
                    v += self.s16(p); p += 2
                ys.append(v)
            out, start = [], 0
            for e in ends:
                out.append([(xs[i] + dx, ys[i] + dy, bool(flags[i] & 1)) for i in range(start, e + 1)])
                start = e + 1
            return out
        out, p = [], at + 10
        while True:
            f, sub = self.u16(p), self.u16(p + 2); p += 4
            if f & 1: a, b = self.s16(p), self.s16(p + 2); p += 4
            else: a, b = struct.unpack(">bb", self.d[p:p + 2]); p += 2
            sx = sy = 1.0
            if f & 8: sx = sy = self.s16(p) / 16384; p += 2
            elif f & 0x40: sx, sy = self.s16(p) / 16384, self.s16(p + 2) / 16384; p += 4
            elif f & 0x80: sx, sy = self.s16(p) / 16384, self.s16(p + 6) / 16384; p += 8
            for c in self.contours(sub, 0, 0, depth + 1):
                out.append([(x * sx + a + dx, y * sy + b + dy, on) for x, y, on in c])
            if not f & 0x20: break
        return out


def commands(contours, k):
    out = []
    def P(x, y): return [round(x * k), round(y * k)]
    for c in contours:
        if len(c) < 2: continue
        n = len(c)
        first = next((i for i in range(n) if c[i][2]), None)
        if first is None:                                       # all off the curve: start between two
            x, y = (c[0][0] + c[1][0]) / 2, (c[0][1] + c[1][1]) / 2
            pts = [(x, y, True)] + c[1:] + c[:1]
        else:
            pts = c[first:] + c[:first]
        out += [1] + P(pts[0][0], pts[0][1])
        i, m = 1, len(pts)
        ctrl = None
        for j in range(1, m + 1):
            x, y, on = pts[j % m]
            if on:
                if ctrl is None: out += [2] + P(x, y)
                else: out += [3] + P(*ctrl) + P(x, y); ctrl = None
            else:
                if ctrl is not None:
                    mx, my = (ctrl[0] + x) / 2, (ctrl[1] + y) / 2
                    out += [3] + P(*ctrl) + P(mx, my)
                ctrl = (x, y)
    return out


def make(name, source):
    path = os.path.join(FONTS, os.path.basename(source))
    if not os.path.exists(path):
        os.makedirs(FONTS, exist_ok=True)
        urllib.request.urlretrieve(SOURCE + source, path)
    family = source.split("/")[0]                                       # its licence beside it
    licence = os.path.join(FONTS, family.capitalize() + "-OFL.txt")
    if not os.path.exists(licence):
        urllib.request.urlretrieve(LICENCES[family], licence)
    f = Font(open(path, "rb").read())
    k = EM / f.upem
    head = struct.pack(">4sHHHHHH", b"N68O", 1, EM, round(f.ascent * k), round(f.descent * k), round(f.gap * k),
                       0)
    table, outlines = [], b""
    codes = [c for c in CODES if c in f.cmap]
    base = len(head) + 8 * len(codes)
    for c in codes:
        g = f.cmap[c]
        cs = f.contours(g)
        cmd = commands(cs, k)
        pts = [(round(x * k), round(y * k)) for cc in cs for x, y, _ in cc]
        box = (min(p[0] for p in pts), min(p[1] for p in pts), max(p[0] for p in pts), max(p[1] for p in pts)) \
            if pts else (0, 0, 0, 0)
        table.append(struct.pack(">HHI", c, round(f.advance(g) * k), base + len(outlines)))
        outlines += struct.pack(">4h", *box) + struct.pack(">%dh" % (len(cmd) + 1), *cmd, 0)
    head = head[:14] + struct.pack(">H", len(codes))
    data = head + b"".join(table) + outlines
    os.makedirs(OUT, exist_ok=True)
    open(os.path.join(OUT, name), "wb").write(data)
    print(name, len(codes), "letters,", len(data), "bytes")


for name, source in MADE:
    make(name, source)
