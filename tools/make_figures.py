#!/usr/bin/env python3
"""Draws the manual's figures as SVG, into docs/manual/figures.

    python3 tools/make_figures.py

Every figure is 640 units wide (a page's width in the book); the text is 11–14 units.
"""
import html
import os

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
OUT = os.path.join(ROOT, "docs", "manual", "figures")

BLUE, DARK, MID, SOFT = "#0b2a9b", "#1b1f2a", "#5a6690", "#9aa3c4"
LIGHT, PAPER, YELLOW, GOLD = "#eef1fa", "#f7f8fc", "#ffc400", "#c48a00"
RAINBOW = ["#e53935", "#fb8c00", "#fdd835", "#43a047", "#1e88e5", "#8e24aa"]
SANS = "Avenir Next, Helvetica Neue, Helvetica, Arial, sans-serif"
MONO = "Menlo, Consolas, DejaVu Sans Mono, monospace"


class Svg:
    def __init__(self, w, h):
        self.w, self.h, self.items = w, h, []

    def add(self, s):
        self.items.append(s)

    def rect(self, x, y, w, h, fill="none", stroke=None, sw=1.0, rx=0, opacity=None, dash=None):
        a = f' stroke="{stroke}" stroke-width="{sw}"' if stroke else ""
        a += f' fill-opacity="{opacity}"' if opacity is not None else ""
        a += f' stroke-dasharray="{dash}"' if dash else ""
        self.add(f'<rect x="{x:.1f}" y="{y:.1f}" width="{w:.1f}" height="{h:.1f}" rx="{rx}" fill="{fill}"{a}/>')

    def text(self, x, y, s, size=12, fill=DARK, anchor="start", weight=400, mono=False, italic=False):
        font = MONO if mono else SANS
        style = ' font-style="italic"' if italic else ""
        self.add(f'<text x="{x:.1f}" y="{y:.1f}" font-family="{font}" font-size="{size}" fill="{fill}" '
                 f'text-anchor="{anchor}" font-weight="{weight}"{style}>{html.escape(s)}</text>')

    def line(self, x1, y1, x2, y2, stroke=MID, sw=1.2, dash=None, arrow=False, arrow_start=False):
        a = f' stroke-dasharray="{dash}"' if dash else ""
        if arrow:
            a += ' marker-end="url(#a)"'
        if arrow_start:
            a += ' marker-start="url(#s)"'
        self.add(f'<line x1="{x1:.1f}" y1="{y1:.1f}" x2="{x2:.1f}" y2="{y2:.1f}" stroke="{stroke}" stroke-width="{sw}"{a}/>')

    def path(self, d, fill="none", stroke=MID, sw=1.2, arrow=False, dash=None):
        a = ' marker-end="url(#a)"' if arrow else ""
        a += f' stroke-dasharray="{dash}"' if dash else ""
        self.add(f'<path d="{d}" fill="{fill}" stroke="{stroke}" stroke-width="{sw}"{a}/>')

    def poly(self, points, fill, stroke=None, sw=1.0, opacity=None):
        a = f' stroke="{stroke}" stroke-width="{sw}"' if stroke else ""
        a += f' fill-opacity="{opacity}"' if opacity is not None else ""
        pts = " ".join(f"{x:.1f},{y:.1f}" for x, y in points)
        self.add(f'<polygon points="{pts}" fill="{fill}"{a}/>')

    def circle(self, x, y, r, fill, stroke=None, sw=1.0):
        a = f' stroke="{stroke}" stroke-width="{sw}"' if stroke else ""
        self.add(f'<circle cx="{x:.1f}" cy="{y:.1f}" r="{r:.1f}" fill="{fill}"{a}/>')

    def brace(self, x, y1, y2, label, size=11):
        """A bracket on the right of [y1, y2] with a label."""
        self.path(f"M{x},{y1} h6 V{y2} h-6", stroke=SOFT, sw=1)
        self.text(x + 12, (y1 + y2) / 2 + size / 3, label, size=size, fill=MID)

    def save(self, name):
        defs = (f'<defs><marker id="a" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" markerHeight="7" '
                f'orient="auto-start-reverse"><path d="M0,0 L10,5 L0,10 z" fill="{MID}"/></marker>'
                f'<marker id="s" viewBox="0 0 10 10" refX="1" refY="5" markerWidth="7" markerHeight="7" '
                f'orient="auto-start-reverse"><path d="M0,0 L10,5 L0,10 z" fill="{MID}"/></marker></defs>')
        body = "\n".join(self.items)
        svg = (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {self.w} {self.h}" width="{self.w}" '
               f'height="{self.h}">\n{defs}\n{body}\n</svg>\n')
        with open(os.path.join(OUT, name), "w", encoding="utf-8") as fh:
            fh.write(svg)


def memory_map():
    s = Svg(640, 372)
    x, w = 150, 270
    rows = [
        ("$0000 0000", "Vectors, the ROM's variables, supervisor stack", 24, LIGHT),
        ("$0001 0000", "The text screen, 640 × 360", 24, LIGHT),
        ("$0010 0000", "Your program: text, data, BSS", 34, "#fff3c4"),
        ("", "Free RAM: screens, graphics, sound, data", 62, PAPER),
        ("", "Your stack, growing down", 26, LIGHT),
    ]
    y = 14
    for addr, label, h, fill in rows:
        s.rect(x, y, w, h, fill=fill, stroke=SOFT)
        s.text(x + w / 2, y + h / 2 + 4, label, size=11.5, anchor="middle")
        if addr:
            s.text(x - 8, y + 9, addr, size=11, anchor="end", mono=True, fill=MID)
        y += h
    s.text(x - 8, y + 4, "$0800 0000", size=11, anchor="end", mono=True, fill=MID)
    s.path(f"M{x + w - 14},{y - 4} v-18", stroke=MID, arrow=True)
    s.brace(x + w + 6, 14, y, "RAM, 128 MB")
    s.path(f"M{x},{y + 10} l12,-5 l12,10 l12,-10 l12,10 l12,-10 l12,10 l12,-5", stroke=SOFT)
    s.text(x + w / 2 + 40, y + 16, "nothing here", size=10.5, fill=SOFT, italic=True)
    y += 30
    s.rect(x, y, w, 24, fill="#e6f6ea", stroke=SOFT)
    s.text(x + w / 2, y + 16, "The system ROM, 1 MB", size=11.5, anchor="middle")
    s.text(x - 8, y + 9, "$F000 0000", size=11, anchor="end", mono=True, fill=MID)
    s.brace(x + w + 6, y, y + 24, "ROM: start-up, calls, font")
    y += 34
    chips = [("$FF00 0000", "System: interrupts, frames, timer"), ("$FF01 0000", "Video"),
             ("$FF02 0000", "Blitter"), ("$FF03 0000", "Sound"), ("$FF04 0000", "Input"),
             ("$FF05 0000", "Files")]
    top = y
    for k, (addr, label) in enumerate(chips):
        s.rect(x, y, w, 21, fill=["#e3ecff", "#dde6ff"][k % 2], stroke=SOFT)
        s.text(x + w / 2, y + 14.5, label, size=11, anchor="middle")
        s.text(x - 8, y + 14.5, addr, size=11, anchor="end", mono=True, fill=MID)
        y += 21
    s.brace(x + w + 6, top, y, "The chips, 64 KB each")
    s.text(14, 30, "Low", size=11, fill=MID, weight=600)
    s.text(14, 44, "addresses", size=11, fill=MID)
    s.text(14, y - 18, "High", size=11, fill=MID, weight=600)
    s.text(14, y - 4, "addresses", size=11, fill=MID)
    s.h = y + 12
    s.save("memory-map.svg")


def modes():
    s = Svg(640, 380)
    k = 600 / 1280
    shapes = [
        (1280, 720, "#f0f3fb", "1280 × 720 · mode 3"),
        (640, 480, "#e1e8fb", "640 × 480 · modes 5, 6, 8 (4:3)"),
        (640, 360, "#cbd7f8", "640 × 360 · modes 1, 2, 7"),
        (320, 240, "#a9bdf2", "320 × 240 · mode 4 (4:3)"),
        (320, 180, "#8aa5ee", "320 × 180 · mode 0"),
    ]
    x0, y0 = 20, 14
    for w, h, fill, label in shapes:
        s.rect(x0, y0, w * k, h * k, fill=fill, stroke=BLUE, sw=1)
        s.text(x0 + w * k - 7, y0 + h * k - 7, label, size=11.5 if w > 320 else 10.5, anchor="end",
               fill=BLUE if w > 320 else DARK, weight=600)
    s.text(x0 + 600 - 8, y0 + 22, "All drawn to the same scale", size=11, anchor="end", fill=MID, italic=True)
    s.h = y0 + 720 * k + 12
    s.save("modes.svg")


def pixels():
    """How a pixel becomes a colour, in each format."""
    s = Svg(640, 330)
    lanes = [
        ("A byte a pixel", "modes 0, 1, 3, 4, 5"),
        ("RGB565", "modes 2, 6"),
        ("RGB888", "modes 7, 8"),
        ("Bitplanes", "VID_CTRL_PLANES"),
    ]
    y = 16
    for k, (name, where) in enumerate(lanes):
        s.rect(10, y - 4, 620, 72, fill=PAPER if k % 2 == 0 else "white", rx=4)
        s.text(20, y + 16, name, size=13, weight=700, fill=BLUE)
        s.text(20, y + 33, where, size=10.5, fill=MID, mono=k == 3)
        y += 76
    box = lambda x, y, t, fill="white": (s.rect(x, y, 40, 26, fill=fill, stroke=SOFT), s.text(x + 20, y + 17.5, t, size=11.5, anchor="middle", mono=True))
    # a byte a pixel
    y = 24
    box(150, y, "$2A", "#fff3c4")
    s.text(170, y + 44, "the pixel", size=10.5, anchor="middle", fill=MID)
    s.line(194, y + 13, 246, y + 13, arrow=True)
    s.text(220, y + 6, "index", size=10, anchor="middle", fill=MID)
    s.rect(250, y - 6, 196, 38, fill="white", stroke=SOFT)
    s.text(258, y + 8, "palette[42]", size=11, mono=True, fill=MID)
    s.text(258, y + 25, "$FF2050C0", size=12, mono=True, weight=700)
    s.line(450, y + 13, 516, y + 13, arrow=True)
    s.rect(522, y - 2, 30, 30, fill="#2050c0", rx=3)
    s.text(566, y + 17, "on screen", size=10.5, fill=MID)
    # RGB565
    y += 76
    box(150, y, "$FC", "#fff3c4")
    box(190, y, "$00", "#fff3c4")
    s.text(190, y + 44, "two bytes, big endian", size=10.5, anchor="middle", fill=MID)
    s.line(234, y + 13, 262, y + 13, arrow=True)
    bits = "1111110000000000"
    for i, b in enumerate(bits):
        fill = "#ffd9d6" if i < 5 else ("#d9f2dc" if i < 11 else "#d6e6ff")
        s.rect(266 + i * 15, y, 15, 26, fill=fill, stroke=SOFT, sw=0.6)
        s.text(266 + i * 15 + 7.5, y + 17, b, size=10.5, anchor="middle", mono=True)
    s.text(266 + 37, y + 40, "red 31", size=10, anchor="middle", fill="#b3261e")
    s.text(266 + 120, y + 40, "green 32", size=10, anchor="middle", fill="#1e7b34")
    s.text(266 + 202, y + 40, "blue 0", size=10, anchor="middle", fill="#1e5fb3")
    s.line(510, y + 13, 516, y + 13, arrow=True)
    s.rect(522, y - 2, 30, 30, fill="#ff8000", rx=3)
    s.text(566, y + 17, "on screen", size=10.5, fill=MID)
    # RGB888
    y += 76
    for i, (t, fill) in enumerate([("$FF", "#ffd9d6"), ("$80", "#d9f2dc"), ("$00", "#d6e6ff")]):
        box(150 + i * 40, y, t, fill)
    s.text(210, y + 44, "red, green, blue", size=10.5, anchor="middle", fill=MID)
    s.line(274, y + 13, 516, y + 13, arrow=True)
    s.text(395, y + 6, "every one of 16.7 million colours, no palette", size=10.5, anchor="middle", fill=MID)
    s.rect(522, y - 2, 30, 30, fill="#ff8000", rx=3)
    s.text(566, y + 17, "on screen", size=10.5, fill=MID)
    # bitplanes
    y += 76
    for p, bit in enumerate("1011"):
        s.rect(150 + p * 34, y - 4, 30, 30, fill="#fff3c4" if bit == "1" else "white", stroke=SOFT)
        s.text(165 + p * 34, y + 15, bit, size=12, anchor="middle", mono=True, weight=700)
        s.text(165 + p * 34, y + 40, f"{p}", size=9.5, anchor="middle", fill=MID)
    s.text(218, y + 54, "the pixel's bit in planes 0–3", size=9.5, anchor="middle", fill=MID)
    s.line(288, y + 11, 330, y + 11, arrow=True)
    s.rect(334, y - 6, 112, 34, fill="white", stroke=SOFT)
    s.text(342, y + 7, "%1101 = 13", size=11, mono=True, fill=MID)
    s.text(342, y + 23, "palette[13]", size=11.5, mono=True, weight=700)
    s.line(450, y + 11, 516, y + 11, arrow=True)
    s.rect(522, y - 4, 30, 30, fill="#9e9e9e", rx=3)
    s.text(566, y + 15, "on screen", size=10.5, fill=MID)
    s.save("pixels.svg")


def bitplanes():
    s = Svg(640, 372)
    # four planes as cards, a pixel through them
    cols, rows, c = 12, 6, 13
    pattern = [
        "001111111100", "011000000110", "110011110011", "110011110011", "011000000110", "001111111100"]
    centres = []
    for p in range(4):
        ox, oy = 92 + p * 22, 24 + p * 30
        s.rect(ox - 4, oy - 4, cols * c + 8, rows * c + 8, fill="white", stroke=SOFT, rx=3)
        for yy in range(rows):
            for xx in range(cols):
                on = (pattern[yy][xx] == "1") != ((xx + yy + p) % 5 == 0)
                fill = BLUE if on else "#e8ecf7"
                if xx == 5 and yy == 2:
                    fill = GOLD if on else "#ffe08a"
                s.rect(ox + xx * c, oy + yy * c, c - 1.5, c - 1.5, fill=fill)
        centres.append((ox + 5 * c + 5.5, oy + 2 * c + 5.5))
        s.text(80, oy + 10, f"plane {p}", size=11, fill=MID, anchor="end")
    s.path("M" + " L".join(f"{x:.1f},{y:.1f}" for x, y in centres), stroke=GOLD, sw=1.2, dash="3,2")
    bits = ["1" if (pattern[2][5] == "1") != ((5 + 2 + p) % 5 == 0) else "0" for p in range(4)]
    s.text(30, 274, "The same pixel (x 5, y 2) in each plane gives one bit of its colour:", size=11.5, fill=DARK)
    x = 30
    for p in reversed(range(4)):
        s.rect(x, 286, 34, 28, fill="#fff3c4" if bits[p] == "1" else "white", stroke=SOFT)
        s.text(x + 17, 305, bits[p], size=13, anchor="middle", mono=True, weight=700)
        s.text(x + 17, 328, f"bit {p}", size=10, anchor="middle", fill=MID)
        x += 36
    value = int("".join(reversed(bits)), 2)
    s.line(x + 6, 300, x + 40, 300, arrow=True)
    s.text(x + 48, 305, f"%{''.join(reversed(bits))} = colour {value}: palette[{value}]", size=12.5, mono=True, weight=700)
    s.text(30, 356, "Four planes: 16 colours. Eight planes: 256. Each plane is a whole picture of one bit a pixel.",
           size=11, fill=MID)
    # memory layout on the right
    mx, my = 382, 38
    s.text(mx - 70, my - 14, "In memory, one plane after the other:", size=11.5, fill=DARK)
    for p in range(4):
        s.rect(mx, my + p * 32, 236, 27, fill=["#e3ecff", "#dde6ff"][p % 2], stroke=SOFT)
        s.text(mx + 10, my + p * 32 + 18, f"plane {p}", size=11.5, weight=600)
        s.text(mx + 228, my + p * 32 + 18, "(width/8) × height", size=10.5, anchor="end", fill=MID)
    s.text(mx - 8, my + 11, "VID_BITMAP", size=10, anchor="end", mono=True, fill=MID)
    s.line(mx - 14, my + 17, mx - 14, my + 32, arrow=True)
    s.text(mx - 8, my + 46, "VID_PLANESTEP", size=9.5, anchor="end", mono=True, fill=MID)
    # a byte: eight pixels
    by = my + 160
    s.text(mx - 8, by - 24, "A byte of a plane is eight pixels,", size=11, fill=DARK)
    s.text(mx - 8, by - 10, "the leftmost in bit 7:", size=11, fill=DARK)
    for i, b in enumerate("10110010"):
        s.rect(mx - 8 + i * 30, by, 28, 24, fill=BLUE if b == "1" else "#e8ecf7")
        s.text(mx - 8 + i * 30 + 14, by + 38, f"{7 - i}", size=10, anchor="middle", fill=MID, mono=True)
    s.text(mx - 16, by + 38, "bit", size=10, fill=MID, anchor="end")
    s.save("bitplanes.svg")


def layers():
    s = Svg(640, 372)
    names = [
        ("Backdrop colour", "#1b2a6b"), ("Sprites, priority 0", None), ("Bitmap", "#c9d3ee"),
        ("Sprites, priority 1", None), ("Tile layer 1", "#a5d6a7"), ("Sprites, priority 2", None),
        ("Tile layer 0", "#66bb6a"), ("Sprites, priority 3", None)]
    for i, (name, fill) in enumerate(names):
        y = 318 - i * 40
        x = 60 + i * 12
        pts = [(x, y), (x + 260, y), (x + 320, y - 34), (x + 60, y - 34)]
        if fill:
            s.poly(pts, fill, stroke="#7f8bb8", sw=0.8, opacity=0.92)
            if name.startswith("Tile"):
                for t in range(6):
                    tx = x + 70 + t * 32 + (t % 2) * 4
                    s.poly([(tx, y - 8), (tx + 22, y - 8), (tx + 30, y - 22), (tx + 8, y - 22)], "#2e7d32" if "0" in name else "#43a047")
        else:
            s.poly(pts, "#ffffff", stroke="#c0c7de", sw=0.8, opacity=0.25)
            for t in range(3):
                cx = x + 100 + t * 60 + (i * 13) % 40
                s.add(f'<ellipse cx="{cx}" cy="{y - 17}" rx="12" ry="7" fill="{RAINBOW[(i + t) % 6]}"/>')
        s.text(x + 334, y - 13, name, size=12, weight=600 if fill else 400, fill=DARK if fill else MID)
    s.text(16, 340, "back", size=12, weight=700, fill=MID)
    s.text(16, 38, "front", size=12, weight=700, fill=MID)
    s.line(30, 326, 30, 48, arrow=True, stroke=SOFT)
    s.save("layers.svg")


def scroll():
    s = Svg(640, 240)
    k = 0.4
    x0, y0, W, H = 90, 40, 1280 * k, 360 * k
    s.rect(x0, y0, W, H, fill=PAPER, stroke=SOFT)
    # a landscape on the big picture
    s.path(f"M{x0},{y0 + H * 0.7} " + " ".join(f"L{x0 + i * W / 16:.1f},{y0 + H * (0.55 + 0.15 * ((i * 7) % 5) / 4):.1f}" for i in range(17))
           + f" L{x0 + W},{y0 + H} L{x0},{y0 + H} z", fill="#c8e6c9", stroke="none")
    sx = 300 * k
    s.rect(x0 + sx, y0, 640 * k, H, fill=BLUE, opacity=0.12, stroke=BLUE, sw=2)
    s.text(x0 + sx + 640 * k / 2, y0 + H / 2 + 4, "the screen: 640 pixels", size=12.5, anchor="middle", fill=BLUE, weight=700)
    s.line(x0, y0 - 14, x0 + W, y0 - 14, arrow=True, arrow_start=True, stroke=SOFT)
    s.text(x0 + W / 2, y0 - 20, "one line of the picture: 1280 bytes", size=11, anchor="middle", fill=MID)
    s.line(x0, y0 + H + 14, x0 + sx, y0 + H + 14, arrow=True, arrow_start=True, stroke=SOFT)
    s.text(x0 + sx / 2, y0 + H + 30, "VID_SCROLLX", size=11, anchor="middle", fill=MID, mono=True)
    s.line(x0 + sx + 640 * k, y0 + H + 14, x0 + W, y0 + H + 14, stroke="none")
    s.text(x0 + W, y0 + H + 30, "VID_MODULO = 1280 − 640: skipped from the end", size=10.5, fill=MID, anchor="end")
    s.text(x0 + W, y0 + H + 44, "of one shown line to the start of the next", size=10.5, fill=MID, anchor="end")
    s.text(x0 - 6, y0 + 4, "VID_BITMAP", size=10, anchor="end", mono=True, fill=MID)
    s.circle(x0, y0, 3, BLUE)
    s.save("scroll.svg")


def beam():
    s = Svg(640, 260)
    x0, y0, w, h = 30, 20, 300, 170
    s.rect(x0, y0, w, h, fill="#10153a", rx=4)
    for i in range(9):
        y = y0 + 12 + i * 18
        s.line(x0 + 10, y, x0 + w - 14, y, stroke="#ffd400", sw=1.4, arrow=i < 8)
        if i < 8:
            s.line(x0 + w - 14, y, x0 + 10, y + 18, stroke="#6c7bd6", sw=0.7, dash="3,3")
    s.text(x0 + w / 2, y0 + h + 18, "The beam draws line after line, left to right, top to bottom", size=11, anchor="middle", fill=MID)
    # the beam's spot
    s.circle(x0 + 160, y0 + 12 + 5 * 18, 5, "#ffffff")
    s.text(x0 + 168, y0 + 12 + 5 * 18 - 8, "VID_BEAM, VID_BEAM_X", size=9.5, fill="#ffffff", mono=True)
    tx = 370
    events = [
        (y0 + 4, "Line 0 starts: the vertical blank interrupt", True),
        (y0 + 34, "Each line: 1,666,666 ÷ height cycles", False),
        (y0 + 54, "  640 × 360: 4,630 cycles, 7 a pixel", False),
        (y0 + 84, "The line list's entries for a line run", True),
        (y0 + 100, "  before it is drawn, COP_HPOS ones", False),
        (y0 + 116, "  at their place along it", False),
        (y0 + 146, "Palette writes land where the beam is", True),
        (y0 + 170, "The last line ends: 1,666,666 cycles", False),
    ]
    for y, t, bold in events:
        s.text(tx, y + 10, t, size=11, weight=600 if bold else 400, fill=DARK if bold else MID)
    s.line(tx - 12, y0 + 6, tx - 12, y0 + 176, stroke=SOFT, arrow=True)
    s.text(tx - 16, y0 + 196, "time in the frame", size=10, fill=MID, anchor="start")
    s.save("beam.svg")


def sprite():
    s = Svg(640, 240)
    c = 9
    img = ["0000111111110000", "0001222222221000", "0012222332222100", "0122223333222210",
           "1222233333322221", "1222223333222221", "1222222332222221", "1222222222222221",
           "1222222222222221", "1222222222222221", "0122222222222210", "0012222222222100",
           "0001222222221000", "0000111111110000", "0000000000000000", "0000000000000000"]
    colours = {"1": "#0b2a9b", "2": "#1e88e5", "3": "#bbdefb"}
    ox, oy = 110, 40
    for yy, row in enumerate(img):
        for xx, ch in enumerate(row):
            fill = colours.get(ch)
            if fill is None:
                fill = "#e4e7f0" if (xx + yy) % 2 == 0 else "#f4f5f9"
            s.rect(ox + xx * c, oy + yy * c, c, c, fill=fill)
    s.rect(ox, oy, 16 * c, 16 * c, stroke=SOFT, sw=1)
    s.circle(ox, oy, 4, "#e53935")
    s.text(ox - 4, oy - 9, "(SPR_X, SPR_Y)", size=11, mono=True, fill="#b3261e")
    s.line(ox, oy + 16 * c + 12, ox + 16 * c, oy + 16 * c + 12, arrow=True, arrow_start=True, stroke=SOFT)
    s.text(ox + 8 * c, oy + 16 * c + 27, "SPR_W", size=10.5, anchor="middle", mono=True, fill=MID)
    s.line(ox + 16 * c + 12, oy, ox + 16 * c + 12, oy + 16 * c, arrow=True, arrow_start=True, stroke=SOFT)
    s.text(ox + 16 * c + 18, oy + 8 * c, "SPR_H", size=10.5, mono=True, fill=MID)
    cx, cy = ox + 8 * c, oy + 8 * c
    s.circle(cx, cy, 3.5, YELLOW, stroke=DARK, sw=0.8)
    s.path(f"M{cx + 40},{cy - 26} A48,48 0 0 1 {cx + 46},{cy + 20}", stroke=GOLD, sw=1.6, arrow=True)
    tx = 360
    notes = [
        ("One byte a pixel, palette indices;", False), ("colour 0 is see-through (the checks).", False),
        ("", False),
        ("The position is 16.16 fixed point:", True), ("$00A0_8000 = 160.5 pixels", False),
        ("", False),
        ("Scaled and turned about its centre", True), ("(X + W/2, Y + H/2):", False),
        ("SPR_SCALEX $0001_8000 = 1.5 times", False), ("SPR_ANGLE 16384 = a quarter turn", False),
    ]
    y = 46
    for t, bold in notes:
        if t:
            s.text(tx, y, t, size=11.5, weight=600 if bold else 400, fill=DARK if bold else MID)
        y += 17
    s.save("sprite.svg")


def tiles():
    s = Svg(640, 250)
    tile_cols = ["#81c784", "#4caf50", "#8d6e63", "#90caf9", "#fff59d", "#ce93d8"]
    # the tiles
    tx, ty = 40, 36
    s.text(tx, ty - 12, "TL_TILES: the tiles' pixels", size=11.5, weight=600)
    for t in range(6):
        x = tx + t * 34
        s.rect(x, ty, 28, 28, fill=tile_cols[t], stroke=SOFT)
        s.text(x + 14, ty + 42, str(t), size=10.5, anchor="middle", mono=True, fill=MID)
    # the map
    mx, my = 40, 110
    grid = ["33333333", "33433333", "33333343", "11111111", "02020202"]
    s.text(mx, my - 12, "TL_MAP: a word a tile", size=11.5, weight=600)
    for yy, row in enumerate(grid):
        for xx, ch in enumerate(row):
            s.rect(mx + xx * 26, my + yy * 22, 25, 21, fill="white", stroke="#c5cde6", sw=0.6)
            s.text(mx + xx * 26 + 12.5, my + yy * 22 + 15, ch, size=10.5, anchor="middle", mono=True)
    # the picture
    px, py = 300, 30
    s.text(px, py - 6, "On the screen, the map repeats in every direction:", size=11.5, weight=600)
    for rep in range(2):
        for yy, row in enumerate(grid):
            for xx, ch in enumerate(row):
                x = px + rep * 8 * 18 + xx * 18
                s.rect(x, py + yy * 18 + 6, 18, 18, fill=tile_cols[int(ch)])
    s.rect(px + 40, py + 6, 8 * 18, 5 * 18, stroke=BLUE, sw=2)
    s.text(px + 40 + 4 * 18, py + 5 * 18 + 24, "the screen, at TL_SCROLLX", size=10.5, anchor="middle", fill=BLUE)
    # the entry
    ex, ey = 300, 180
    s.text(ex, ey - 8, "A map entry:", size=11.5, weight=600)
    fields = [("15–14", 2, "#f4f5f9"), ("13 flip y", 1, "#ffe0b2"), ("12 flip x", 1, "#ffe0b2"), ("11–0: the tile, 0–4095", 12, "#d6e6ff")]
    x = ex
    for label, n, fill in fields:
        s.rect(x, ey, n * 20, 26, fill=fill, stroke=SOFT)
        s.text(x + n * 10, ey + 17, label if n > 1 else label.split()[0], size=10.5, anchor="middle")
        x += n * 20
    s.text(ex + 2 * 20 + 10, ey + 42, "flip y", size=9.5, anchor="middle", fill=MID)
    s.text(ex + 3 * 20 + 10, ey + 56, "flip x", size=9.5, anchor="middle", fill=MID)
    s.save("tiles.svg")


def blitter():
    s = Svg(640, 250)
    # the source picture
    sx, sy, sw_, sh = 30, 40, 220, 150
    s.text(sx, sy - 12, "Source: a sheet of bobs", size=11.5, weight=600)
    s.rect(sx, sy, sw_, sh, fill=PAPER, stroke=SOFT)
    for i in range(4):
        for j in range(3):
            fill = RAINBOW[(i + j) % 6]
            s.circle(sx + 28 + i * 54, sy + 26 + j * 48, 16, fill)
    s.rect(sx + 66, sy + 58, 52, 44, stroke=BLUE, sw=2)
    s.circle(sx + 66, sy + 58, 3, BLUE)
    s.text(sx + 70, sy + 54, "BLT_SRC", size=10, mono=True, fill=BLUE)
    s.line(sx, sy + sh + 14, sx + sw_, sy + sh + 14, arrow=True, arrow_start=True, stroke=SOFT)
    s.text(sx + sw_ / 2, sy + sh + 29, "BLT_SRC_STRIDE: bytes from a row to the next", size=10, anchor="middle", fill=MID)
    # the screen
    dx, dy, dw, dh = 330, 40, 290, 150
    s.text(dx, dy - 12, "Destination: the screen", size=11.5, weight=600)
    s.rect(dx, dy, dw, dh, fill="#10153a")
    s.circle(dx + 180 + 26, dy + 70 + 22, 16 * 1.0, RAINBOW[2])
    s.rect(dx + 180, dy + 70, 52, 44, stroke=YELLOW, sw=2)
    s.circle(dx + 180, dy + 70, 3, YELLOW)
    s.text(dx + 184, dy + 64, "BLT_DST", size=10, mono=True, fill=YELLOW)
    s.line(dx + 180, dy + 124, dx + 232, dy + 124, stroke=YELLOW, arrow=True, arrow_start=True, sw=1)
    s.text(dx + 206, dy + 138, "BLT_W", size=9.5, anchor="middle", mono=True, fill=YELLOW)
    s.line(dx + 242, dy + 70, dx + 242, dy + 114, stroke=YELLOW, arrow=True, arrow_start=True, sw=1)
    s.text(dx + 248, dy + 96, "BLT_H", size=9.5, mono=True, fill=YELLOW)
    s.line(dx, dy + dh + 14, dx + dw, dy + dh + 14, arrow=True, arrow_start=True, stroke=SOFT)
    s.text(dx + dw / 2, dy + dh + 29, "BLT_DST_STRIDE: the screen's line, e.g. 640", size=10, anchor="middle", fill=MID)
    s.path(f"M{sx + 120},{sy + 80} C {sx + 220},{sy + 20} {dx + 120},{dy + 40} {dx + 176},{dy + 86}", stroke=GOLD, sw=1.6, arrow=True)
    s.text(285, 30, "BLT_COPY", size=11, anchor="middle", mono=True, fill=GOLD, weight=700)
    s.save("blitter.svg")


def cpu():
    s = Svg(640, 330)
    x = 110
    s.text(20, 22, "Data registers", size=12, weight=700, fill=BLUE)
    for i in range(8):
        y = 30 + i * 20
        s.rect(x, y, 300, 17, fill=PAPER if i else "#fff3c4", stroke=SOFT, sw=0.8)
        s.text(x - 10, y + 13, f"D{i}", size=11.5, anchor="end", mono=True, weight=700)
    # the sizes on D0
    s.line(x, 28, x + 300, 28, stroke="none")
    for label, x1 in ((".l 31–0", x), (".w 15–0", x + 150), (".b 7–0", x + 225)):
        s.line(x1, 24, x + 300, 24 - (0 if label.startswith(".l") else 0), stroke="none")
    s.text(x + 300, 22, "bits 31 … 0", size=10, fill=MID, anchor="end")
    s.rect(x + 150, 30, 150, 17, fill="#ffe9a8", stroke=SOFT, sw=0.8)
    s.rect(x + 225, 30, 75, 17, fill="#ffd54f", stroke=SOFT, sw=0.8)
    s.text(x + 75, 43, ".l", size=10.5, anchor="middle", mono=True, fill=MID)
    s.text(x + 187, 43, ".w", size=10.5, anchor="middle", mono=True, fill=MID)
    s.text(x + 262, 43, ".b", size=10.5, anchor="middle", mono=True)
    s.text(x + 310, 43, "numbers, counters, anything", size=10.5, fill=MID)
    y0 = 30 + 8 * 20 + 18
    s.text(20, y0 - 4, "Address registers", size=12, weight=700, fill=BLUE)
    for i in range(8):
        y = y0 + 4 + (i // 4) * 0 + i * 0
    for i in range(8):
        col, row = i % 4, i // 4
        bx, by = x + col * 76, y0 + 4 + row * 20
        s.rect(bx, by, 72, 17, fill=PAPER, stroke=SOFT, sw=0.8)
        s.text(bx + 36, by + 13, f"A{i}" + (" = SP" if i == 7 else ""), size=11, anchor="middle", mono=True, weight=700)
    s.text(x + 310, y0 + 17, "pointers: (a0), 8(a0), (a0)+ …", size=10.5, fill=MID)
    s.text(x + 310, y0 + 37, "A7 is the stack pointer", size=10.5, fill=MID)
    y1 = y0 + 62
    s.text(20, y1 + 13, "PC", size=11.5, mono=True, weight=700)
    s.rect(x, y1, 300, 17, fill=PAPER, stroke=SOFT, sw=0.8)
    s.text(x + 310, y1 + 13, "the next instruction", size=10.5, fill=MID)
    y2 = y1 + 30
    s.text(20, y2 + 13, "SR", size=11.5, mono=True, weight=700)
    flags = ["T", "T", "S", "M", "", "I", "I", "I", "", "", "", "X", "N", "Z", "V", "C"]
    for i, f in enumerate(flags):
        fill = "#ffe9a8" if i >= 11 else PAPER
        s.rect(x + i * 18.75, y2, 18.75, 17, fill=fill, stroke=SOFT, sw=0.6)
        s.text(x + i * 18.75 + 9.4, y2 + 13, f, size=10.5, anchor="middle", mono=True)
    s.text(x, y2 + 30, "system byte: trace, supervisor, interrupt mask", size=9.5, fill=MID)
    s.text(x + 300, y2 + 43, "CCR: X extend, N negative, Z zero, V overflow, C carry", size=9.5, anchor="end", fill=MID)
    s.text(x + 310, y2 + 13, "the CPU's state and the flags", size=10.5, fill=MID)
    y3 = y2 + 58
    s.text(20, y3 + 13, "FP0–FP7", size=11.5, mono=True, weight=700)
    for i in range(8):
        s.rect(x + i * 37.5, y3, 35, 17, fill="#e6f6ea", stroke=SOFT, sw=0.8)
        s.text(x + i * 37.5 + 17.5, y3 + 13, f"FP{i}", size=10, anchor="middle", mono=True)
    s.text(x + 310, y3 + 13, "the FPU: 80-bit floating point", size=10.5, fill=MID)
    s.h = y3 + 26
    s.save("cpu.svg")


def endian():
    s = Svg(640, 150)
    s.text(20, 22, "move.l #$12345678,(a0) puts it in memory most significant byte first:", size=11.5)
    for i, b in enumerate(["$12", "$34", "$56", "$78"]):
        x = 40 + i * 64
        s.rect(x, 36, 60, 30, fill=["#ffd9d6", "#ffe9a8", "#d9f2dc", "#d6e6ff"][i], stroke=SOFT)
        s.text(x + 30, 56, b, size=13, anchor="middle", mono=True, weight=700)
        s.text(x + 30, 84, f"a0+{i}" if i else "a0", size=10.5, anchor="middle", mono=True, fill=MID)
    notes = [("move.l (a0),d0", "→ $12345678"), ("move.w (a0),d0", "→ $1234 (the low word of d0)"),
             ("move.b 3(a0),d0", "→ $78 (the low byte of d0)")]
    for i, (a, b) in enumerate(notes):
        s.text(330, 50 + i * 22, a, size=11.5, mono=True, weight=700)
        s.text(470, 50 + i * 22, b, size=11, fill=MID)
    s.text(20, 118, "Words and longs are big endian, as everything in Nova 68: the registers of the chips too.", size=11, fill=MID)
    s.text(20, 136, "A .w or .b write to a data register changes only its low word or byte; the rest stays.", size=11, fill=MID)
    s.save("endian.svg")


def stack():
    s = Svg(640, 230)
    x, w = 170, 150
    rows = [("…", ""), ("saved A2", "movem.l d2-d3/a2,-(sp)"), ("saved D3", ""), ("saved D2", ""),
            ("return address", "bsr routine"), ("the caller's", "")]
    y = 20
    for i, (label, note) in enumerate(reversed(rows)):
        pass
    top = 30
    for i, (label, note) in enumerate(rows):
        y = top + i * 28
        fill = "#fff3c4" if label.startswith("saved") else (LIGHT if label == "return address" else PAPER)
        s.rect(x, y, w, 26, fill=fill, stroke=SOFT)
        s.text(x + w / 2, y + 17, label, size=11.5, anchor="middle")
        if note:
            s.text(x + w + 16, y + 17, note, size=11, mono=True, fill=MID)
    s.line(x - 50, top + 28 + 13, x - 4, top + 28 + 13, arrow=True)
    s.text(x - 56, top + 28 + 17, "SP", size=12, anchor="end", mono=True, weight=700)
    s.text(x - 56, top + 4, "lower", size=10, anchor="end", fill=MID)
    s.text(x - 56, top + 6 * 28 - 4, "higher", size=10, anchor="end", fill=MID)
    s.line(x - 30, top + 6 * 28 - 10, x - 30, top + 14, stroke=SOFT, arrow=True)
    s.text(20, 216, "The stack grows down: -(sp) puts a value below, (sp)+ takes it back. Take things back in the reverse order.",
           size=10.5, fill=MID)
    s.save("stack.svg")


def spectrum():
    s = Svg(640, 150)
    x0, y0, seg = 20, 40, 60
    s.text(x0, 22, "One line of the screen, ten segments of 32 pixels:", size=11.5)
    for k in range(10):
        fill = "#d6e6ff" if k % 2 == 0 else "#ffe0b2"
        s.rect(x0 + k * seg, y0, seg - 2, 30, fill=fill, stroke=SOFT)
        s.text(x0 + k * seg + seg / 2 - 1, y0 + 19, f"bank {k % 2}", size=10.5, anchor="middle")
        s.text(x0 + k * seg + seg / 2 - 1, y0 + 44, f"{k * 32}", size=9.5, anchor="middle", fill=MID, mono=True)
    s.rect(x0 + 2 * seg, y0 - 4, seg - 2, 38, stroke=BLUE, sw=2)
    s.path(f"M{x0 + 2.5 * seg},{y0 + 60} C {x0 + 2.6 * seg},{y0 + 92} {x0 + 3.4 * seg},{y0 + 92} {x0 + 3.5 * seg},{y0 + 52}",
           stroke=GOLD, sw=1.6, arrow=True)
    s.text(x0 + 4.1 * seg, y0 + 84, "While segment 2 shows (bank 0), the CPU fills bank 1 for segment 3:", size=11, fill=DARK)
    s.text(x0 + 4.1 * seg, y0 + 100, "a whole segment's time, about 930 cycles, for 16 writes.", size=11, fill=MID)
    s.save("spectrum.svg")


def main():
    os.makedirs(OUT, exist_ok=True)
    for f in (memory_map, modes, pixels, bitplanes, layers, scroll, beam, sprite, tiles, blitter, cpu, endian, stack, spectrum):
        f()
    print("wrote", OUT)


if __name__ == "__main__":
    main()
