"""Three Moons: the moves. Each is a list of key poses with the pictures between them.

A key is (pose, pictures to get there, frames each picture stays). A move also says how far
it carries the fighter, and what it hits with: which picture, where, how high, what it gives.
"""
from fighter import GUARD, pose, between, v

G = GUARD
WIDE = pose(hip=(0, 47), ff=(21, 4), fn=(-20, 4))


def frames(keys):
    """→ [(pose, ticks)] of the keys, the way to each eased."""
    out, last = [], keys[0][0]
    out.append((last, keys[0][2]))
    for p, n, ticks in keys[1:]:
        for i in range(1, n + 1):
            t = i / n
            t = 1 - (1 - t) ** 1.7                        # quick at first, then it settles
            out.append((between(last, p, t), ticks))
        last = p
    return out


def walk():
    import math
    out = []
    for i in range(10):
        a = 2 * math.pi * i / 10
        def foot(b):
            return v(17 * math.cos(b), 4 + max(0.0, math.sin(-b)) * 9), max(0.0, math.sin(-b)) * -24
        f, pf = foot(a)
        n, pn = foot(a + math.pi)
        out.append((pose(hip=(0, 50 + 1.6 * abs(math.sin(a))), ff=tuple(f), fn=tuple(n), pf=pf, pn=pn,
                         hf=(24 - 2 * math.cos(a), -6, -3), hn=(12 + 2 * math.cos(a), -13, 9), tail=-14 + 8 * math.sin(a)), 4))
    return out


CROUCH = pose(hip=(-1, 27), lean=16, ff=(17, 4), fn=(-15, 4), pn=-30, hf=(21, -3, -3), hn=(12, -10, 9))
TUCK = pose(hip=(0, 50), lean=20, ff=(10, 32), fn=(-3, 26), pf=-20, pn=-45, hf=(20, 4, -6), hn=(-12, 2, 14), tail=35)
CHAMBER = pose(hip=(-1, 52), lean=-6, hyaw=45, hf=(18, -8, -4), hn=(6, -18, 10), fn=(10, 40), ff=(-1, 4), pn=10, tail=-15)
LYING = pose(hip=(-26, 9), rot=-88, lean=2, hf=(-14, -16, -12), hn=(-16, -14, 16), ff=(-22, -44), fn=(-28, -45), pf=20, pn=10, tail=80, head=8)
SIT = pose(hip=(-14, 11), lean=-24, hf=(-22, -26, -10), hn=(-24, -25, 14), ff=(30, 5), fn=(20, 5), pf=40, pn=30, head=20, tail=50)
KNEEL = pose(hip=(-8, 27), lean=52, hf=(-4, -26, -3), hn=(0, -25, 9), ff=(9, 4), fn=(-30, 5), pn=-70, head=30, tail=40)
FACE = pose(hip=(-6, 9), rot=84, lean=4, hf=(14, 18, -12), hn=(10, 22, 14), ff=(-8, -44), fn=(-14, -43), pf=-70, pn=-70, head=-10, tail=-70)

# name: (keys, loops)
MOVES = {
    'stand': [(G, 0, 9), (pose(hip=(0, 48.6), hf=(25, -6, -3), hn=(13, -14, 9), tail=4), 2, 9), (pose(tail=-4), 2, 9)],
    'walk': walk(),
    'duck': [(pose(hip=(0, 42), lean=11), 0, 2), (CROUCH, 2, 3)],
    'jump': [(CROUCH, 0, 4), (pose(hip=(0, 53), ff=(8, 1), fn=(-8, -1), pf=-50, pn=-55, hf=(12, 14, -6), hn=(2, 12, 12), tail=-30), 2, 4), (TUCK, 3, 5),
             (pose(hip=(0, 52), ff=(12, 4), fn=(-10, 3), pf=-20, pn=-30, tail=40, hf=(24, 4, -6), hn=(-4, 0, 14)), 3, 5), (CROUCH, 1, 4), (G, 2, 3)],
    'punch': [(pose(hip=(1, 48), yaw=60, hn=(-8, -14, 12), hf=(27, 0, -4)), 0, 3),
              (pose(hip=(13, 45), lean=13, yaw=-34, hyaw=-12, hn=(43, 5, 2), hf=(-2, -20, -9), ff=(31, 4), fn=(-25, 4), pn=-28, tail=-30), 3, 2),
              (pose(hip=(14, 45), lean=14, yaw=-36, hyaw=-12, hn=(43, 5, 2), hf=(-2, -20, -9), ff=(31, 4), fn=(-25, 4), pn=-28, tail=10), 1, 7), (G, 3, 3)],
    'low': [(pose(hip=(0, 34), lean=14, yaw=60, hn=(-8, -14, 12)), 0, 3),
            (pose(hip=(10, 27), lean=26, yaw=-30, hyaw=-10, hn=(43, -3, 2), hf=(-3, -19, -9), ff=(29, 4), fn=(-24, 5), pn=-50, tail=-30), 3, 2),
            (pose(hip=(11, 27), lean=27, yaw=-32, hyaw=-10, hn=(43, -3, 2), hf=(-3, -19, -9), ff=(29, 4), fn=(-24, 5), pn=-50, tail=10), 1, 7), (CROUCH, 2, 3), (G, 2, 3)],
    'kick': [(CHAMBER, 0, 4), (pose(hip=(2, 53), lean=-20, yaw=52, hyaw=55, hf=(15, -14, -4), hn=(-9, -20, 10), fn=(58, 58), ff=(0, 4), pn=72, tail=-30), 3, 2),
             (pose(hip=(3, 53), lean=-21, yaw=52, hyaw=55, hf=(15, -14, -4), hn=(-9, -20, 10), fn=(59, 58), ff=(0, 4), pn=74, tail=20), 1, 8), (CHAMBER, 2, 3), (G, 2, 3)],
    'high': [(CHAMBER, 0, 4), (pose(hip=(4, 54), lean=-42, yaw=62, hyaw=70, hf=(6, -18, -4), hn=(-12, -20, 10), fn=(50, 90), ff=(0, 4), pn=100, tail=-40, head=26), 4, 2),
             (pose(hip=(5, 54), lean=-43, yaw=62, hyaw=70, hf=(6, -18, -4), hn=(-12, -20, 10), fn=(51, 91), ff=(0, 4), pn=102, tail=25, head=26), 1, 8), (CHAMBER, 3, 3), (G, 2, 3)],
    'sweep': [(CROUCH, 0, 3), (pose(hip=(-7, 23), lean=-12, yaw=60, hyaw=60, hf=(10, -16, -5), hn=(-24, -26, 12), fn=(46, 7), ff=(-9, 4), pf=-20, pn=40, tail=-40, head=10), 3, 2),
              (pose(hip=(-6, 23), lean=-13, yaw=60, hyaw=60, hf=(10, -16, -5), hn=(-24, -26, 12), fn=(48, 6), ff=(-9, 4), pf=-20, pn=42, tail=20, head=10), 1, 8), (CROUCH, 2, 3), (G, 2, 3)],
    'fly': [(CROUCH, 0, 4), (TUCK, 3, 3), (pose(hip=(4, 52), lean=-4, yaw=50, hyaw=55, hf=(20, -4, -4), hn=(-14, -8, 12), fn=(58, 48), ff=(4, 30), pf=-30, pn=70, tail=-45), 3, 2),
            (pose(hip=(5, 52), lean=-6, yaw=50, hyaw=55, hf=(20, -4, -4), hn=(-14, -8, 12), fn=(59, 48), ff=(4, 30), pf=-30, pn=72, tail=-20), 1, 16), (TUCK, 2, 3), (CROUCH, 1, 4), (G, 2, 3)],
    'split': [(CROUCH, 0, 4), (TUCK, 3, 3), (pose(hip=(0, 54), lean=8, yaw=75, hyaw=80, hf=(27, 8, -4), hn=(-26, 8, 8), fn=(-52, 52), ff=(52, 52), pf=55, pn=125, tail=0), 3, 2),
              (pose(hip=(0, 54), lean=8, yaw=75, hyaw=80, hf=(27, 9, -4), hn=(-26, 9, 8), fn=(-53, 53), ff=(53, 53), pf=58, pn=122, tail=20), 1, 14), (TUCK, 2, 3), (CROUCH, 1, 4), (G, 2, 3)],
    'back': [(pose(hip=(1, 51), lean=22, fn=(2, 34), pn=-50, hf=(20, -8, -4), hn=(8, -14, 10), ff=(4, 4)), 0, 4),
             (pose(hip=(6, 53), lean=62, yaw=30, hyaw=30, fn=(-50, 62), ff=(5, 4), pn=-140, hf=(17, -10, -4), hn=(6, -20, 10), head=-34, tail=-30), 3, 2),
             (pose(hip=(6, 53), lean=63, yaw=30, hyaw=30, fn=(-51, 62), ff=(5, 4), pn=-142, hf=(17, -10, -4), hn=(6, -20, 10), head=-34, tail=20), 1, 8),
             (pose(hip=(1, 51), lean=22, fn=(2, 34), pn=-50, hf=(20, -8, -4), hn=(8, -14, 10), ff=(4, 4)), 2, 3), (G, 2, 3)],
    'flip': [(CROUCH, 0, 4), (pose(hip=(0, 54), rot=-60, lean=-8, ff=(6, 6), fn=(0, 8), hf=(4, 30, -6), hn=(0, 30, 12), pf=-40, pn=-40, tail=-60), 2, 3)] +
            [(pose(hip=(0, 54), rot=-60 - 60 * i, lean=30, ff=(12, 32), fn=(8, 30), pf=-10, pn=-10, hf=(14, -24, -6), hn=(12, -26, 12), tail=-60 - 60 * i, head=20), 2, 3) for i in range(1, 4)] +
            [(pose(hip=(0, 54), rot=-330, lean=10, ff=(12, 10), fn=(-4, 8), pf=-10, pn=-20, hf=(22, 6, -6), hn=(-10, 4, 12), tail=-330), 2, 3),
             (pose(CROUCH, rot=-360, tail=-360), 1, 5), (pose(rot=-360, tail=-360), 2, 3)],
    'block': [(pose(hf=(20, 6, 0), hn=(12, -4, 9)), 0, 2), (pose(hip=(-4, 47), lean=-4, yaw=20, hf=(15, 17, 2), hn=(15, 3, 9), ff=(16, 4), fn=(-21, 4)), 2, 3)],
    'fall': [(pose(hip=(-3, 50), lean=-22, head=-30, hf=(10, 12, -8), hn=(2, 8, 14), tail=50), 0, 3),
             (pose(hip=(-14, 44), rot=-34, lean=-12, head=-24, hf=(14, 12, -10), hn=(6, 14, 16), ff=(-6, 4), fn=(-18, -2), pf=20, pn=0, tail=70), 3, 3),
             (LYING, 4, 3), (pose(LYING, hip=(-28, 12)), 1, 3), (LYING, 1, 24), (SIT, 3, 4), (CROUCH, 3, 4), (G, 3, 3)],
    'fold': [(pose(hip=(-8, 48), lean=44, hf=(2, -24, -3), hn=(4, -23, 9), head=20, tail=60, ff=(12, 4)), 0, 4), (KNEEL, 4, 3),
             (pose(KNEEL, lean=56), 2, 8), (FACE, 4, 3), (FACE, 1, 22), (KNEEL, 3, 4), (CROUCH, 3, 4), (G, 2, 3)],
    'trip': [(pose(hip=(-2, 44), lean=-14, ff=(28, 14), fn=(20, 10), pf=30, pn=20, hf=(16, 14, -8), hn=(-8, 12, 14), tail=60), 0, 3), (SIT, 4, 3), (pose(SIT, hip=(-14, 14)), 1, 3), (SIT, 1, 24), (CROUCH, 3, 4), (G, 3, 3)],
    'bow': [(pose(hip=(0, 53), lean=2, yaw=25, hf=(4, -30, -6), hn=(3, -31, 10), ff=(2, 4), fn=(-3, 4)), 0, 10),
            (pose(hip=(-3, 53), lean=48, yaw=20, hf=(-4, -32, -6), hn=(-5, -32, 10), ff=(2, 4), fn=(-3, 4), head=20, tail=6), 5, 4),
            (pose(hip=(-3, 53), lean=49, yaw=20, hf=(-4, -32, -6), hn=(-5, -32, 10), ff=(2, 4), fn=(-3, 4), head=20), 1, 20),
            (pose(hip=(0, 53), lean=2, yaw=25, hf=(4, -30, -6), hn=(3, -31, 10), ff=(2, 4), fn=(-3, 4)), 4, 4), (G, 2, 4)],
    'win': [(G, 0, 6), (pose(hip=(0, 53), lean=-6, yaw=60, hf=(8, 33, -6), hn=(-6, -26, 14), ff=(9, 4), fn=(-9, 4), head=-14, tail=-20), 5, 4),
            (pose(hip=(0, 52), lean=-7, yaw=60, hf=(9, 34, -6), hn=(-6, -26, 14), ff=(9, 4), fn=(-9, 4), head=-16, tail=20), 3, 8)],
}
MOVES = {k: (m if k == 'walk' else frames(m)) for k, m in MOVES.items()}
