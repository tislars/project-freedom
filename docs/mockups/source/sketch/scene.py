"""The village of Lars's field sketch, rebuilt in simple 3D shapes, saved as plain measurements per pixel.
python scene.py <out.npz> [scale] ; draw.py turns them into ink."""
import sys, math, os
import numpy as np, bpy
from mathutils import Vector as V, Matrix
from shapes import Mesh, rng
from soldier import soldier, walk

OUT = sys.argv[1]; SCALE = float(sys.argv[2]) if len(sys.argv) > 2 else 1.0; WALK = os.environ.get('WALK')
YAW, PITCH = math.radians(-35), math.radians(50); SUN = V((-.62, -.30, .80)).normalized()
CLASSES = ['none', 'paper', 'road', 'water', 'wall', 'roof', 'roof2', 'wood', 'stone', 'leaf', 'corn', 'floor', 'dark', 'canvas', 'blue', 'blue_dark', 'red', 'red_dark', 'white', 'ink', 'bank', 'door', 'window', 'flash', 'lamp']
ROUND = ('leaf', 'lamp', 'flash', 'blue', 'blue_dark', 'red', 'red_dark', 'white', 'ink')

def W(px, py):
    """From a place in the sketch (1920 x 1200) to the ground."""
    r, u = (px - 960) / 40, (600 - py) / 40 / math.sin(PITCH); c, s = math.cos(-YAW), math.sin(-YAW)
    return V((c * r - s * u, s * r + c * u, 0))

m = Mesh('scene')
def box(x0, y0, x1, y1, z0, z1, mat): m.box(((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), (x1 - x0, y1 - y0, z1 - z0), mat)
def flat(pts, z, mat): m.add([(x, y, z) for x, y in pts], [tuple(range(len(pts)))], mat, .5)
SOLID = []

def opening(x, y, z, w, h, side, mat='window'):
    if side == 's': m.box((x, y - .02, z), (w, .10, h), mat)
    else: m.box((x + .02, y, z), (.10, w, h), mat)
def window(x, y, z, side):
    opening(x, y, z, .95, 1.15, side)
    m.box((x, y - .10, z - .68) if side == 's' else (x + .10, y, z - .68), (1.25, .26, .14) if side == 's' else (.26, 1.25, .14), 'white')

def house(p, w, d, h=3.3, rise=3.0, ridge='x', roof='roof', wins=(.17, .82), door=.5, chimney=True):
    x0, y0 = p.x, p.y; x1, y1 = x0 + w, y0 + d; SOLID.append((x0, y0, x1, y1)); r = rng.random()
    o = .5
    if ridge == 'x':
        ym = (y0 + y1) / 2; m.add([(x0, y0, 0), (x1, y0, 0), (x1, y1, 0), (x0, y1, 0), (x0, y0, h), (x1, y0, h), (x1, y1, h), (x0, y1, h), (x0, ym, h + rise), (x1, ym, h + rise)], [(0, 1, 5, 4), (1, 2, 6, 9, 5), (2, 3, 7, 6), (3, 0, 4, 8, 7)], 'wall')
        k = rise / (d / 2); lo = h - o * k
        for s, ye in ((-1, y0 - o), (1, y1 + o)):
            a = [(x0 - o, ye, lo), (x1 + o, ye, lo), (x1 + o, ym, h + rise), (x0 - o, ym, h + rise)]; m.add([(x, y, z + .16) for x, y, z in a] + a, [(0, 1, 2, 3) if s < 0 else (3, 2, 1, 0), (4, 5, 1, 0), (5, 6, 2, 1), (7, 4, 0, 3), (7, 6, 5, 4)], roof, r)
        top = lambda f: ((x0 + w * f), ym - 1.0, h + rise - 1.0 * k)
    else:
        xm = (x0 + x1) / 2; m.add([(x0, y0, 0), (x1, y0, 0), (x1, y1, 0), (x0, y1, 0), (x0, y0, h), (x1, y0, h), (x1, y1, h), (x0, y1, h), (xm, y0, h + rise), (xm, y1, h + rise)], [(0, 1, 5, 8, 4), (1, 2, 6, 5), (2, 3, 7, 9, 6), (3, 0, 4, 7)], 'wall')
        k = rise / (w / 2); lo = h - o * k
        for s, xe in ((-1, x0 - o), (1, x1 + o)):
            a = [(xe, y0 - o, lo), (xe, y1 + o, lo), (xm, y1 + o, h + rise), (xm, y0 - o, h + rise)]; m.add([(x, y, z + .16) for x, y, z in a] + a, [(3, 2, 1, 0) if s < 0 else (0, 1, 2, 3), (4, 7, 3, 0), (0, 1, 5, 4)], roof, r)
        top = lambda f: (xm + 1.0, y0 + d * f, h + rise - 1.0 * k)
    if ridge == 'x':
        for f in wins: window(x0 + w * f, y0, 1.95, 's')
        if door: opening(x0 + w * door, y0, 1.1, 1.25, 2.2, 's', 'door'); m.box((x0 + w * door, y0 - .3, .08), (1.7, .6, .16), 'stone')
        window(x1, y0 + d * .30, 1.95, 'e'); window(x1, y0 + d * .72, 1.95, 'e')
    else:
        window(x0 + w * .3, y0, 1.95, 's'); 
        for f in (.2, .5, .8): window(x1, y0 + d * f, 1.95, 'e')
    if chimney: c = top(.68); m.box((c[0], c[1], c[2] + .55), (.95, .8, 1.5), 'white')

def church():
    p = W(970, 385); w, d, h = 8.2, 13, 4.4; house(V((p.x - w, p.y, 0)), w, d, h, 4.4, 'y', 'roof2', chimney=False)
    for f in (.15, .38, .61, .84): opening(p.x, p.y + d * f, 2.7, .8, 2.4, 'e')
    t = W(743, 375); s = 4.2; H = 7.6; box(t.x, t.y, t.x + s, t.y + s, 0, H, 'wall'); SOLID.append((t.x, t.y, t.x + s, t.y + s)); c = (t.x + s / 2, t.y + s / 2); q = s / 2 + .45
    m.add([(c[0] - q, c[1] - q, H), (c[0] + q, c[1] - q, H), (c[0] + q, c[1] + q, H), (c[0] - q, c[1] + q, H), (c[0], c[1], H + 4.2)], [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4), (3, 2, 1, 0)], 'roof')
    opening(c[0], t.y, 1.35, 1.5, 2.7, 's', 'door'); opening(c[0], t.y, 5.6, .9, 1.4, 's'); opening(t.x + s, c[1], 5.6, .9, 1.4, 'e')

def open_house():
    p = W(1225, 605); w, d, t, h = 9.8, 7.4, .34, 1.9; x0, y0 = p.x, p.y; x1, y1 = x0 + w, y0 + d
    flat([(x0, y0), (x1, y0), (x1, y1), (x0, y1)], .05, 'floor')
    for i in range(1, 9): m.box((x0 + w / 2, y0 + d * i / 9, .06), (w, .05, .02), 'plank', r=.3)
    r = rng.random()
    for a in ((x0, y0, x0 + 3.2, y0 + t), (x0 + 5.0, y0, x1, y0 + t), (x0, y1 - t, x1, y1), (x0, y0 + t, x0 + t, y1 - t), (x1 - t, y0 + 2.2, x1, y1 - t), (x0 + 5.6, y0 + 3.6, x0 + 5.6 + t, y1 - t)):
        low = a[1] == y0; m.box(((a[0] + a[2]) / 2, (a[1] + a[3]) / 2, h / 2 * (.8 if low else 1)), (a[2] - a[0], a[3] - a[1], h * (.8 if low else 1)), 'wall'); SOLID.append(a)
    m.box((x0 + 3.0, y1 - 2.6, .5), (1.9, 1.1, .9), 'wood'); m.box((x0 + 3.1, y1 - 2.6, 1.15), (.5, .4, .4), 'wood'); m.box((x0 + 1.6, y1 - 1.0, .55), (.95, .95, 1.0), 'red_thing'); m.box((x0 + 7.7, y1 - 1.4, .55), (1.3, 1.1, 1.0), 'wood'); m.box((x1 - 1.0, y0 + 3.4, .35), (.9, .8, .6), 'wood')

def low_wall(*pts, h=1.25, t=.5):
    for a, b in zip(pts, pts[1:]):
        a, b = W(*a), W(*b); d = b - a
        if abs(d.x) > abs(d.y): b.y = a.y
        else: b.x = a.x
        x0, x1 = sorted((a.x, b.x)); y0, y1 = sorted((a.y, b.y)); m.box(((x0 + x1) / 2, (y0 + y1) / 2, h / 2), (x1 - x0 + t, y1 - y0 + t, h), 'stone')

def tree(px, py, r):
    p = W(px, py); R = r / 40; h = R * 1.25 + .5; m.tube((p.x, p.y, 0), (p.x, p.y, h), .17, .14, 'wood', 6)
    q = rng.random()
    for dx, dy, dz, f in ((0, 0, .1, .92), (-.42, .1, -.1, .62), (.40, -.18, -.28, .62), (.12, .3, .32, .6)): m_ball((p.x + dx * R, p.y + dy * R, h + dz * R), R * f, q + dx * .001)
def m_ball(c, r, q):
    from shapes import ico
    vs, fs = ico(3); m.add([V((v.x, v.y, v.z * .95)) * r * (1 + .035 * math.sin(7 * v.x + 5 * v.y + c[0])) + V(c) for v in vs], fs, 'leaf', q)

def lamp(px, py): p = W(px, py); m.tube(p, p + V((0, 0, 3.7)), .11, .09, 'ink', 6); m.loft([(p + V((0, 0, z)), V((1, 0, 0)), V((0, 1, 0)), q, q) for q, z in ((.16, 3.6), (.40, 3.95), (.40, 4.05), (.12, 4.35))], 'lamp', 6)
def crate(px, py, s, z=0, yaw=.3): p = W(px, py); m.box((p.x, p.y, z + s / 2), (s, s, s), 'wood', Matrix.Rotation(yaw, 3, 'Z'))

def lorry(px, py):
    p = W(px, py); x, y = p.x, p.y
    m.box((x - .4, y, .8), (6.4, 1.2, .3), 'ink'); m.box((x - 1.6, y, 2.05), (4.2, 2.3, 2.3), 'canvas'); m.box((x + 1.5, y, 1.75), (1.6, 2.2, 1.7), 'canvas'); m.box((x + 2.3, y, 2.15), (.10, 1.8, .7), 'dark'); m.box((x + 1.6, y - 1.1, 2.15), (.9, .08, .6), 'dark'); m.box((x + 3.0, y, 1.35), (1.5, 1.8, .95), 'canvas')
    for dx in (-3.0, -1.9, 2.8):
        for s in (-1, 1): m.loft([(V((x + dx, y + s * .75, .55)), V((1, 0, 0)), V((0, 0, 1)), .55, .55), (V((x + dx, y + s * 1.12, .55)), V((1, 0, 0)), V((0, 0, 1)), .55, .55)], 'ink', 14)
    SOLID.append((x - 3.7, y - 1.1, x + 3.7, y + 1.1))

def well(px, py):
    p = W(px, py); m.lathe(p, [(1.0, 0), (1.0, 1.05), (.74, 1.05), (.74, .5)], 'stone', 8); m.lathe(p + V((0, 0, .8)), [(.75, 0), (.75, .02)], 'dark', 8)
    for s in (-1, 1): m.box((p.x + s * .85, p.y, 1.3), (.13, .13, 2.6), 'wood')
    for s in (-1, 1): a = [(p.x - 1.3, p.y + s * 1.0, 2.3), (p.x + 1.3, p.y + s * 1.0, 2.3), (p.x + 1.3, p.y, 3.0), (p.x - 1.3, p.y, 3.0)]; m.add([(u, v, w + .1) for u, v, w in a] + a, [(0, 1, 2, 3) if s < 0 else (3, 2, 1, 0), (4, 5, 1, 0), (5, 6, 2, 1)], 'roof', .77)

def tower(px, py):
    p = W(px, py); s = 1.35; H = 4.2
    for a in (-1, 1):
        for b in (-1, 1): m.box((p.x + a * s, p.y + b * s, H / 2), (.24, .24, H), 'wood')
    m.beam(p + V((-s, -s, .8)), p + V((s, -s, 3.4)), .14, .14, 'wood'); m.beam(p + V((s, -s, .8)), p + V((s, s, 3.4)), .14, .14, 'wood')
    m.box((p.x, p.y, H), (3.5, 3.5, .2), 'wood')
    for a, b, w, d in ((0, -1, 3.5, .14), (0, 1, 3.5, .14), (-1, 0, .14, 3.5), (1, 0, .14, 3.5)): m.box((p.x + a * 1.7, p.y + b * 1.7, H + .55), (w, d, .95), 'wood')
    for a in (-1, 1):
        for b in (-1, 1): m.box((p.x + a * 1.55, p.y + b * 1.55, H + 1.5), (.18, .18, 1.9), 'wood')
    q = 2.25; z = H + 2.4; m.add([(p.x - q, p.y - q, z), (p.x + q, p.y - q, z), (p.x + q, p.y + q, z), (p.x - q, p.y + q, z), (p.x, p.y, z + 2.1)], [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)], 'roof')

GUARDS = [(915, 512, 60, 'stand', 6), (1228, 272, 152, 'stand', 9), (1190, 728, 98, 'aim', 9), (668, 945, -42, 'stand', 8), (1457, 862, -128, 'stand', 8.5), (455, 348, -160, 'stand', 0)]
MEN = [(690, 672, -160, 'stand'), (1000, 757, -72, 'kneel'), (1475, 668, 20, 'stand'), (175, 945, -72, 'prone')]
PATH = [(690, 672), (775, 668), (850, 692), (905, 735), (935, 765)]

def Vector_flash(a): return V((math.cos(a), .35, math.sin(a))).normalized() * .30

def person(px, side, pose, yaw, at=None, name='p'):
    s = soldier(side, 'stand' if pose in ('prone', 'down') else 'aim' if pose == 'shoot' else pose, name, 'smg' if side == 'mine' else 'rifle')
    kinds = list(s.m); keep = {'my_coat': 'blue', 'my_cap': 'blue_dark', 'my_band': 'blue_dark', 'skin': 'white', 'his_coat': 'red', 'his_helmet': 'red_dark', 'his_collar': 'red', 'my_strap': 'blue_dark', 'my_vest': 'blue', 'my_pack': 'blue_dark', 'his_pack': 'ink', 'my_roll': 'blue_dark'}
    s.m = [keep.get(q, 'ink') for q in s.m]; s.m = [('blue_dark' if side == 'mine' else 'red_dark') if q == 'ink' and k in ('my_trousers', 'his_trousers') else q for q, k in zip(s.m, kinds)]; s.v = [tuple(V((p[0] * 1.35, p[1] * 1.3, p[2])) * 1.35) for p in s.v]
    # The head a quarter larger: it is what you look at.
    top = {i for f, k in zip(s.f, kinds) if k in ('my_cap', 'his_helmet') for i in f}; hc = sum((V(s.v[i]) for i in top), V()) / len(top)
    s.v = [tuple(hc + (V(p) - hc) * 1.25 + V((0, 0, .05))) if (V(p) - hc).length < .36 else p for p in s.v]
    if pose == 'shoot':
        tip = V(max((s.v[i] for f, q in zip(s.f, s.m) if q == 'ink' for i in f), key=lambda p: p[1]))
        for k in range(5): a = 2 * math.pi * k / 5; e = Vector_flash(a); s.add([tip + V((0, .02, 0)), tip + e * .5 + V((.05, .1, 0)), tip + e * 1.0 + V((0, .22, 0)), tip + e * .5 + V((-.05, .1, .05))], [(0, 1, 2, 3), (3, 2, 1, 0)], 'flash', .5)
        s.add([tip + V(q) for q in ((-.07, 0, 0), (.07, 0, 0), (0, .62, 0), (0, 0, .09), (0, 0, -.07))], [(0, 1, 2), (0, 2, 3), (1, 3, 2), (0, 2, 4), (1, 4, 2)], 'flash', .5)
    base = {'blue': .11, 'red': .13, 'ink': .17, 'white': .19, 'blue_dark': .23, 'red_dark': .29}
    if pose == 'prone': r = Matrix.Rotation(-math.pi / 2, 4, 'X'); s.v = [tuple(r @ V(p) + V((0, -1.2, .45))) for p in s.v]
    if pose == 'down': r = Matrix.Rotation(math.pi / 2, 4, 'X') @ Matrix.Rotation(.25, 4, 'Y'); s.v = [tuple(r @ V(p) + V((0, 1.2, .42))) for p in s.v]
    s.place(at if at is not None else W(*px), math.radians(yaw)); return s

def village():
    flat([(-60, -60), (60, -60), (60, 60), (-60, 60)], -.02, 'paper')
    c = 1.3; a0, a1, b0, b1 = -1.6, 2.5, -2.0, 2.9
    flat([(-60, b0), (a0 - c, b0), (a0, b0 - c), (a0, -60), (a1, -60), (a1, b0 - c), (a1 + c, b0), (60, b0), (60, b1), (a1 + c, b1), (a1, b1 + c), (a1, 26), (a0, 26), (a0, b1 + c), (a0 - c, b1), (-60, b1)], .0, 'road')
    flat([(-60, 17), (60, 17), (60, 24.5), (-60, 24.5)], .01, 'water'); 
    for y in (17, 24.5): m.box((0, y, .1), (120, .5, .35), 'bank')
    m.box(((a0 + a1) / 2, 20.8, .35), (a1 - a0 + .8, 9.5, .5), 'road'); 
    for x in (a0 - .3, a1 + .3): m.box((x, 20.8, .85), (.45, 9.5, 1.1), 'stone')
    for i in range(46): x, y = rng.uniform(-24, 34), rng.uniform(17.8, 23.7); m.box((x, y, .02), (rng.uniform(.6, 2.6), .07, .01), 'ripple')
    house(W(240, 635), 8.0, 6.5); house(W(200, 65), 8.0, 7); house(W(1650, 775), 9, 8); house(W(862, 1048), 12, 7.5); house(W(1310, 1235), 7.6, 8, ridge='y'); church(); open_house()
    p = W(1505, 700)
    low_wall((495, 215), (690, 320)); low_wall((655, 555), (725, 592)); low_wall((995, 812), (1048, 748), (1380, 918)); low_wall((485, 955), (603, 835))
    well(1003, 655); lorry(640, 405); tower(1450, 340)
    for q in ((1105, 745, 1.15, 0, .3), (1155, 775, 1.0, 0, .1), (1118, 742, .95, 1.15, .7)): crate(*q)
    for q in ((485, 268), (510, 285), (478, 300)): b = W(*q); m.lathe(b, [(.42, 0), (.42, 1.25)], 'red_thing', 9)
    p = W(940, 452); m.tube(p, p + V((0, 0, 4.6)), .07, .06, 'ink', 6); m.box(p + V((.95, 0, 4.0)), (1.8, .06, 1.0), 'red')
    for q in ((775, 590), (1193, 615), (615, 838), (1355, 882)): lamp(*q)
    p = W(1685, 622); m.tube(p, p + V((0, 0, 7)), .10, .08, 'ink', 6)
    for z in (5.4, 6.4): m.box(p + V((0, 0, z)), (2.0, .12, .12), 'ink')
    c = W(1432, 850)
    for k in range(3):
        for i in range(9): a = 1.75 + 2.6 * (i + .5 * (k % 2)) / 9; m.box((c.x + math.cos(a) * 1.7, c.y + math.sin(a) * 1.7, .2 + k * .36), (.42, .62, .34), 'stone', Matrix.Rotation(a, 3, 'Z'), jitter=.03)
    for q in ((40, 330, 58), (178, 300, 72), (372, 360, 60), (60, 505, 68), (640, 55, 62), (1218, 200, 56), (1425, 330, 44), (1765, 460, 58), (1850, 515, 62), (618, 772, 62), (1360, 1010, 66), (775, 1110, 70), (865, 1190, 80), (725, 1230, 78), (1045, 1200, 62), (1185, 1215, 72), (1920, 940, 60), (850, 20, 40)): tree(*q)
    a, b = W(708, 1062), W(560, 1215)
    for i in range(7): p = a.lerp(b, i / 6); m.box(p + V((0, 0, .5)), (.16, .16, 1.1), 'wood')
    for z in (.45, .85): m.beam(a + V((0, 0, z)), b + V((0, 0, z)), .07, .13, 'wood')
    e = W(452, 888); man = W(175, 945)
    for i in range(20):
        for j in range(22):
            x, y = e.x - .7 - i * 1.28, e.y - .4 - j * 1.12
            if abs(x - man.x) < 1.9 and abs(y - man.y) < 1.5: continue
            m.box((x, y, .42), (1.12, .74, .84 + rng.uniform(-.08, .08)), 'corn')
    for q in ((95, 283), (205, 433), (213, 690), (425, 970), (418, 1015), (1337, 360), (1332, 402), (1590, 338), (1608, 470), (1600, 823), (1752, 866), (300, 1180), (770, 975)):
        p = W(*q)
        for k in range(3): m.beam(p + V((.16 * k, 0, 0)), p + V((.16 * k + .05, 0, .38 - .05 * k)), .07, .04, 'ink')

def material():
    """One material that writes down what is there: class, part, side."""
    mt = bpy.data.materials.new('all'); mt.use_nodes = True; t = mt.node_tree; t.nodes.clear(); e = t.nodes.new('ShaderNodeEmission'); o = t.nodes.new('ShaderNodeOutputMaterial'); t.links.new(e.outputs[0], o.inputs[0]); return mt, t, e

if __name__ == '__main__':
    bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene
    cam = bpy.data.cameras.new('c'); cam.type = 'ORTHO'; cam.ortho_scale = 48; co = bpy.data.objects.new('c', cam); sc.collection.objects.link(co); sc.camera = co
    back = V((-math.sin(YAW) * math.cos(PITCH), -math.cos(YAW) * math.cos(PITCH), math.sin(PITCH))); co.location = back * 80; co.rotation_euler = back.to_track_quat('Z', 'Y').to_euler(); cam.clip_end = 300
    w, h = int(3840 * SCALE), int(2400 * SCALE); parts = []
    if WALK:
        R, U = V((math.cos(YAW), -math.sin(YAW), 0)), V((math.sin(YAW), math.cos(YAW), 0)) / math.sin(PITCH); cw, ch = 5.4, 5.0; per = w / 48
        w, h = round(12 * cw * per), round(4 * ch * per); cam.ortho_scale = 12 * cw; co.location = back * 80 + V((0, 0, 1.0))
        flat([(-90, -90), (90, -90), (90, 90), (-90, 90)], 0, 'none')
        for j, (side, sneak, yaw) in enumerate((('theirs', 0, 0), ('theirs', 0, 180), ('mine', 1, 90), ('mine', 1, -90))):
            for k in range(12): parts.append(person(None, side, walk(k / 12, bool(sneak)), yaw, R * (k - 5.5) * cw + U * (1.5 - j) * ch))
    elif os.environ.get('SHEET'):
        R, U = V((math.cos(YAW), -math.sin(YAW), 0)), V((math.sin(YAW), math.cos(YAW), 0)) / math.sin(PITCH); cam.ortho_scale = 21
        flat([(-90, -90), (90, -90), (90, 90), (-90, 90)], 0, 'road')
        for j, (side, poses) in enumerate((('mine', ('stand', walk(.05), walk(.1, True), 'kneel', 'shoot', 'down')), ('theirs', ('stand', walk(.05), 'aim', 'kneel', 'shoot', 'down')))):
            for k, q in enumerate(poses): parts.append(person(None, side, q, -100 if q != 'down' else -60, R * ((k - 2.5) * 3.35 - .35) + U * (2.3 - 5.7 * j)))
    else:
        village()
        moving = os.environ.get('MOVING')
        for i, (x, y, a, pose, _) in enumerate(GUARDS):
            if not (moving and i == 3): parts.append(person((x, y), 'theirs', pose, a))
        for i, (x, y, a, pose) in enumerate(MEN):
            if not (moving and i == 0): parts.append(person((x, y), 'mine', pose, a))
    ink = {'red_thing': 'red', 'plank': 'floor', 'ripple': 'water'}
    mt, t, e = material(); allm = [m] + parts; VV, FF, info, o = [], [], [], 0
    for q in allm:
        VV += q.v; FF += [[o + i for i in f] for f in q.f]; o += len(q.v)
        info += [(CLASSES.index(ink.get(a, a)) + (.5 if a in ('plank', 'ripple') else 0), r, float(a in ROUND)) for a, r in zip(q.m, q.r)]
    me = bpy.data.meshes.new('all'); me.from_pydata(VV, [], FF); me.materials.append(mt); at = me.attributes.new('info', 'FLOAT_VECTOR', 'FACE'); at.data.foreach_set('vector', np.array(info, 'f').ravel())
    smooth = np.array([i[2] == 1 and CLASSES[int(i[0])] == 'leaf' for i in info]); me.polygons.foreach_set('use_smooth', smooth); ob = bpy.data.objects.new('all', me); sc.collection.objects.link(ob); print('TRIANGLES', sum(len(f) - 2 for f in FF))
    sc.render.engine = 'CYCLES'; cy = sc.cycles; cy.device = 'CPU'; cy.use_denoising = False; cy.use_adaptive_sampling = False; cy.pixel_filter_type = 'BOX'; cy.filter_width = .01; cy.max_bounces = 0
    r = sc.render; r.resolution_x, r.resolution_y = w, h; r.image_settings.file_format = 'OPEN_EXR'; r.image_settings.color_mode = 'RGB'; r.image_settings.color_depth = '32'
    at_ = t.nodes.new('ShaderNodeAttribute'); at_.attribute_name = 'info'; geo = t.nodes.new('ShaderNodeNewGeometry'); maps = {}
    sun = bpy.data.lights.new('s', 'SUN'); sun.angle = 0; sun.energy = math.pi; so = bpy.data.objects.new('s', sun); so.rotation_euler = SUN.to_track_quat('Z', 'Y').to_euler(); sc.collection.objects.link(so); df = t.nodes.new('ShaderNodeBsdfDiffuse'); df.inputs[0].default_value = (1, 1, 1, 1); out = next(n for n in t.nodes if n.type == 'OUTPUT_MATERIAL')
    for nm, src in (('info', at_.outputs[1]), ('pos', geo.outputs[0]), ('nor', geo.outputs[1]), ('sun', None)):
        if src: t.links.new(src, e.inputs[0]); t.links.new(e.outputs[0], out.inputs[0])
        else: t.links.new(df.outputs[0], out.inputs[0])
        cy.samples = 1; r.filepath = OUT[:-4] + '-tmp.exr'; bpy.ops.render.render(write_still=True); im = bpy.data.images.load(r.filepath); im.colorspace_settings.name = 'Non-Color'
        a = np.empty(w * h * 4, 'f'); im.pixels.foreach_get(a); maps[nm] = a.reshape(h, w, 4)[::-1, :, :3].copy(); bpy.data.images.remove(im)
    np.savez(OUT, **maps, solid=np.array(SOLID or [(0, 0, 0, 0)]), size=w)
