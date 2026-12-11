#!/usr/bin/env python3
"""The cover picture of the manual: the ray-traced scene of HD/examples/asm/spectrum, large.

    python3 tools/make_cover.py      → docs/images/cover.png (1600 × 900; about a minute)

The book uses docs/images/cover.jpg if it is there (smaller; made from the PNG), else the PNG.
"""
import os
import struct
import sys
import zlib

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
sys.path.insert(0, os.path.join(ROOT, "HD", "examples", "asm", "spectrum"))
import make_picture as scene  # noqa: E402

scene.W, scene.H = 1600, 900
pixels = scene.render()
rows = b"".join(b"\0" + bytes(v for p in pixels[y * scene.W:(y + 1) * scene.W] for v in p) for y in range(scene.H))


def chunk(kind, data):
    return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data) & 0xFFFFFFFF)


png = (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", scene.W, scene.H, 8, 2, 0, 0, 0)) +
       chunk(b"IDAT", zlib.compress(rows, 9)) + chunk(b"IEND", b""))
out = os.path.join(ROOT, "docs", "images", "cover.png")
with open(out, "wb") as fh:
    fh.write(png)
print("wrote", out)
