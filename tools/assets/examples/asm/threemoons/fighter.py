"""Three Moons: a fighter, drawn from a skeleton.

A pose is where the hips, the hands and the feet are; the knees and the elbows follow. The
body is tapered capsules seen straight from the side, each pixel with its height and its
normal, so the light, the folds and the lines between the limbs come by themselves. A pixel
of the result is a material and a shade (1–47); the game gives each fighter colours of its own.
"""
import numpy as np

SS = 3                                                   # drawn this many times larger, then made smaller
THIGH, SHIN, TORSO, UPPER, LOWER = 27.0, 27.0, 34.0, 17.5, 17.0

# materials: the first index, how many shades (dark to light)
GI, BELT, SKIN, HAIR, LINE = (1, 16), (17, 8), (25, 14), (39, 7), 47


def v(*a):
    return np.array(a, float)


GUARD = dict(hip=v(0, 50), lean=7, yaw=42, hyaw=30, head=0, rot=0,
             hf=v(25, -5, -3), hn=v(13, -13, 9), ff=v(18, 4), fn=v(-17, 4), pf=0, pn=0, tail=0)


def pose(base=GUARD, **k):
    p = dict(base)
    for a, b in k.items():
        p[a] = v(*b) if isinstance(b, tuple) else b
    return p


def between(a, b, t):
    return {k: a[k] * (1 - t) + b[k] * t for k in a}


def joint(a, t, l1, l2, hint):
    """Two bones from A towards T, bent the way HINT points → the joint, the end."""
    d = t - a
    n = np.linalg.norm(d) + 1e-6
    u = d / n
    reach = (l1 + l2) * 0.995
    if n > reach:
        n = reach
        t = a + u * n
    n = max(n, abs(l1 - l2) + 1)
    x = (l1 * l1 - l2 * l2 + n * n) / (2 * n)
    h = np.sqrt(max(l1 * l1 - x * x, 0))
    q = hint - u * np.dot(hint, u)
    q = q / (np.linalg.norm(q) + 1e-6)
    return a + u * x + q * h, t


def skeleton(p):
    rad = np.pi / 180
    hip = v(p['hip'][0], p['hip'][1], 0)
    ln, yw, hy = p['lean'] * rad, p['yaw'] * rad, p['hyaw'] * rad
    up = v(np.sin(ln), np.cos(ln), 0)
    neck = hip + up * TORSO
    side = v(-np.sin(yw), 0, np.cos(yw))                 # towards the near shoulder
    hside = v(-np.sin(hy), 0, np.cos(hy))
    s = dict(hip=hip, neck=neck, up=up, side=side, hside=hside, front=v(np.cos(yw), 0, np.sin(yw)))
    s['sn'], s['sf'] = neck + side * 9.5 - up * 2, neck - side * 9.5 - up * 2
    s['jn'], s['jf'] = hip + hside * 5 - up * 1, hip - hside * 5 - up * 1
    for q, z in (('n', 1), ('f', -1)):
        s['e' + q], s['h' + q] = joint(s['s' + q], neck + p['h' + q], UPPER, LOWER, v(-0.5, -1, 0.5 * z))
        foot = v(p['f' + q][0], p['f' + q][1], 5 * z)
        s['k' + q], s['a' + q] = joint(s['j' + q], foot, THIGH, SHIN, v(1, 0.25, 0.25 * z))
        pt = p['p' + q] * rad
        s['t' + q] = s['a' + q] + v(np.cos(pt), np.sin(pt), 0.12 * z) * 11 + v(np.sin(pt), -np.cos(pt), 0) * 2
        s['l' + q] = s['a' + q] - v(np.cos(pt), np.sin(pt), 0) * 3 + v(np.sin(pt), -np.cos(pt), 0) * 1.5
    ha = ln * 0.5 + p['head'] * rad
    s['hup'] = v(np.sin(ha), np.cos(ha), 0)
    s['hfw'] = v(np.cos(ha), -np.sin(ha), 0)
    s['head'] = neck + up * 5 + s['hup'] * 9.5
    if p['rot']:
        r = -p['rot'] * rad
        c, sn = np.cos(r), np.sin(r)
        m = np.array([[c, -sn, 0], [sn, c, 0], [0, 0, 1]])
        for k in s:
            s[k] = m @ s[k] if k in ('up', 'side', 'hside', 'front', 'hup', 'hfw') else hip + m @ (s[k] - hip)
    s['tail'] = p['tail']
    return s


class Canvas:
    def __init__(self, x0, y0, x1, y1):
        self.x0, self.y1 = x0, y1
        self.w, self.h = int((x1 - x0) * SS), int((y1 - y0) * SS)
        xs = x0 + (np.arange(self.w) + 0.5) / SS
        ys = y1 - (np.arange(self.h) + 0.5) / SS
        self.X, self.Y = np.meshgrid(xs, ys)
        self.z = np.full((self.h, self.w), -1e9)
        self.n = np.zeros((self.h, self.w, 3))
        self.m = np.zeros((self.h, self.w), int)
        self.add = np.zeros((self.h, self.w))

    def cap(self, a, b, ra, rb, mat, soft=0.0, fold=0.0, dark=0.0, part=None, phase=0.0, lift=0.0):
        """A capsule from A to B; SOFT: how far it melts into what is there of the same material."""
        dx, dy = b[0] - a[0], b[1] - a[1]
        l2 = dx * dx + dy * dy + 1e-6
        px, py = self.X - a[0], self.Y - a[1]
        t = np.clip((px * dx + py * dy) / l2, 0, 1)
        r = ra + (rb - ra) * t
        cx, cy = px - dx * t, py - dy * t
        d2 = cx * cx + cy * cy
        hit = d2 < r * r
        nz = np.sqrt(np.maximum(1 - d2 / (r * r), 0))
        z = a[2] + (b[2] - a[2]) * t + r * nz + lift
        nx, ny = cx / r, cy / r
        along = t * np.sqrt(l2)
        across = (px * dy - py * dx) / np.sqrt(l2)
        if part is not None:
            hit &= part(along, across, t, z)
        add = np.full_like(z, -dark)
        if fold:
            w = np.sin(along * 0.62 + 1.6 * np.sin(across * 0.33 + phase) + phase * 2.1)
            add -= fold * np.maximum(w, 0) ** 2 * (0.35 + 0.65 * np.abs(2 * t - 1))
        nn = np.stack([nx, ny, nz], -1)
        if soft:
            same = hit & (self.m == mat) & (np.abs(z - self.z) < soft)
            k = np.clip(0.5 + 0.5 * (z - self.z) / soft, 0, 1)
            k = np.where(same, k * k * (3 - 2 * k), 0)
            mix = self.n * (1 - k[..., None]) + nn * k[..., None]
            zz = np.maximum(z, self.z) + soft * 0.25 * (4 * k * (1 - k))
            self.n = np.where(same[..., None], mix, self.n)
            self.add = np.where(same, self.add * (1 - k) + add * k, self.add)
            self.z = np.where(same, zz, self.z)
            hit &= ~same
        new = hit & (z > self.z)
        self.z = np.where(new, z, self.z)
        self.n = np.where(new[..., None], nn, self.n)
        self.m = np.where(new, mat, self.m)
        self.add = np.where(new, add, self.add)


def draw(p, box=(-80, -6, 80, 150)):
    """→ the pose as indices (rows from the top), 0 where nothing is."""
    s = skeleton(p)
    c = Canvas(*box)
    G, B, S, H = 1, 2, 3, 4
    # the legs: skin first (the ankle and the foot), then the trousers
    for q, z in (('f', 0), ('n', 0)):
        dk = 0.17 if q == 'f' else 0
        a, k, j = s['a' + q], s['k' + q], s['j' + q]
        c.cap(k + (a - k) * 0.6, a, 5.0, 3.9, S, dark=dk)
        c.cap(s['l' + q], s['t' + q], 3.6, 2.7, S, soft=3, dark=dk)
        c.cap(j, k, 10.0, 8.2, G, soft=6, fold=0.20, dark=dk, phase=1.0 if q == 'n' else 2.7)
        c.cap(k, k + (a - k) * 0.72, 8.0, 8.6, G, soft=6, fold=0.24, dark=dk, phase=2.2 if q == 'n' else 0.4)
    hip, neck, up, side = s['hip'], s['neck'], s['up'], s['side']
    # the far arm
    def arm(q, dk):
        sh, e, h = s['s' + q], s['e' + q], s['h' + q]
        c.cap(e, h, 4.2, 3.2, S, dark=dk)
        c.cap(sh, e, 7.4, 6.6, G, soft=5, fold=0.20, dark=dk, phase=0.7 if q == 'n' else 1.9)
        c.cap(e, e + (h - e) * 0.52, 6.4, 7.4, G, soft=5, fold=0.20, dark=dk, phase=1.3)
        d = (h - e) / (np.linalg.norm(h - e) + 1e-6)
        c.cap(h, h + d * 3.2, 4.4, 4.2, S, soft=2, dark=dk)
        c.cap(h + d * 5 - s['up'] * 1.2, h + d * 5 + s['up'] * 1.6, 2.6, 2.5, S, soft=2, dark=dk + 0.04)
    arm('f', 0.17)
    # the jacket: its skirt, the body, the shoulders
    hs = s['hside']
    c.cap(hip + up * 4, hip - up * 9, 11.0, 13.4, G, soft=2, fold=0.22, phase=0.3, lift=2.5)
    c.cap(hip + up * 2, neck - up * 6, 11.2, 12.6, G, soft=7, fold=0.20, phase=1.1)
    c.cap(s['sf'] - up * 3, s['sn'] - up * 3, 8.4, 8.8, G, soft=8, dark=0)
    f = s['front']
    # the neck, the chest where the jacket is open, its edges
    c.cap(neck - up * 2, neck + up * 6, 4.6, 4.4, S, dark=0.12)
    v0, v1 = neck + f * 7.5 + up * 1, neck + f * 9.5 - up * 13
    c.cap(v0, v1, 5.0, 0.8, S, dark=0.06, lift=5)
    c.cap(neck + side * 6 + f * 3 + up * 1.5, v1 + f * 0.5, 1.7, 1.5, G, dark=-0.1, lift=9)
    c.cap(neck - side * 6 + f * 3 + up * 1.5, v1 + f * 0.5, 1.7, 1.5, G, dark=-0.1, lift=8)
    c.cap(v1, hip + f * 9.5 + up * 3, 1.0, 1.0, G, dark=0.28, lift=5)
    # the belt, its knot and its ends
    c.cap(hip - hs * 2 + up * 2.6, hip + hs * 2 + up * 2.6, 13.0, 13.0, B, lift=7,
          part=lambda al, ac, t, z: np.abs((c.X - hip[0]) * up[0] + (c.Y - hip[1]) * up[1] - 2.6) < 2.3)
    kn = hip + s['front'] * 11 + up * 2.4 + v(0, 0, 6)
    sw = p['tail']
    down = v(np.sin(sw * np.pi / 180), -np.cos(sw * np.pi / 180), 0)
    c.cap(kn, kn + down * 12 + v(2.5, 0, 0), 2.0, 1.9, B, lift=6, dark=0.05)
    c.cap(kn, kn + down * 13.5 - v(3, 0, 0), 2.0, 1.9, B, lift=7)
    c.cap(kn, kn, 2.9, 2.9, B, lift=8)
    # the head
    hd, hu, hf = s['head'], s['hup'], s['hfw']
    turned = f * 0.45 + hf * 0.75
    turned = turned / np.linalg.norm(turned)
    c.cap(hd - hu * 3.2 + hf * 1.6, hd + hu * 2.4, 6.9, 8.6, S, soft=3)
    c.cap(hd + hf * 7.0 - hu * 1.2, hd + hf * 8.6 - hu * 2.2, 1.7, 1.8, S, soft=2, dark=-0.05)   # the nose
    c.cap(hd + hf * 4 - hu * 6.6, hd + hf * 5.2 - hu * 6.2, 3.0, 2.7, S, soft=3)                 # the chin
    c.cap(hd - hf * 1.4 - hu * 1.0 + v(0, 0, 7.5), hd - hf * 1.8 - hu * 2.6 + v(0, 0, 7.5), 1.9, 1.5, S, dark=0.16)
    def hair(al, ac, t, z):
        X, Y = c.X - hd[0], c.Y - hd[1]
        fw = X * hf[0] + Y * hf[1]
        ht = X * hu[0] + Y * hu[1]
        return (ht > 3.4 - 0.12 * fw) | ((fw < -2.2) & (ht > -5.0 - fw * 0.1))
    c.cap(hd - hu * 1.5 - hf * 1.4, hd + hu * 3.2 - hf * 0.6, 8.6, 9.0, H, lift=2.5, part=hair, fold=0.25, phase=0.5)
    # the band round the head, its two tails
    c.cap(hd - hf * 0.2 + hu * 3.0, hd + hf * 0.2 + hu * 3.0, 9.3, 9.3, B, lift=3.5,
          part=lambda al, ac, t, z: np.abs((c.X - hd[0]) * hu[0] + (c.Y - hd[1]) * hu[1] - 3.4 + 0.12 * ((c.X - hd[0]) * hf[0] + (c.Y - hd[1]) * hf[1])) < 1.7)
    bk = hd - hf * 9 + hu * 3.6
    wag = np.sin(sw * 0.05) * 4
    c.cap(bk, bk - hf * 10 - hu * (3 + wag * 0.5) , 1.6, 1.9, B, dark=0.05)
    c.cap(bk, bk - hf * 8 - hu * (8 - wag * 0.5), 1.6, 1.8, B, dark=0.12)
    # the eye and the brow, the mouth
    for off, zz in ((5.6, 0),):
        e = hd + hf * off - hu * 0.2 + v(0, 0, 9)
        c.cap(e - hu * 0.9, e + hu * 0.6, 0.95, 0.95, H, dark=0.6, lift=4)
        c.cap(e - hf * 2.0 + hu * 2.0, e + hf * 1.6 + hu * 1.5, 0.75, 0.75, H, dark=0.35, lift=4)
    c.cap(hd + hf * 4.4 - hu * 5.0 + v(0, 0, 9), hd + hf * 6.6 - hu * 4.9 + v(0, 0, 9), 0.6, 0.6, S, dark=0.45, lift=4)
    arm('n', 0.0)
    return shade(c)


LIGHT = v(0.42, 0.72, 0.55)
LIGHT /= np.linalg.norm(LIGHT)
RIM = v(-0.86, 0.30, 0.10)


def shade(c):
    n = c.n / (np.linalg.norm(c.n, axis=-1, keepdims=True) + 1e-6)
    d = n @ LIGHT
    lit = 0.30 + 0.72 * np.clip(d, 0, 1) + 0.10 * np.clip(d, -1, 0)
    lit = lit + 0.30 * np.clip(n @ RIM - 0.45, 0, 1) + c.add
    on = c.m > 0
    # where something nearer stands beside it: a shadow, and a line close by
    z = np.where(on, c.z, -60)
    near = np.zeros_like(z)
    for k, amount in ((1, 0.30), (3, 0.16), (6, 0.10)):
        up = np.max([np.roll(z, s, ax) for ax in (0, 1) for s in (k, -k)], 0) - z
        near += np.clip((up - 2.5) / 6, 0, 1) * amount
    lit -= np.where(on, near, 0)
    # made smaller: the material most of a pixel has, its mean light
    h, w = c.m.shape[0] // SS, c.m.shape[1] // SS
    m = c.m[:h * SS, :w * SS].reshape(h, SS, w, SS).transpose(0, 2, 1, 3).reshape(h, w, -1)
    l = lit[:h * SS, :w * SS].reshape(h, SS, w, SS).transpose(0, 2, 1, 3).reshape(h, w, -1)
    counts = np.stack([(m == k).sum(-1) for k in range(5)], -1)
    solid = counts[..., 1:].sum(-1)
    best = counts[..., 1:].argmax(-1) + 1
    mean = (l * (m == best[..., None])).sum(-1) / np.maximum((m == best[..., None]).sum(-1), 1)
    out = np.zeros((h, w), np.uint8)
    for k, (first, num) in ((1, GI), (2, BELT), (3, SKIN), (4, HAIR)):
        level = np.clip(np.round(mean * (num - 1)), 0, num - 1).astype(int) + first
        out = np.where((best == k) & (solid * 2 >= SS * SS), level, out)
    # a dark line round it all
    o = out > 0
    edge = np.zeros_like(o)
    for ax, sft in ((0, 1), (0, -1), (1, 1), (1, -1)):
        edge |= np.roll(o, sft, ax)
    out = np.where(edge & ~o, LINE, out)
    return out.astype(np.uint8)
