#!/usr/bin/env python3
"""Makes the pictures for spectrum.s: a ray-traced scene, shiny balls on a chequered floor
under an evening sky, as Nova 68 bitplanes (320 x 180) in two ways:

  spectrum.dat  four planes of 7,200 bytes (plane 0 first), then 1,800 palettes of 16
                colours ($AARRGGBB): one for each 32-pixel segment of each line, in order
  plain.dat     four planes, then one palette of 16 colours for the whole picture

Run it in this folder: python3 tools/assets/examples/asm/spectrum/make_picture.py [preview.ppm]
(with a name, it also writes the picture as the trick shows it, to look at).
"""
import os; os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', '..', '..', '..', 'HD', 'examples', 'asm', 'spectrum'))  # writes beside its data, in HD/examples/asm/spectrum
import math
import struct
import sys

W, H, SEG = 320, 180, 32
SAMPLES = 2                                     # 2 x 2 rays a pixel: smooth edges


def norm(x, y, z):
    length = math.sqrt(x * x + y * y + z * z)
    return x / length, y / length, z / length


SUN = norm(-0.65, 0.55, -0.45)                  # towards the sun: up on the left, behind us
SUN_COLOUR = (1.0, 0.86, 0.68)
AMBIENT = (0.22, 0.25, 0.36)

# centre, radius, colour, how much it mirrors, shininess
SPHERES = [
    ((0.0, 1.0, 0.8), 1.0, (0.92, 0.92, 0.96), 0.80, 80),
    ((-2.2, 0.7, 0.1), 0.7, (0.88, 0.16, 0.12), 0.22, 30),
    ((2.15, 0.8, 0.3), 0.8, (0.12, 0.48, 0.86), 0.28, 30),
    ((1.05, 0.36, -1.25), 0.36, (0.98, 0.72, 0.18), 0.35, 60),
    ((-0.95, 0.3, -1.55), 0.3, (0.62, 0.24, 0.82), 0.30, 60),
]
FLOOR = "floor"


def sky(dx, dy, dz):
    t = max(0.0, dy) ** 0.55                    # the horizon's orange up to a deep blue
    r = 1.00 + (0.10 - 1.00) * t
    g = 0.58 + (0.16 - 0.58) * t
    b = 0.36 + (0.42 - 0.36) * t
    s = max(0.0, dx * SUN[0] + dy * SUN[1] + dz * SUN[2])
    glow = s ** 400 * 2.5 + s ** 14 * 0.35      # the sun and the haze round it (seen in the balls)
    return r + glow, g + glow * 0.85, b + glow * 0.55


def hit(ox, oy, oz, dx, dy, dz):
    best, what = 1e30, None
    for s in SPHERES:
        (cx, cy, cz), radius = s[0], s[1]
        lx, ly, lz = ox - cx, oy - cy, oz - cz
        b = lx * dx + ly * dy + lz * dz
        d = b * b - (lx * lx + ly * ly + lz * lz - radius * radius)
        if d > 0:
            t = -b - math.sqrt(d)
            if 1e-4 < t < best:
                best, what = t, s
    if dy < 0:
        t = -oy / dy
        if 1e-4 < t < best:
            best, what = t, FLOOR
    return best, what


def shadowed(px, py, pz):
    for (cx, cy, cz), radius, *_ in SPHERES:
        lx, ly, lz = px - cx, py - cy, pz - cz
        b = lx * SUN[0] + ly * SUN[1] + lz * SUN[2]
        d = b * b - (lx * lx + ly * ly + lz * lz - radius * radius)
        if d > 0 and -b - math.sqrt(d) > 1e-4:
            return True
    return False


def trace(ox, oy, oz, dx, dy, dz, depth=0):
    t, what = hit(ox, oy, oz, dx, dy, dz)
    if what is None:
        return sky(dx, dy, dz)
    px, py, pz = ox + dx * t, oy + dy * t, oz + dz * t
    if what is FLOOR:
        nx, ny, nz = 0.0, 1.0, 0.0
        light_square = (math.floor(px) + math.floor(pz)) & 1
        colour = (0.86, 0.80, 0.70) if light_square else (0.14, 0.30, 0.38)
        mirror, shine = 0.16, 0
    else:
        (cx, cy, cz), radius, colour, mirror, shine = what
        nx, ny, nz = (px - cx) / radius, (py - cy) / radius, (pz - cz) / radius
    diffuse = nx * SUN[0] + ny * SUN[1] + nz * SUN[2]
    lit = diffuse > 0 and not shadowed(px, py, pz)
    sun = diffuse if lit else 0.0
    local = [colour[i] * (AMBIENT[i] + SUN_COLOUR[i] * sun) for i in range(3)]
    dn = dx * nx + dy * ny + dz * nz
    rx, ry, rz = dx - 2 * dn * nx, dy - 2 * dn * ny, dz - 2 * dn * nz
    if lit and shine:
        spec = max(0.0, rx * SUN[0] + ry * SUN[1] + rz * SUN[2]) ** shine
        local = [local[i] + spec * SUN_COLOUR[i] for i in range(3)]
    if depth < 3 and mirror > 0:
        seen = trace(px, py, pz, rx, ry, rz, depth + 1)
        local = [local[i] * (1 - mirror) + seen[i] * mirror for i in range(3)]
    if what is FLOOR:                           # far away it fades into the haze
        fog = 1 - math.exp(-t * 0.03)
        haze = sky(dx, 0.0, dz)
        local = [local[i] * (1 - fog) + haze[i] * fog for i in range(3)]
    return local


def render():
    eye = (0.0, 1.35, -5.2)
    fx, fy, fz = norm(0.0 - eye[0], 0.75 - eye[1], 0.2 - eye[2])
    rx, ry, rz = norm(fz, 0.0, -fx)
    ux, uy, uz = fy * rz - fz * ry, fz * rx - fx * rz, fx * ry - fy * rx
    half_w = math.tan(math.radians(56) / 2)
    half_h = half_w * H / W
    pixels = []
    for y in range(H):
        for x in range(W):
            acc = [0.0, 0.0, 0.0]
            for sy in range(SAMPLES):
                for sx in range(SAMPLES):
                    u = ((x + (sx + 0.5) / SAMPLES) / W * 2 - 1) * half_w
                    v = (1 - (y + (sy + 0.5) / SAMPLES) / H * 2) * half_h
                    dx, dy, dz = norm(fx + rx * u + ux * v, fy + ry * u + uy * v, fz + rz * u + uz * v)
                    c = trace(eye[0], eye[1], eye[2], dx, dy, dz)
                    for i in range(3):
                        acc[i] += c[i]
            n = SAMPLES * SAMPLES
            pixels.append(tuple(min(255, max(0, round(255 * a / n))) for a in acc))
    return pixels


# ── Colours: the 16 that suit a group of pixels best ────────────────────

def distance(a, b):
    dr, dg, db = a[0] - b[0], a[1] - b[1], a[2] - b[2]
    return 2 * dr * dr + 4 * dg * dg + 3 * db * db


def nearest(p, palette):
    best, index = 1 << 60, 0
    for i, c in enumerate(palette):
        d = distance(p, c)
        if d < best:
            best, index = d, i
    return index


def quantise(pixels, k=16, rounds=5):
    """Median cut, then a few rounds of k-means. → the palette (k colours), each pixel's index."""
    unique = sorted(set(pixels))
    if len(unique) <= k:
        palette = unique + [unique[0]] * (k - len(unique))
        return palette, [palette.index(p) for p in pixels]
    boxes = [list(pixels)]
    while len(boxes) < k:
        widest, which, channel = -1, 0, 0
        for i, box in enumerate(boxes):
            if len(set(box)) < 2:
                continue
            for c in range(3):
                spread = max(p[c] for p in box) - min(p[c] for p in box)
                if spread > widest:
                    widest, which, channel = spread, i, c
        if widest <= 0:
            break
        box = sorted(boxes.pop(which), key=lambda p: p[channel])
        half = len(box) // 2
        boxes += [box[:half], box[half:]]
    palette = [tuple(sum(p[c] for p in b) / len(b) for c in range(3)) for b in boxes]
    sample = pixels if len(pixels) <= 20000 else pixels[::4]
    for _ in range(rounds):
        sums = [[0, 0, 0, 0] for _ in palette]
        for p in sample:
            s = sums[nearest(p, palette)]
            s[0] += p[0]
            s[1] += p[1]
            s[2] += p[2]
            s[3] += 1
        palette = [(s[0] / s[3], s[1] / s[3], s[2] / s[3]) if s[3] else palette[i] for i, s in enumerate(sums)]
    palette = [tuple(round(v) for v in c) for c in palette]
    palette += [palette[0]] * (k - len(palette))
    return palette, [nearest(p, palette) for p in pixels]


def planes(indices):
    """Colour indices (0-15) a pixel, row by row → four planes, 40 bytes a row, plane 0 first."""
    out = bytearray(4 * W // 8 * H)
    size = W // 8 * H
    for i, c in enumerate(indices):
        y, x = divmod(i, W)
        for p in range(4):
            if c >> p & 1:
                out[p * size + y * (W // 8) + x // 8] |= 0x80 >> (x & 7)
    return out


def argb(c):
    return struct.pack(">I", 0xFF000000 | c[0] << 16 | c[1] << 8 | c[2])


def main():
    pixels = render()

    # The trick: 16 colours for each 32-pixel segment of each line
    indices, palettes, shown = [0] * (W * H), bytearray(), [None] * (W * H)
    for y in range(H):
        for s in range(W // SEG):
            at = y * W + s * SEG
            palette, which = quantise(pixels[at:at + SEG])
            palettes += b"".join(argb(c) for c in palette)
            for i, n in enumerate(which):
                indices[at + i] = n
                shown[at + i] = palette[n]
    with open("spectrum.dat", "wb") as f:
        f.write(planes(indices) + palettes)

    # Without it: 16 colours for the whole picture
    palette, which = quantise(pixels, rounds=8)
    with open("plain.dat", "wb") as f:
        f.write(planes(which) + b"".join(argb(c) for c in palette))

    print(f"spectrum.dat: {len(set(shown))} colours; plain.dat: 16")
    if len(sys.argv) > 1:
        with open(sys.argv[1], "wb") as f:
            f.write(b"P6 %d %d 255\n" % (W * 2, H) + bytes(
                v for y in range(H) for c in shown[y * W:(y + 1) * W] + [palette[n] for n in which[y * W:(y + 1) * W]] for v in c))


if __name__ == "__main__":
    main()
