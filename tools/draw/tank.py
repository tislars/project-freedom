"""A tank of theirs, made up: no country ever built it, and it carries no signs. It looks to the north, with its middle at 0, 0, as long and wide as the seven hexes it takes.
Poses have the names of those of a soldier: it stands, drives (walk), fires its machine gun (shoot) and is a burning wreck (fallen)."""
import math, random
import bpy  # brings mathutils along
from mathutils import Vector as V, Matrix
from shapes import Mesh

X, Y, Z = V((1, 0, 0)), V((0, 1, 0)), V((0, 0, 1))
CLEATS = .52                                                            # from one to the next
TANK = {'stand': [{}], 'walk': [dict(roll=0), dict(roll=.5)], 'shoot': [dict(flash=True)], 'fallen': [dict(wreck=k) for k in range(2)]}      # the wreck has two pictures of its fire
TRACK = [(-2.38, .50), (-2.02, .04), (1.86, .04), (2.42, .58), (2.40, .90), (2.12, 1.08), (-2.06, 1.08), (-2.40, .84)]


def prism(m, side, x0, x1, mat, r=None):
    """A shape seen from the side, y and z and against the clock seen from the east, as wide as from x0 to x1."""
    n = len(side); m.add([(x, y, z) for x in (x0, x1) for y, z in side], [tuple(range(n - 1, -1, -1)), tuple(range(n, 2 * n))] + [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)], mat, r)


def along(points, far):
    """The spot so far along a closed line, and which way it goes there."""
    for a, b in zip(points, points[1:] + points[:1]):
        a, b = V(a), V(b); d = (b - a).length
        if far < d: return a.lerp(b, far / d), (b - a) / d
        far -= d
    return along(points, 0)


def tank(pose):
    m = Mesh('tank'); wreck = 'wreck' in pose; hull, top = ('dark', 'roof2') if wreck else ('red_dark', 'red'); long = sum((V(b) - V(a)).length for a, b in zip(TRACK, TRACK[1:] + TRACK[:1])); links = round(long / CLEATS)
    for s in (-1, 1):
        x0, x1 = sorted((s * .92, s * 1.44)); prism(m, TRACK, x0, x1, 'ink', .4)
        for k in range(links):
            (y, z), (dy, dz) = along(TRACK, (k + pose.get('roll', 0)) * long / links); m.beam((x0 - .01, y, z), (x1 + .01, y, z), .06, .09, 'bank' if not wreck else 'dark', up=(0, dy, dz), r=.7)
        for k, y in enumerate((-1.72, -1.02, -.32, .38, 1.08, 1.78)): m.loft([(V((s * 1.43, y, .40 + .10 * (k == 5))), Y, Z, .27, .27), (V((s * 1.50, y, .40 + .10 * (k == 5))), Y, Z, .24, .24)], hull if not wreck else 'ink', 10)
        prism(m, [(-2.30, 1.10), (2.20, 1.10), (2.52, .98), (2.54, 1.03), (2.22, 1.17), (-2.30, 1.17)], x0 - .02, x1 + .04, top if not wreck else 'dark', .3)
        if not wreck: m.box((s * 1.18, -1.35, 1.32), (.42, .95, .28), hull, taper=.94); m.box((s * 1.18, .60, 1.27), (.36, .60, .18), 'wood', taper=.94)
    prism(m, [(-2.20, .45), (2.05, .45), (2.40, .74), (1.62, 1.22), (.98, 1.58), (-1.62, 1.58), (-2.28, 1.24)], -.93, .93, hull, .5)
    for k in range(5): m.box((0, -1.52 + .17 * k, 1.60), (1.25, .07, .05), 'ink')
    for s in (-1, 1): m.tube((s * .62, -2.36, 1.02), (s * .62, -1.86, 1.42), .10, .10, 'ink', 8)
    m.box((-.48, 1.36, 1.43), (.46, .10, .13), 'ink', Matrix.Rotation(-.9, 3, 'X'))      # where the driver looks out
    m.ball((.48, 1.56, 1.30), .17, top); m.tube((.48, 1.60, 1.30), (.48, 2.20, 1.32), .045, .04, 'ink', 6)
    # the turret
    part = Mesh('turret'); ring = lambda z, w, d, y=0: (V((0, y, z)), X, Y, w, d)
    part.loft([ring(0, .92, 1.02), ring(.10, .98, 1.08), ring(.52, .84, .92, -.04), ring(.62, .66, .74, -.06)], top, 10)
    part.box((0, .98, .32), (.74, .34, .42), hull, taper=.9); part.tube((0, 1.06, .33), (0, 2.42, .36), .085, .07, 'ink', 8); part.tube((0, 2.34, .36), (0, 2.60, .36), .11, .11, 'ink', 8)
    part.tube((.27, 1.10, .32), (.27, 1.50, .33), .04, .04, 'ink', 6)
    if not wreck:
        part.lathe((-.34, -.26, .60), [(.34, 0), (.32, .20), (.24, .25)], hull, 10); part.box((0, -1.05, .30), (1.0, .34, .34), hull, taper=.92)
        part.tube((.55, -.62, .45), (.60, -.72, 1.75), .018, .010, 'ink', 4)
    else: part.lathe((-.34, -.26, .60), [(.34, 0), (.32, .12)], 'ink', 10); part.box((-.78, -.40, .68), (.58, .58, .06), 'dark', Matrix.Rotation(.9, 3, 'Y'))
    turn = Matrix.Translation(V((.16, -.05, 1.52)) if wreck else V((0, .08, 1.58))) @ (Matrix.Rotation(-.42, 4, 'Z') @ Matrix.Rotation(-.13, 4, 'X') @ Matrix.Rotation(.10, 4, 'Y') if wreck else Matrix())
    m.add([turn @ V(p) for p in part.v], [], top); o = len(m.v) - len(part.v); m.f += [[i + o for i in f] for f in part.f]; m.m += part.m; m.r += part.r
    if pose.get('flash'):
        for t in (V((.27, 1.58, 1.91)), V((.48, 2.24, 1.32))):
            for k in range(6): a = math.pi * k / 3; e = X * math.cos(a) + Z * math.sin(a); m.add([t, t + e * .11 + Y * .10 + X * .03, t + e * .26 + Y * .22, t + e * .11 + Y * .10 - X * .03], [(0, 1, 2, 3), (3, 2, 1, 0)], 'flash', .5)
            m.add([t - X * .06, t + X * .06, t + Y * .62, t + Z * .08], [(0, 1, 2), (0, 2, 3), (1, 3, 2), (2, 1, 0)], 'flash', .5)
    if wreck: burn(m, random.Random(pose['wreck']))
    return m


def burn(m, rng):
    """Flames out of the hatch and the engine, under rags of smoke that the wind takes to the east."""
    for x, y, z, big in ((-.2, -.25, 2.10, 1.5), (.25, -1.35, 1.58, 1.2), (-.55, -1.15, 1.58, .9)):
        for mat, wide, far in (('flash', 1.0, 1.0), ('red', .45, .55)):
            for k in range(5):
                a = 2 * math.pi * k / 5 + rng.random(); p = V((x + math.cos(a) * .20 * big * wide, y + math.sin(a) * .20 * big * wide - (.16 if mat == 'red' else 0), z)); tip = p + V((rng.uniform(-.10, .24), rng.uniform(-.12, .12), rng.uniform(.55, 1.15))) * big * far
                m.loft([(p, X, Y, .17 * big * wide, .17 * big * wide), (p.lerp(tip, .45) + X * rng.uniform(-.06, .06), X, Y, .13 * big * wide, .13 * big * wide), (tip, X, Y, .012, .012)], mat, 5)
    for k in range(6): m.ball((-.1 + .20 * k + rng.uniform(-.1, .1), -.35 - .08 * k, 3.1 + .34 * k), .24 + .05 * k + rng.uniform(-.04, .04), 'dark', 1, .8, .10)
