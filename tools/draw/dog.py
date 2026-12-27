"""The dog of a handler: a shepherd with a black back, on a short lead at his left side. It looks to the north, as he does, and is drawn larger than life like everyone.
How it stands goes with the pose of its handler: it walks with its nose at the ground, barks when he shoots, and sits beside him when he lies there."""
import math
import bpy  # brings mathutils along
from mathutils import Vector as V
from shapes import Mesh

X, Y, Z = V((1, 0, 0)), V((0, 1, 0)), V((0, 0, 1))
AT = V((-.92, .10, 0))      # its middle, beside his feet
BIG = 1.45
BACK, LEGS = 'ink', 'door'


def dog(pose, name):
    """The parts in metres, already as large as they are drawn, and where the lead is tied."""
    m = Mesh('dog'); p = lambda x, y, z: V((x, y, z)) * BIG + AT; q = BIG
    sits = name in ('pinned', 'down', 'fallen'); walks = name in ('walk', 'sneak'); barks = name in ('aim', 'shoot', 'hit'); t = pose.get('t', 0)
    if sits: rump, waist, chest = p(0, -.24, .17), p(0, -.10, .33), p(0, .12, .50)
    elif walks: rump, waist, chest = p(0, -.36, .50), p(0, -.04, .50), p(0, .27, .47)
    else: rump, waist, chest = p(0, -.36, .47), p(0, -.04, .51), p(0, .27, .53)
    along = (chest - rump).normalized(); high = X.cross(along)
    # the head first, for the neck and the lead go to it
    if walks: head, look = p(.03 * math.sin(2 * math.pi * t), .60, .30), V((0, .80, -.60))      # it follows its nose
    elif sits: head, look = p(0, .30, .72), V((.30, .85, -.42))
    elif barks: head, look = p(0, .47, .80), V((0, .97, .22))
    else: head, look = p(0, .43, .80), V((0, .98, -.12))
    look = look.normalized(); side = look.cross(Z).normalized(); crown = side.cross(look)
    m.loft([(rump - along * .10 * q, X, high, .06 * q, .07 * q), (rump, X, high, .115 * q, .13 * q), (waist, X, high, .105 * q, .12 * q), (chest, X, high, .13 * q, .165 * q), (chest + along * .11 * q, X, high, .075 * q, .10 * q)], BACK, 8)
    m.loft([(waist.lerp(chest, .35) - high * .05 * q, X, high, .10 * q, .10 * q), (chest + along * .06 * q - high * .035 * q, X, high, .105 * q, .135 * q), (chest + along * .13 * q - high * .02 * q, X, high, .05 * q, .08 * q)], LEGS, 8)
    neck = (head - chest).normalized(); a = neck.cross(X).normalized(); m.loft([(chest + neck * .02 * q, X, a, .105 * q, .13 * q), (head - neck * .03 * q, X, a, .075 * q, .085 * q)], BACK, 7)
    collar = chest.lerp(head, .55); m.loft([(collar - neck * .025 * q, X, a, .098 * q, .118 * q), (collar + neck * .025 * q, X, a, .094 * q, .112 * q)], 'red', 7)
    m.loft([(head - look * .09 * q, side, crown, .06 * q, .06 * q), (head - look * .02 * q, side, crown, .088 * q, .088 * q), (head + look * .09 * q, side, crown, .068 * q, .07 * q)], LEGS, 8)
    m.loft([(head + look * .08 * q - crown * .012 * q, side, crown, .050 * q, .050 * q), (head + look * .23 * q - crown * .02 * q, side, crown, .034 * q, .034 * q)], LEGS, 6); m.ball(head + look * .235 * q - crown * .005 * q, .026 * q, 'ink')
    if barks: m.loft([(head + look * .07 * q - crown * .055 * q, side, crown, .035 * q, .018 * q), (head + look * .19 * q - crown * .10 * q, side, crown, .026 * q, .014 * q)], 'red', 6)
    for s in (-1, 1): e = head - look * .035 * q + side * s * .055 * q + crown * .06 * q; m.loft([(e, side, look, .036 * q, .024 * q), (e + (crown * .13 + side * s * .015) * q, side, look, .006 * q, .006 * q)], 'ink', 5)
    # legs
    for s in (-1, 1):
        for front in (True, False):
            top = (chest if front else rump) + X * s * .075 * q - high * .04 * q
            if sits and not front:
                m.loft([(rump + X * s * .10 * q, Y, Z, .13 * q, .12 * q), (rump + X * s * .16 * q, Y, Z, .10 * q, .09 * q)], LEGS, 7); foot = V((top.x + s * .05 * q, rump.y + .20 * q, .03)); m.box(foot, (.075 * q, .20 * q, .06), LEGS); continue
            swing, lift = 0, 0
            if walks: ph = 2 * math.pi * (t + (0 if (s == 1) == front else .5)); swing, lift = .15 * math.sin(ph), max(0, math.cos(ph)) * .07
            foot = V((top.x, (chest.y + .02 if front else rump.y - .03) + swing * q, .035 + lift * q)); knee = top.lerp(foot, .52) + Y * ((.02 if front else -.075) * q)
            m.tube(top, knee, (.055 if front else .075) * q, .036 * q, LEGS, 6); m.tube(knee, foot, .034 * q, .028 * q, LEGS, 6); m.box(foot + V((0, .03 * q, -.005)), (.062 * q, .115 * q, .06), LEGS)
    root = rump - along * .08 * q + high * .06 * q; wag = .06 * math.sin(4 * math.pi * t) if walks else 0; end = root + (V((0, -.20, -.02)) if sits else V((wag, -.17, .16 if barks else -.17))) * q; end.z = max(end.z, .05)
    middle = root.lerp(end, .5) + V((0, -.05, .02 if barks else 0)) * q; m.tube(root, middle, .040 * q, .046 * q, BACK, 6); m.tube(middle, end, .046 * q, .012 * q, BACK, 6)
    return m, collar + X * .10 * q


def lead(m, a, b):
    """It hangs a little."""
    a, b = V(a), V(b); points = [a.lerp(b, k / 5) - Z * (.13 * math.sin(math.pi * k / 5)) for k in range(6)]
    for u, v in zip(points, points[1:]): m.tube(u, v, .017, .017, 'ink', 4)
