"""Builds a level file from simple shapes: one mesh for all that stays, and each house twice, closed and cut open.
Here lengths are metres and y counts to the NORTH, as Blender does."""
import math, random
import bpy  # brings mathutils along
from mathutils import Vector as V, Matrix
import level as L
import shapes
from shapes import Mesh, ico

THICK = .30
FRONT, BACK_WALL, INNER = 1.0, 2.3, 1.35    # how high the walls of an open house are: towards the camera, away from it, inside
OUT = 15                                    # how far roads run on past the edge of the level

rng = random.Random(7)
P = lambda p: V((p[0] / 100, -p[1] / 100, 0))


def build(level):
    global rng
    rng = random.Random(level['name']); rest = Mesh('rest'); ground(rest, level)
    for l in level.get('lines', []): line(rest, l)
    for t in level.get('things', []): thing(rest, t)
    trucks(rest, level); loads(rest, level)
    houses = {}
    for h in level.get('houses', []):
        rng = random.Random(level['name'] + h['id']); r = rng.random()
        closed, opened = Mesh('closed ' + h['id']), Mesh('open ' + h['id']); close(closed, h, r); open_up(opened, h, r)
        houses[h['id']] = closed, opened
    return rest, houses


def flat(m, pts, z, mat, r=None): m.add([(x, y, z) for x, y in pts], [tuple(range(len(pts)))], mat, r)


# Ground

def ground(m, level):
    flat(m, [(-150, -150), (200, -150), (200, 100), (-150, 100)], -.04, 'paper', .5); w, h = L.size(level)
    def on(p):    # what runs off the level runs on outside it
        x, y = p; return (x - 100 * OUT * (x <= 0) + 100 * OUT * (x >= w - 5), y - 100 * OUT * (y <= 0) + 100 * OUT * (y >= h - 5))
    for i, g in enumerate(level.get('ground', [])):
        kind, pts = g['kind'], g['points']; z = -.035 + i * .003; around = [P(on(p)) for p in pts]; xy = [(p.x, p.y) for p in around]
        if kind in ('grass', 'road', 'path', 'yard', 'field', 'water', 'bridge', 'ford'):
            # Roads of one kind have the same number, so no line is drawn where they meet.
            flat(m, xy, z, {'grass': 'paper', 'bridge': 'wood', 'ford': 'water'}.get(kind, kind), L.GROUND and .11 + .07 * sorted(L.GROUND).index('water' if kind == 'ford' else kind))
        x0, x1, y0, y1 = min(p[0] for p in pts), max(p[0] for p in pts), min(p[1] for p in pts), max(p[1] for p in pts)
        spots = lambda dx, dy: [(x, y) for i in range(int((x1 - x0) / dx) + 1) for j in range(int((y1 - y0) / dy) + 1) for x, y in [(x0 + dx * (i + .5), y0 + dy * (j + .5))] if L.inside((x, y), pts)]
        if kind == 'field':
            for x, y in spots(160, 85):
                q = P((x, y)); m.box((q.x, q.y, z + .004), (1.62, .10, .004), 'furrow', r=.3)
        if kind == 'ford':    # shallow: flat stones to walk on, close together
            xs, ys = [p[0] for p in pts], [p[1] for p in pts]
            for i in range(int((max(xs) - min(xs)) / 75) + 1):
                for j in range(int((max(ys) - min(ys)) / 85) + 1):
                    x, y = min(xs) + 40 + 75 * i + rng.uniform(-14, 14), min(ys) + 42 + 85 * j + 38 * (i % 2) + rng.uniform(-14, 14)
                    if L.inside((x, y), pts) and rng.random() < .8: q = P((x, y)); m.box((q.x, q.y, z + .04), (rng.uniform(.38, .56), rng.uniform(.34, .48), .10), 'bank', jitter=.07)
        if kind == 'water':
            dry = [q['points'] for q in level['ground'][i + 1:] if q['kind'] != 'water']; wet = lambda x, y: L.inside((x, y), pts) and not any(L.inside((x, y), q) for q in dry)
            for x, y in spots(230, 170):
                x, y, long = x + rng.uniform(-90, 90), y + rng.uniform(-60, 60), rng.uniform(60, 200)
                if all(wet(x + long * f, y) for f in (-.6, 0, .6)): q = P((x, y)); m.box((q.x, q.y, z + .004), (long / 100, .07, .004), 'ripple', r=.3)
            for a, b in zip(pts, pts[1:] + pts[:1]):
                if (a[0] == b[0] and a[0] in (0, w)) or (a[1] == b[1] and a[1] in (0, h)): continue
                for a, b in shore(on(a), on(b), [q['points'] for q in level['ground'][i + 1:] if q['kind'] in ('bridge', 'ford')]): m.beam(P(a), P(b), .45, .16, 'bank')
        if kind == 'rails':    # the first two points are its north side, from west to east
            a, b = ((P(p) + P(q)) / 2 + V((0, 0, z)) for p, q in ((on(pts[0]), on(pts[3])), (on(pts[1]), on(pts[2])))); way = (b - a).normalized(); side = V((-way.y, way.x, 0)); n = round((b - a).length / .75)
            flat(m, xy, z, 'path', .95)
            under = [L.corners(h) for h in level.get('houses', []) if h.get('wagon')]    # there you see the floor when it opens
            for k in range(n):
                c = a.lerp(b, (k + .5) / n)
                if not any(L.inside((c.x * 100, -c.y * 100), q) for q in under): m.beam(c - side * .95, c + side * .95, .24, .10, 'wood', r=rng.random())
            for s in (-.55, .55):
                for p, q in shore(*((100 * (c + side * s).x, -100 * (c + side * s).y) for c in (a, b)), under): m.beam(P(p) + V((0, 0, .1)), P(q) + V((0, 0, .1)), .09, .12, 'stone', r=.4)
        if kind == 'platform':    # planks, with an edge
            flat(m, xy, z, 'floor', .96); n = round((x1 - x0) / 60)
            for k in range(1, n): m.box(((x0 + (x1 - x0) * k / n) / 100, -(y0 + y1) / 200, z + .004), (.05, (y1 - y0) / 100, .004), 'plank', r=.3)
            for a, b in zip(pts, pts[1:] + pts[:1]): m.beam(P(a) + V((0, 0, .08)), P(b) + V((0, 0, .08)), .16, .16, 'wood', r=.5)
        if kind == 'bridge':
            for a, b in zip(pts, pts[1:] + pts[:1]):
                if math.dist(a, b) > 1.2 * min(x1 - x0, y1 - y0): m.beam(P(a) + V((0, 0, .5)), P(b) + V((0, 0, .5)), .25, 1.0, 'stone')
            across = x1 - x0 >= y1 - y0; n = round((x1 - x0 if across else y1 - y0) / 45)    # planks across the way you walk
            for k in range(1, n):
                q = P((x0 + (x1 - x0) * k / n, (y0 + y1) / 2) if across else ((x0 + x1) / 2, y0 + (y1 - y0) * k / n))
                m.box((q.x, q.y, z + .004), (.05, (y1 - y0) / 100, .004) if across else ((x1 - x0) / 100, .05, .004), 'plank', r=.3)
        if kind == 'crops':
            for x, y in spots(128, 112): q = P((x, y)); m.box((q.x, q.y, .42), (1.12, .74, .84 + rng.uniform(-.08, .08)), 'corn', r=rng.random())
        if kind == 'bushes':
            for x, y in spots(75, 65): q = P((x + rng.uniform(-20, 20), y + rng.uniform(-20, 20))); s = rng.uniform(.38, .58); ball(m, (q.x, q.y, s * .55), s, rng.random())
    # Tufts of grass where nothing else is.
    for _ in range(level['cols'] * level['rows'] // 11):
        x, y = rng.uniform(100, w - 100), rng.uniform(100, h - 100)
        if any(L.inside((x, y), g['points']) for g in level.get('ground', [])) or any(q['x'] - 80 < x < q['x'] + q['w'] + 80 and q['y'] - 80 < y < q['y'] + q['d'] + 80 for q in level.get('houses', [])): continue
        q = P((x, y))
        for k in range(3): m.beam(q + V((.16 * k, 0, 0)), q + V((.16 * k + .05, 0, .38 - .05 * k)), .07, .04, 'ink')


def shore(a, b, over):
    """The pieces of a bank that no bridge or ford covers, or of a rail outside the wagons on it."""
    n = max(1, round(math.dist(a, b) / 10)); at = [(a[0] + (b[0] - a[0]) * k / n, a[1] + (b[1] - a[1]) * k / n) for k in range(n + 1)]; start = None
    for k, p in enumerate(at):
        free = not any(L.inside(p, q) for q in over)
        if free and start is None: start = p
        if start and (not free or k == n):
            if at[k - (not free)] != start: yield start, at[k - (not free)]
            start = None


def ball(m, c, s, r):
    vs, fs = ico(3); m.add([V((v.x, v.y, v.z * .95)) * s * (1 + .035 * math.sin(7 * v.x + 5 * v.y + c[0])) + V(c) for v in vs], fs, 'leaf', r)


# Lines and things

def line(m, l):
    kind = l['kind']; r = rng.random()
    for a, b in L.line_pieces(l):
        a, b = P(a), P(b); long = (b - a).length; along = (b - a) / long; turn = Matrix.Rotation(math.atan2(along.y, along.x), 3, 'Z')
        def bar(z0, z1, thick, mat, more=0, r=None): c = (a + b) / 2; m.box((c.x, c.y, (z0 + z1) / 2), (long + more, thick, z1 - z0), mat, turn, r=r)
        if kind == 'low_wall': bar(0, 1.1, .42, 'stone', .42, r)
        elif kind == 'wall': bar(0, 2.3, .40, 'wall', .40, r); bar(2.3, 2.42, .56, 'stone', .56, r)
        elif kind == 'stack':    # bricks laid to dry, higher than a man, under boards
            n = max(1, round(long / .8))
            for k in range(6):
                for i in range(n + k % 2):
                    f, g = max(0, i - .5 * (k % 2)) / n, min(n, i + 1 - .5 * (k % 2)) / n; p = a.lerp(b, (f + g) / 2)
                    m.box((p.x, p.y, .15 + k * .30), (long * (g - f), .62, .30), 'brick', turn, r=rng.random())
            for s in (-1, 1): side = along.cross(V((0, 0, 1))) * .27 * s; c = (a + b) / 2 + side; m.box((c.x, c.y, 1.94), (long + .3, .62, .07), 'wood', turn @ Matrix.Rotation(-.35 * -s, 3, 'X'), r=r)
        elif kind == 'hedge':
            n = max(1, round(long / .62)); q = rng.random()
            for i in range(n + 1): p = a.lerp(b, i / n); s = rng.uniform(.50, .62); ball(m, (p.x, p.y, .62), s, q + rng.uniform(-.004, .004))
        elif kind == 'fence':
            n = max(1, round(long / 1.5))
            for i in range(n + 1): p = a.lerp(b, i / n); m.box((p.x, p.y, .55), (.16, .16, 1.15), 'wood')
            for z in (.45, .88): m.beam(a + V((0, 0, z)), b + V((0, 0, z)), .07, .13, 'wood')
        elif kind == 'sandbags':
            n = max(2, round(long / .66))
            for k in range(3):
                for i in range(n - k % 2): p = a + along * (long / n) * (i + .5 + .5 * (k % 2)); m.box((p.x, p.y, .19 + k * .34), (.62, .46, .33), 'bank', turn, jitter=.05)
        elif kind == 'wire':
            n = max(1, round(long / 1.6)); side = along.cross(V((0, 0, 1)))
            for i in range(n + 1):
                p = a.lerp(b, i / n)
                for s in (-1, 1): m.beam(p + side * .32 * s, p - side * .32 * s + V((0, 0, .95)), .07, .07, 'ink')
            turns = round(long / .42); last = None
            for i in range(turns * 7 + 1):
                f = i / (turns * 7); g = 2 * math.pi * i / 7; p = a.lerp(b, f) + side * .36 * math.cos(g) + V((0, 0, .5 + .36 * math.sin(g)))
                if last: m.beam(last, p, .035, .035, 'ink', r=.5)
                last = p


def wheels(m, x0, x1, y, out):
    for x in (x0 + .45, x1 - .45):
        for s in (-1, 1): c = V((x, y + s * out, .36)); m.loft([(c - V((0, .05 * s, 0)), V((1, 0, 0)), V((0, 0, 1)), .36, .36), (c + V((0, .05 * s, 0)), V((1, 0, 0)), V((0, 0, 1)), .36, .36)], 'ink', 14)


def trucks(m, level):
    """Wagons that stand next to each other in a row are one open truck, with what the first one says on it."""
    all_ = sorted((t for t in level.get('things', []) if t['kind'] == 'wagon'), key=lambda t: (t['y'], t['x'])); rows = []
    for t in all_:
        if rows and rows[-1][-1]['y'] == t['y'] and t['x'] - rows[-1][-1]['x'] <= 160: rows[-1].append(t)
        else: rows.append([t])
    for row in rows:
        x0, x1, y = row[0]['x'] / 100 - .72, row[-1]['x'] / 100 + .72, -row[0]['y'] / 100; c, w = (x0 + x1) / 2, x1 - x0; load = row[0].get('load')
        wheels(m, x0, x1, y, .62); m.box((c, y, .62), (w, 1.5, .22), 'wood', r=.35); m.box((c, y, .80), (w - .1, 1.6, .10), 'dark')
        for s in (-1, 1):
            m.box((c, y + s * .84, 1.08), (w, .09, .62), 'wood', r=.6); m.box((c + s * (w / 2 - .04), y, 1.08), (.09, 1.7, .62), 'wood', r=.7); m.box((c + s * (w / 2 + .14), y, .62), (.26, .24, .20), 'ink')
            for k in range(2 * len(row) + 1): m.box((x0 + .05 + (w - .1) * k / (2 * len(row)), y + s * .90, 1.08), (.09, .06, .66), 'ink')
        for k in range(2 * len(row)):
            x = x0 + w * (k + .5) / (2 * len(row))
            if load == 'shells':
                m.box((x, y + .36, 1.24), (.60, .62, .60), 'wood', jitter=.03); m.box((x + .02, y + .34, 1.70), (.56, .56, .30), 'wood', jitter=.03)
                for j in range(3): m.lathe((x - .2 + .2 * j, y - .42 + .12 * (j % 2), .85), [(.10, 0), (.10, .62), (.03, .92)], 'stone', 7)
            elif load: crate(m, x, y + (.3 if k % 2 else -.28), .74, .85, rng.uniform(-.2, .2)); crate(m, x, y + (-.42 if k % 2 else .42), .5, .85, rng.uniform(-.3, .3))
        if not load:
            tarp = [V((q, y + u, v)) for q in (x0 + .05, x1 - .05) for u, v in ((-.86, 1.36), (-.45, 1.72), (.45, 1.76), (.86, 1.36))]
            m.add(tarp, [(0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (0, 1, 2, 3), (7, 6, 5, 4)], 'canvas', .4)


def loads(m, level):
    """What holds up a load that can fall, and stays when it has. The load itself, before and after, is drawn by the game: game/view/mission/load_ink.gd. Draws no random numbers from the others, so a load changes nothing else in the picture."""
    was = shapes.rng.getstate()
    for t in level.get('things', []):
        if t['kind'] not in ('logs', 'hoist') or not t.get('hits'): continue
        p = P((t['x'], t['y'])); up = V((0, 0, 1)); way = P(L.centre(*t['hits'][0])) - p; far = way.length; way = way / far; side = up.cross(way)
        if t['kind'] == 'logs':    # a slope of two beams, and two stakes that hold what lies on it
            for s in (-1, 1):
                q = p + side * .52 * s; m.beam(q - way * .62 + up * .42, q + way * .66 + up * .08, .16, .16, 'wood', r=.35); m.box(q - way * .55 + up * .2, (.18, .18, .4), 'wood', r=.5)
                m.tube(q - way * .74, q - way * .80 + up * 1.25, .075, .065, 'wood', 6, r=.2)
        else:    # a mast with a jib, stays, and the winch at its foot
            top = p + up * 4.6; end = p + way * far + up * 4.25; m.tube(p, top, .15, .11, 'wood', 8, r=.35); m.beam(p + up * 3.0, end, .15, .18, 'wood', r=.45); m.beam(top, end, .04, .04, 'ink', r=.5)
            for q in (p - way * 1.05 + side * .75, p - way * 1.05 - side * .75): m.beam(top - up * .1, q, .035, .035, 'ink', r=.5); m.box(q + up * .08, (.16, .16, .2), 'wood', r=.6)
            for s in (-1, 1): m.beam(p + way * .1 * s - side * .3 + up * .03, p + way * .1 * s - side * .3 + up * .85, .10, .10, 'wood', r=.4)
            c = p - side * .34 + up * .78; m.tube(c - way * .34, c + way * .34, .16, .16, 'wood', 9, r=.7); m.tube(c - way * .12, c + way * .16, .20, .20, 'white', 9, r=.4); m.tube(c + way * .34, c + way * .46, .30, .30, 'ink', 10)
            m.beam(c + way * .50, c + way * .50 - side * .05 + up * .34, .06, .06, 'ink'); m.beam(c + up * .15, p + up * 3.0 - side * .1, .03, .03, 'ink', r=.5); m.lathe(end - up * .12, [(.13, -.12), (.13, .08)], 'ink', 8)
    shapes.rng.setstate(was)


def crate(m, x, y, s, z=0, yaw=.0): m.box((x, y, z + s / 2), (s, s, s), 'wood', Matrix.Rotation(yaw, 3, 'Z'))


def thing(m, t):
    p = P((t['x'], t['y'])); x, y = p.x, p.y; kind = t['kind']
    if kind == 'crates': crate(m, x - .03, y + .05, .86, yaw=.1); crate(m, x - .08, y + .08, .55, .86, .5); crate(m, x + .32, y - .42, .46, yaw=.35)
    elif kind == 'bricks':    # a pile, ready to go
        for k, (nx, ny) in enumerate(((3, 2), (3, 2), (2, 2))):
            for i in range(nx):
                for j in range(ny): m.box((x + (i - (nx - 1) / 2) * .44 + .05 * (k % 2), y + (j - (ny - 1) / 2) * .46, .17 + k * .34), (.44, .46, .34), 'brick', r=rng.random())
    elif kind == 'tree':
        s = rng.uniform(1.25, 1.75); h = s * 1.25 + .6; m.tube((x, y, 0), (x, y, h), .17, .14, 'wood', 6); q = rng.random()
        for dx, dy, dz, f in ((0, 0, .1, .92), (-.42, .1, -.1, .62), (.40, -.18, -.28, .62), (.12, .3, .32, .6)): ball(m, (x + dx * s, y + dy * s, h + dz * s), s * f, q + dx * .001)
    elif kind == 'well':
        m.lathe(p, [(.78, 0), (.78, 1.0), (.56, 1.0), (.56, .5)], 'stone', 8); m.lathe(p + V((0, 0, .8)), [(.57, 0), (.57, .02)], 'dark', 8)
        for s in (-1, 1): m.box((x + s * .68, y, 1.25), (.12, .12, 2.5), 'wood')
        for s in (-1, 1):
            a = [(x - 1.05, y + s * .8, 2.2), (x + 1.05, y + s * .8, 2.2), (x + 1.05, y, 2.8), (x - 1.05, y, 2.8)]
            m.add([(u, v, w + .1) for u, v, w in a] + a, [(0, 1, 2, 3) if s < 0 else (3, 2, 1, 0), (4, 5, 1, 0), (5, 6, 2, 1)], 'roof', .77)
    elif kind == 'rock':
        for dx, dy, w, h, q in ((0, 0, 1.3, .85, .3), (.62, -.45, .62, .42, 1.1), (-.55, -.4, .5, .3, .7)): m.box((x + dx, y + dy, h / 2), (w, w * .8, h), 'stone', Matrix.Rotation(q, 3, 'Z'), jitter=.09, taper=.62)
    elif kind == 'cart':
        m.box((x, y, .82), (2.0, 1.15, .12), 'wood')
        for s in (-1, 1): m.box((x, y + s * .55, 1.06), (2.0, .07, .40), 'wood')
        for s in (-1, 1): m.beam((x + .9, y + s * .3, .80), (x + 2.0, y + s * .3, .22), .09, .09, 'wood')
        for s in (-1, 1): m.loft([(V((x - .1, y + s * .62, .6)), V((1, 0, 0)), V((0, 0, 1)), .6, .6), (V((x - .1, y + s * .74, .6)), V((1, 0, 0)), V((0, 0, 1)), .6, .6)], 'ink', 14)
        for dx, w in ((-.5, .8), (.35, .7)): m.box((x + dx, y, 1.12), (w, .85, .5), 'canvas', jitter=.05)
    elif kind == 'barrel':
        for dx, dy, h in ((-.18, .2, 1.05), (.32, -.22, 1.0)): m.lathe((x + dx, y + dy, 0), [(.30, 0), (.36, .3), (.36, h - .3), (.30, h)], 'wood', 9)
    elif kind == 'table':
        m.box((x, y, .80), (1.25, .80, .10), 'wood')
        for dx in (-.52, .52):
            for dy in (-.3, .3): m.box((x + dx, y + dy, .38), (.10, .10, .76), 'wood')
        m.box((x + .2, y + .05, .93), (.34, .26, .16), 'white'); m.box((x - .3, y - .1, .90), (.16, .16, .12), 'ink')
    elif kind == 'bench': m.box((x, y, .45), (1.5, .42, .10), 'wood'); [m.box((x + dx, y, .2), (.10, .36, .4), 'wood') for dx in (-.6, .6)]
    elif kind == 'bell':    # the rope that comes down from the tower, with its end in a coil
        m.tube((x, y, .10), (x, y, 3.6), .045, .045, 'white', 6, r=.3); m.lathe((x, y, 0), [(.07, .95), (.11, 1.05), (.11, 1.45), (.07, 1.55)], 'red', 7, r=.4)
        for q in range(9): m.beam((x + .24 * math.cos(q * .7), y + .24 * math.sin(q * .7), .07), (x + .24 * math.cos(q * .7 + .7), y + .24 * math.sin(q * .7 + .7), .07), .08, .08, 'white', r=.5)
    elif kind == 'lamp': m.tube(p, p + V((0, 0, 3.7)), .11, .09, 'ink', 6); m.loft([(p + V((0, 0, z)), V((1, 0, 0)), V((0, 1, 0)), q, q) for q, z in ((.16, 3.6), (.40, 3.95), (.40, 4.05), (.12, 4.35))], 'lamp', 6)
    elif kind == 'telephone':    # a pole with four wires, and the box they call from on its south side
        m.tube(p, p + V((0, 0, 4.7)), .13, .10, 'wood', 7); m.box((x, y, 4.25), (1.7, .12, .14), 'wood', r=.3); m.box((x, y, 3.85), (1.1, .12, .12), 'wood', r=.4)
        for dx, z in ((-.75, 4.32), (-.40, 4.32), (.40, 4.32), (.75, 4.32), (-.45, 3.91), (.45, 3.91)): m.tube((x + dx, y, z), (x + dx, y, z + .20), .07, .05, 'white', 6)
        m.box((x, y - .30, 1.42), (.72, .42, .92), 'ink', r=.4); m.box((x, y - .53, 1.40), (.54, .05, .70), 'white', r=.3); m.box((x, y - .34, 1.95), (.92, .62, .10), 'roof', r=.6)
        m.tube((x - .14, y - .60, 1.20), (x - .14, y - .60, 1.62), .06, .06, 'ink', 6); m.box((x + .12, y - .58, 1.48), (.20, .05, .20), 'ink', r=.2)
        m.beam((x - .06, y, 4.1), (x - 1.4, y + 1.0, 0), .035, .035, 'ink', r=.5)
    elif kind == 'sign': m.tube(p, p + V((0, 0, 2.1)), .07, .06, 'ink', 6); m.box((x + .35, y - .06, 1.85), (1.15, .08, .34), 'wood'); m.box((x - .25, y - .06, 1.45), (.95, .08, .30), 'wood')
    elif kind == 'wheel':    # of a mill, against an east wall
        c = p + V((.62, 0, 1.15)); n = 12; at = lambda i, q, dx: c + V((dx, q * math.cos(math.tau * i / n), q * math.sin(math.tau * i / n)))
        for i in range(n):
            for dx in (-.42, .42):
                m.beam(at(i, 1.72, dx), at(i + 1, 1.72, dx), .10, .24, 'wood', up=(1, 0, 0), r=.4)
                if i % 2 == 0: m.beam(at(i, .1, dx), at(i, 1.62, dx), .10, .12, 'wood', up=(1, 0, 0), r=.6)
            m.beam(at(i, 1.66, -.4), at(i, 1.66, .4), .07, .44, 'wood', up=at(i, 1, 0) - c, r=.75)
        m.tube(c - V((.7, 0, 0)), c + V((.62, 0, 0)), .16, .16, 'ink', 8)
    elif kind == 'gun':    # it points where 'turn' says: 0 east, 90 south
        turn = Matrix.Rotation(-math.radians(t.get('turn', 180)), 3, 'Z'); g = Matrix.Rotation(-math.radians(9), 3, 'Y'); at = lambda x, y, z: p + turn @ V((x, y, z)); axis = turn @ V((0, 1, 0))
        for s in (-1, 1):
            a = at(-.05, s * .74, .62); m.loft([(a - axis * .07, turn @ V((1, 0, 0)), V((0, 0, 1)), .62, .62), (a + axis * .07, turn @ V((1, 0, 0)), V((0, 0, 1)), .62, .62)], 'ink', 14)
            for q in range(3): m.box(at(-.05, s * .83, .62), (.92, .05, .10), 'wood', turn @ Matrix.Rotation(math.pi * q / 3, 3, 'Y'), r=.5)
            m.beam(at(-.1, s * .28, .62), at(-2.15, s * .50, .12), .16, .18, 'canvas', r=.3)    # the two legs behind it
        m.box(at(.22, 0, 1.02), (.09, 1.95, 1.05), 'canvas', turn @ Matrix.Rotation(-.16, 3, 'Y'), r=.62)
        m.box(at(-.25, 0, .98), (1.1, .34, .30), 'canvas', turn @ g, r=.3); m.tube(at(.1, 0, 1.06), at(2.45, 0, 1.43), .12, .085, 'canvas', 8, r=.45); m.tube(at(2.40, 0, 1.422), at(2.66, 0, 1.463), .15, .15, 'ink', 8)
    elif kind == 'tower':    # for the water of the engines
        for dx in (-.75, .75):
            for dy in (-.75, .75): m.beam((x + dx, y + dy, 0), (x + dx * .8, y + dy * .8, 3.1), .16, .16, 'wood', r=.5)
        for s in (-1, 1): m.beam((x - .72, y + s * .7, .5), (x + .66, y + s * .64, 2.7), .09, .09, 'wood', r=.3); m.beam((x + s * .7, y - .72, .5), (x + s * .64, y + .66, 2.7), .09, .09, 'wood', r=.3)
        m.lathe((x, y, 0), [(1.25, 3.1), (1.25, 5.0)], 'wood', 14, r=.7); [m.lathe((x, y, 0), [(1.29, q), (1.29, q + .10)], 'ink', 14) for q in (3.3, 4.6)]
        m.lathe((x, y, 0), [(1.42, 5.0), (.08, 5.8)], 'roof2', 14, r=.4); m.tube((x + .4, y - 1.1, 3.3), (x + .6, y - 2.0, 2.4), .11, .09, 'ink', 8)
    elif kind == 'ferry':    # a flat boat along the bank, on the water
        m.box((x, y, .16), (2.5, 5.6, .42), 'wood', r=.2)
        for k in range(1, 9): m.box((x, y - 2.8 + 5.6 * k / 9, .375), (2.4, .05, .01), 'plank', r=.3)
        for s in (-1, 1):
            m.box((x, y + s * 2.95, .36), (2.3, .5, .10), 'wood', Matrix.Rotation(s * .25, 3, 'X'), r=.6)
        for q in range(4): m.box((x + 1.15, y - 2.4 + 1.6 * q, .85), (.12, .12, .95), 'wood', r=.5)
        m.beam((x + 1.15, y - 2.5, 1.25), (x + 1.15, y + 2.5, 1.25), .08, .10, 'wood', r=.5)
    elif kind == 'shells':    # boxes with shells beside a gun
        m.box((x - .2, y + .1, .22), (.95, .55, .44), 'wood', Matrix.Rotation(.15, 3, 'Z')); m.box((x - .15, y + .15, .62), (.9, .5, .36), 'wood', Matrix.Rotation(-.1, 3, 'Z'))
        for k in range(3): m.lathe((x + .42 + .2 * (k % 2), y - .35 + .24 * k, 0), [(.09, 0), (.09, .45), (.03, .68)], 'stone', 7)


# Houses

def close(m, h, r):
    if h.get('wagon'): return covered_wagon(m, h, r)
    x0, y1 = h['x'] / 100, -h['y'] / 100; w, d = h['w'] / 100, h['d'] / 100; x1, y0 = x0 + w, y1 - d; church = h.get('church'); wall = 'brick' if h.get('kiln') else 'wall'; roof = 'roof2' if h.get('roof') == 'slate' else 'roof'
    high = 4.8 if church else 3.2; along = h.get('ridge', 'x') == 'x'; rise = min(3.6, max(2.0, (d if along else w) * (.52 if church else .42))); o = .5
    # Walls up to the ridge, then two slabs of roof that stick out.
    if along:
        ym = (y0 + y1) / 2; m.add([(x0, y0, 0), (x1, y0, 0), (x1, y1, 0), (x0, y1, 0), (x0, y0, high), (x1, y0, high), (x1, y1, high), (x0, y1, high), (x0, ym, high + rise), (x1, ym, high + rise)], [(0, 1, 5, 4), (1, 2, 6, 9, 5), (2, 3, 7, 6), (3, 0, 4, 8, 7)], wall, r)
        k = rise / (d / 2); lo = high - o * k
        for s, ye in ((-1, y0 - o), (1, y1 + o)):
            a = [(x0 - o, ye, lo), (x1 + o, ye, lo), (x1 + o, ym, high + rise), (x0 - o, ym, high + rise)]; m.add([(x, y, z + .16) for x, y, z in a] + a, [(0, 1, 2, 3) if s < 0 else (3, 2, 1, 0), (4, 5, 1, 0), (5, 6, 2, 1), (7, 4, 0, 3), (7, 6, 5, 4)], roof, r)
        stack = (x0 + w * .68, ym - 1.0, high + rise - k)
    else:
        xm = (x0 + x1) / 2; m.add([(x0, y0, 0), (x1, y0, 0), (x1, y1, 0), (x0, y1, 0), (x0, y0, high), (x1, y0, high), (x1, y1, high), (x0, y1, high), (xm, y0, high + rise), (xm, y1, high + rise)], [(0, 1, 5, 8, 4), (1, 2, 6, 5), (2, 3, 7, 9, 6), (3, 0, 4, 7)], wall, r)
        k = rise / (w / 2); lo = high - o * k
        for s, xe in ((-1, x0 - o), (1, x1 + o)):
            a = [(xe, y0 - o, lo), (xe, y1 + o, lo), (xm, y1 + o, high + rise), (xm, y0 - o, high + rise)]; m.add([(x, y, z + .16) for x, y, z in a] + a, [(3, 2, 1, 0) if s < 0 else (0, 1, 2, 3), (4, 7, 3, 0), (0, 1, 5, 4)], roof, r)
        stack = (xm + 1.0, y0 + d * .68, high + rise - k)
    if h.get('kiln'):    # a tall chimney, behind the ridge
        x, y, top = x0 + w * .62, y1 - d * .30, high + rise + 4.2; m.tube((x, y, 0), (x, y, top), .95, .58, 'brick', 8, r=.3); m.tube((x, y, top - .5), (x, y, top), .76, .76, 'brick', 8, r=.7); m.tube((x, y, top), (x, y, top + .03), .45, .45, 'dark', 8)
    if h.get('chimney'): m.box((stack[0], stack[1], stack[2] + .55), (.95, .8, 1.5), 'white')
    if church:
        c = ((x0 + x1) / 2, y0 + 1.6) if along is False else (x0 + 1.6, (y0 + y1) / 2); top = high + rise
        m.box((c[0], c[1], top + .3), (2.0, 2.0, 2.8), 'wall'); m.box((c[0], c[1] - 1.0, top + .85), (.7, .08, 1.0), 'window'); m.box((c[0] + 1.0, c[1], top + .85), (.08, .7, 1.0), 'window'); q = 1.35; z = top + 1.7
        m.add([(c[0] - q, c[1] - q, z), (c[0] + q, c[1] - q, z), (c[0] + q, c[1] + q, z), (c[0] - q, c[1] + q, z), (c[0], c[1], z + 2.3)], [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4), (3, 2, 1, 0)], 'roof', .4)
    for v in h.get('windows', []):
        x, y, side = spot(h, v)
        if church: panel(m, x, y, 2.7, .95, 2.5, side, 'lit' if v.get('lit') else 'window')
        else:
            panel(m, x, y, 1.85, .95, 1.15, side, 'lit' if v.get('lit') else 'window'); q = V(side) * .10
            m.box((x + q.x, y + q.y, 1.18), (1.25, .26, .14) if side[0] == 0 else (.26, 1.25, .14), 'white')
    for v in h.get('doors', []):
        x, y, side = spot(h, v); q = V(side) * .3; panel(m, x, y, 1.1, 1.2, 2.2, side, 'door'); m.box((x + q.x, y + q.y, .08), (1.6, .6, .16) if side[0] == 0 else (.6, 1.6, .16), 'stone')


def covered_wagon(m, h, r):
    """A house on wheels, along the rails from west to east."""
    x0, y1 = h['x'] / 100, -h['y'] / 100; w, d = h['w'] / 100, h['d'] / 100; x1, y0 = x0 + w, y1 - d; x, y = x0 + w / 2, y0 + d / 2; low, high = .55, 2.45
    m.box((x, y, .40), (w - .3, d - .9, .5), 'dark'); wheels(m, x0 + .3, x1 - .3, y, d / 2 - .22); m.box((x, y, (low + high) / 2), (w, d, high - low), 'wood', r=r)
    for s in (-1, 1): m.box((x + s * (w / 2 + .16), y, .66), (.32, .3, .22), 'ink')
    for s in (-1, 1):
        for k in range(9): m.box((x0 + .05 + (w - .1) * k / 8, y + s * (d / 2 + .02), (low + high) / 2), (.10, .06, high - low), 'wood', r=.2)
    roof = [V((q, y + u, v)) for q in (x0 - .15, x1 + .15) for u, v in ((-d / 2 - .15, high - .06), (-d / 2 - .15, high + .04), (-d * .28, high + .36), (d * .28, high + .36), (d / 2 + .15, high + .04), (d / 2 + .15, high - .06))]
    m.add(roof, [(6 + i, 6 + i + 1, i + 1, i) for i in range(5)][::-1] + [(0, 1, 2, 3, 4, 5), (11, 10, 9, 8, 7, 6), (0, 5, 11, 6)], 'roof2', r)
    for v in h.get('windows', []): a, b, side = spot(h, v); panel(m, a, b, 1.95, .8, .42, side, 'window')
    for v in h.get('doors', []): a, b, side = spot(h, v); q = V(side) * .4; panel(m, a, b, 1.45, 1.3, 1.75, side, 'door'); m.box((a + q.x, b + q.y, .2), (1.0, .35, .10), 'wood', r=.5)


def spot(h, o):
    """The middle of a door or window, and which way is out."""
    a, b = L.sides(h)[o['side']]; long = math.dist(a, b); f = o['at'] / long; p = P((a[0] + (b[0] - a[0]) * f, a[1] + (b[1] - a[1]) * f))
    return p.x, p.y, {'n': (0, 1, 0), 's': (0, -1, 0), 'e': (1, 0, 0), 'w': (-1, 0, 0)}[o['side']]


def panel(m, x, y, z, w, h, side, mat): m.box((x + side[0] * .02, y + side[1] * .02, z), (w, .10, h) if side[0] == 0 else (.10, w, h), mat)


def open_up(m, h, r):
    walls = 'wood' if h.get('wagon') else 'brick' if h.get('kiln') else 'wall'
    x0, y1 = h['x'] / 100, -h['y'] / 100; w, d = h['w'] / 100, h['d'] / 100; x1, y0 = x0 + w, y1 - d
    flat(m, [(x0, y0), (x1, y0), (x1, y1), (x0, y1)], .03, 'floor', .5); n = round(d / .8)
    for i in range(1, n): m.box(((x0 + x1) / 2, y0 + d * i / n, .034), (w, .05, .006), 'plank', r=.3)
    def bar(a, b, z0, z1, thick, mat=walls, q=r):
        c = (a + b) / 2; v = b - a; m.box((c.x, c.y, (z0 + z1) / 2), (abs(v.x) + thick * (abs(v.x) < .01), abs(v.y) + thick * (abs(v.y) < .01), z1 - z0), mat, r=q)
    for side, (a, b) in L.sides(h).items():
        high = FRONT if side in 'se' else BACK_WALL; into = {'n': V((0, -1, 0)), 's': V((0, 1, 0)), 'e': V((-1, 0, 0)), 'w': V((1, 0, 0))}[side] * (THICK / 2); along = (P(b) - P(a)).normalized()
        holes = [(o['at'], L.WINDOW) for o in h.get('windows', []) if o['side'] == side]; doors = [(o['at'], L.DOOR) for o in h.get('doors', []) if o['side'] == side]
        for p, q in L.openings(a, b, holes + doors): bar(P(p) + into, P(q) + into, 0, high, THICK)
        for at, wide in holes:
            c = P(a) + along * (at / 100) + into; half = along * (wide / 200); sill = .62 if side in 'se' else .95
            bar(c - half, c + half, 0, sill, THICK); bar(c - half, c + half, sill, sill + .10, THICK + .12, 'white', .2)
            if side in 'nw': bar(c - half, c + half, sill + .10, high - .22, .08, 'window', .2); bar(c - half, c + half, high - .22, high, THICK)
        for at, wide in doors:
            # The door stands open, into the room.
            c = P(a) + along * (at / 100); hinge = c - along * .56 + into * 2; m.box(hinge + into.normalized() * .5 + V((0, 0, min(high, 2.1) / 2)), (.09, 1.0, min(high, 2.1)) if side in 'ns' else (1.0, .09, min(high, 2.1)), 'door', r=.3)
            s = c + into; m.box((s.x, s.y, .03), (1.2, THICK, .05) if side in 'ns' else (THICK, 1.2, .05), 'wood', r=.3); s = c - into * 2; m.box((s.x, s.y, .08), (1.6, .6, .16) if side in 'ns' else (.6, 1.6, .16), 'stone', r=.3)
    for wall in h.get('inner', []):
        a, b = sorted((tuple(wall['from']), tuple(wall['to'])))
        for p, q in L.openings(a, b, [(at, L.DOOR) for at in wall.get('doors', [])]): bar(P(p), P(q), 0, INNER, .22)
    for t in h.get('things', []): thing(m, t)
