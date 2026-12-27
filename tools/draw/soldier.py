"""A soldier of about 500 triangles, made from a pose and a type. He looks to the north, with his feet at 0, 0. Yours wear a wool cap and a short jacket, theirs a helmet and a long coat.
Types are told apart by their outline: long rifle, thick machine gun with a drum, hood and short gun, large pack with a spade, coat to the ankles with a cape and a wide black hat, short coat over breeches with a peaked cap and a pistol."""
import math
import bpy  # brings mathutils along
from mathutils import Vector as V, Matrix
from shapes import Mesh
from dog import dog, lead

X, Y, Z = V((1, 0, 0)), V((0, 1, 0)), V((0, 0, 1))
TYPES = {
    'rifleman': dict(gun='rifle', pack='small', hat='own'),
    'gunner': dict(gun='mg', pack='belts', hat='own'),
    'scout': dict(gun='smg', pack='cape', hat='hood'),
    'engineer': dict(gun='smg', pack='tools', hat='brim'),
    'old_hand': dict(gun='rifle', pack='none', hat='wide', long=True, poses=['stand', 'aim', 'shoot', 'hit', 'pinned', 'down', 'fallen']),      # he never leaves his post, so he needs no other poses
    'officer': dict(gun='pistol', pack='none', hat='peak', short=True, poses=['stand', 'walk', 'aim', 'shoot', 'hit', 'pinned', 'down', 'fallen']),      # theirs never sneak, crouch or throw
    'handler': dict(gun='rifle', pack='none', hat='own', dog=True, poses=['stand', 'walk', 'aim', 'shoot', 'hit', 'pinned', 'down', 'fallen']),      # he never throws or crouches, and walks when others would sneak
}
TALL, WIDE, HEAD = 1.35, 1.35, 1.25      # people are drawn larger than life, and their heads larger still


def ik(a, b, l1, l2, pole):
    """Where the elbow or knee goes."""
    d = b - a; L = min(d.length, (l1 + l2) * .999); u = d.normalized()
    x = (l1 * l1 - l2 * l2 + L * L) / (2 * L); h = math.sqrt(max(l1 * l1 - x * x, 0))
    p = pole - u * pole.dot(u)
    return a + u * x + p.normalized() * h, a + u * L


def walk(t, sneak=False):
    s = math.sin(2 * math.pi * t); step = .30 if not sneak else .27
    def foot(ph):
        c = (t + ph) % 1.0
        if c < .5: return step * (1 - 4 * c), 0.0            # on the ground, going back
        q = (c - .5) * 2; return step * (-1 + 2 * q), .13 * math.sin(math.pi * q)
    r, l = foot(0), foot(.5)
    if sneak:
        return dict(ph=.62, lean=.75, twist=.1 * s, rf=(.13, r[0] + .05, r[1]), lf=(-.13, l[0] + .05, l[1]), gun='low', look=-.62)
    return dict(ph=.92 - .02 * abs(s), lean=.07, twist=.14 * s, rf=(.10, r[0], r[1]), lf=(-.10, l[0], l[1]), gun='port', look=0)

# ph: height of the hips. rf, lf: feet. rh, lh: hands, if they are not on the gun. roll: lies down, 1 on his face, -1 on his back.
POSES = {
    'stand': dict(ph=.94, lean=.02, twist=0, rf=(.13, -.02, 0), lf=(-.13, .06, 0), gun='port', look=0),
    'crouch': dict(ph=.58, lean=.60, twist=-.1, rf=(.15, -.20, 0), lf=(-.14, .24, 0), gun='low', look=-.50),
    'aim': dict(ph=.88, lean=.10, twist=-.35, rf=(.16, -.25, 0), lf=(-.12, .22, 0), gun='aim', look=0),
    'shoot': dict(ph=.87, lean=.05, twist=-.35, rf=(.16, -.27, 0), lf=(-.12, .22, 0), gun='aim', look=0, flash=True),
    'throw': dict(ph=.86, lean=-.16, twist=.55, rf=(.16, -.36, 0), lf=(-.12, .30, 0), gun='back', look=.1, rh=(.42, -.28, 1.86), lh=(-.42, .48, 1.42), stone=True),
    'hit': dict(ph=.84, lean=-.42, twist=.45, rf=(.20, -.30, 0), lf=(-.12, .30, .10), gun='loose', look=-.2, rh=(.55, .10, 1.45), lh=(-.60, .05, 1.35)),
    'strike': dict(ph=.76, lean=.42, twist=-.45, rf=(.16, -.48, .04), lf=(-.12, .42, 0), gun='thrust', look=-.25),
    'work': dict(ph=.50, lean=.55, twist=0, rf=(.13, -.42, .05), lf=(-.16, .30, 0), gun='back', look=.15, knee=True, rh=(.14, .62, .16), lh=(-.10, .60, .20)),
    'pinned': dict(ph=.94, lean=0, twist=0, rf=(.20, -.02, 0), lf=(-.22, .02, .06), gun='beside', look=.25, roll=1, rh=(.17, .10, 1.74), lh=(-.17, .10, 1.74)),
    'down': dict(ph=.90, lean=.10, twist=.2, rf=(.16, .34, .34), lf=(-.14, .02, .02), gun='beside', look=.5, roll=-1, rh=(.10, .22, 1.10), lh=(-.34, .62, 1.62)),
    'fallen': dict(ph=.94, lean=-.02, twist=.12, rf=(.26, .03, .02), lf=(-.16, .02, 0), gun='beside', look=-.1, roll=-1, rh=(.70, .02, 1.50), lh=(-.58, .04, 1.02)),
}
FRAMES = {**{k: [v] for k, v in POSES.items()}, 'walk': [walk(k / 8) for k in range(8)], 'sneak': [walk(k / 8, True) for k in range(8)]}


def soldier(side, kind, pose):
    """The parts, in real size, with names of materials that `coloured` turns into the few colours of the sketch."""
    p = pose; T = TYPES[kind]; m = Mesh(kind); mine = side == 'ours'
    pel = V((0, 0, p['ph'])); lean = p['lean']; up = V((0, math.sin(lean), math.cos(lean)))
    ct, st = math.cos(p['twist']), math.sin(p['twist']); fw0 = V((0, math.cos(lean), -math.sin(lean)))
    rt = (X * ct + fw0 * st).normalized(); fw = up.cross(rt).normalized(); at = lambda h: pel + up * h; B = basis(rt, fw, up)
    big = 1.14 if kind == 'gunner' else 1
    # legs
    for s, key in ((1, 'rf'), (-1, 'lf')):
        hip = pel + X * (.095 * s) + V((0, 0, -.02)); f = V(p[key]); ank = f + V((0, -.03, .10))
        knee, ank = ik(hip, ank, .44, .42, V((.12 * s, 1, .15)))
        if p.get('knee') and s == 1: knee = V((.13, -.02, .07))
        a, b = side_axes_fwd(hip, knee); m.loft([(hip, a, b, .105, .115), (hip.lerp(knee, .5), a, b, .10, .105), (knee, a, b, .072, .078)], 'dark', 6)
        a, b = side_axes_fwd(knee, ank); m.loft([(knee, a, b, .075, .08), (knee.lerp(ank, .4), a, b, .075, .085), (ank, a, b, .055, .06)], 'black', 6)
        if mine: m.box(knee + V((0, .05, 0)), (.13, .08, .14), 'black', jitter=.008)
        tilt = Matrix.Rotation(-min(.9, f.z * 4) if not (p.get('knee') and s == 1) else -1.1, 3, 'X')
        m.box(ank + tilt @ V((0, .06, -.055)), (.105, .29, .10), 'black', tilt, taper=.8)
    # body
    S = lambda h, w, d: (at(h), rt, fw, w * big, d * big)
    if mine:
        m.loft([S(-.10, .165, .125), S(.03, .17, .13), S(.12, .145, .11), S(.34, .20, .14), S(.46, .19, .125), S(.53, .09, .085)], 'coat', 8)
        m.loft([S(.02, .182, .142), S(.085, .175, .138)], 'dark', 8)
        for q in (-.13, -.045, .045, .13): m.box(at(.05) + rt * q + fw * .135 * big, (.075, .05, .085), 'black', B)
    else:
        low = .13 if T.get('long') else p['ph'] - (.20 if T.get('short') else .42 if p['ph'] >= .8 else .22); flare = min(.42, max(.21, abs(p['rf'][1]) * .55 + .12)) * (.8 if T.get('short') else 1)
        m.loft([(V((0, -.02, low)), X, Y, .225 * big, flare), (pel + V((0, 0, .02)), rt, fw, .175 * big, .14 * big), S(.12, .155, .125), S(.34, .205, .15), S(.46, .195, .13), S(.53, .095, .09)], 'coat', 8)
        m.loft([S(.07, .172, .14), S(.13, .168, .137)], 'black', 8)
        m.beam(at(.46) + rt * .13 + fw * .10, at(.10) - rt * .13 + fw * .135, .045, .02, 'black', up=fw)
        if T.get('short'): m.box(at(.02) - rt * .19 + fw * .03, (.07, .15, .19), 'black', B)      # his holster
        else:
            for q in (-.10, .10): m.box(at(.10) + rt * q + fw * .135, (.10, .05, .09), 'black', B)
        m.loft([S(.49, .115, .105), S(.56, .10, .095)], 'coat', 8)
        if T.get('long'): m.loft([S(.24, .27, .20), S(.40, .25, .18), S(.50, .16, .14), S(.56, .11, .105)], 'dark', 9)
    # what he carries on his back
    if T['pack'] == 'small':
        if mine:
            m.box(at(.31) - fw * .16, (.27, .13, .30), 'dark', B, taper=.86)
            m.loft([(at(.42) - fw * .15 - rt * .17, fw, up, .065, .065), (at(.42) - fw * .15 + rt * .17, fw, up, .065, .065)], 'dark', 6)
        else: m.loft([(at(.38) - fw * .17, rt, up, .15, .16), (at(.38) - fw * .27, rt, up, .13, .14)], 'black', 6)
    elif T['pack'] == 'belts':
        for s in (-1, 1): m.beam(at(.48) + rt * .14 * s + fw * .14, at(.06) - rt * .15 * s + fw * .17, .075, .03, 'black', up=fw)
        for s in (-1, 1): m.box(at(.16) - fw * .22 + rt * .12 * s, (.18, .15, .26), 'black', B)
    elif T['pack'] == 'none': pass
    elif T['pack'] == 'cape': m.loft([S(.12, .27, .22), S(.34, .25, .20), S(.50, .15, .13), S(.57, .10, .10)], 'dark', 9)
    else:
        m.box(at(.33) - fw * .25, (.40, .26, .56), 'dark', B, taper=.94); m.box(at(.33) - fw * .39, (.24, .06, .30), 'black', B)
        m.beam(at(.02) - fw * .36 + rt * .25, at(.86) - fw * .30 + rt * .25, .05, .05, 'black', up=fw); m.box(at(.96) - fw * .30 + rt * .25, (.20, .05, .24), 'black', B)
        m.loft([(at(.66) - fw * .25 - rt * .25, fw, up, .085, .085), (at(.66) - fw * .25 + rt * .25, fw, up, .085, .085)], 'coat', 7)
    # head
    look = lean + p['look']; hu = V((0, math.sin(look), math.cos(look))); hf = V((0, hu.z, -hu.y))
    hc = at(.56) + hu * .10 + hf * .02; H = lambda h, w, d, o=0: (hc + (hu * (h + .05) + hf * o) * HEAD, X, hf, w * HEAD, d * HEAD)
    m.loft([H(-.11, .055, .055, -.01), H(-.09, .060, .065, .015), H(-.05, .078, .09, .012), H(.03, .088, .10, 0), H(.09, .08, .095, 0)], 'skin', 8)
    m.box(hc + (hf * .105 + hu * .04) * HEAD, (.04, .045, .06), 'skin', basis(X, hf, hu))
    if T['hat'] == 'hood': m.loft([H(-.12, .135, .13, -.05), H(-.02, .135, .135, -.055), H(.08, .125, .135, -.045), H(.15, .085, .10, -.06), H(.20, .02, .03, -.10)], 'hat', 9)
    elif T['hat'] == 'brim':
        m.loft([H(.015, .19, .205, 0), H(.045, .185, .20, 0)], 'hat', 11); m.loft([H(.045, .118, .135, -.01), H(.11, .11, .125, -.01), H(.155, .07, .08, -.01)], 'hat', 10)
    elif T['hat'] == 'wide': m.loft([H(.015, .26, .28, -.01), H(.045, .25, .27, -.01)], 'black', 12); m.loft([H(.045, .125, .14, -.01), H(.13, .10, .115, -.015), H(.16, .06, .07, -.015)], 'black', 10)
    elif T['hat'] == 'peak':      # a high crown that is wider than the band, and a peak over his eyes
        m.loft([H(.02, .105, .12, -.01), H(.07, .11, .125, -.01)], 'black', 10); m.loft([H(.07, .115, .13, -.01), H(.125, .165, .17, -.02), H(.155, .15, .155, -.02), H(.17, .06, .07, -.02)], 'hat', 12)
        m.box(hc + (hf * .145 + hu * .085) * HEAD, (.27, .15, .03), 'black', basis(X, hf, hu), taper=.9)
    elif mine:
        m.loft([H(.015, .097, .112, -.012), H(.06, .102, .118, -.012)], 'hat', 8); m.loft([H(.06, .096, .11, -.012), H(.12, .088, .10, -.02), H(.165, .045, .055, -.02)], 'hat', 8)
    else: m.loft([H(.00, .150, .175, -.01), H(.035, .128, .148, -.01), H(.10, .118, .135, -.01), H(.155, .085, .10, -.01), H(.18, .03, .04, -.01)], 'hat', 10)
    # the weapon, and the arms that hold it
    sh = {s: at(.44) + rt * (.205 * s * big) for s in (1, -1)}; g = p['gun']
    if g == 'aim': butt, d = at(.45) + rt * .12 + fw0 * .10, V((-.05, 1, 0))
    elif g == 'low': butt, d = at(.27) + rt * .20 + V((0, .08, 0)), V((-.25, 1, -.12))
    elif g == 'thrust': butt, d = at(.20) + rt * .20 - Y * .10, V((-.12, 1, .10))
    elif g == 'back': butt, d = at(.02) - fw * (.44 if T['pack'] == 'tools' else .27) - rt * .20, up + rt * .55
    elif g == 'loose': butt, d = V(p['rh']) - V((0, .1, .26)), V((.35, .35, 1))
    elif g == 'beside': butt, d = V((.52, .02, .72)), V((.10, 0, 1))
    else: butt, d = at(.10) + rt * .20 + fw * .20, V((-.62, .22, .75))
    d = d.normalized(); gx = d.cross(Z); gx = gx.normalized() if gx.length > .1 else X; gu = gx.cross(d); G = basis(gx, d, gu)
    if T['gun'] == 'rifle':
        m.box(butt + d * .14 - gu * .02, (.05, .30, .11), 'black', G, taper=.8); m.box(butt + d * .52, (.045, .52, .066), 'black', G); m.box(butt + d * .92 + gu * .012, (.030, .42, .030), 'black', G); grip, fore, tip = .28, .60, 1.13
    elif T['gun'] == 'mg':
        m.box(butt + d * .13 - gu * .02, (.07, .28, .15), 'black', G, taper=.8); m.box(butt + d * .48, (.10, .46, .12), 'black', G); m.loft([(butt + d * .68, gx, gu, .062, .062), (butt + d * 1.04, gx, gu, .054, .054)], 'black', 6)
        m.loft([(butt + d * .47 - gu * .13 - gx * .07, d, gu, .14, .14), (butt + d * .47 - gu * .13 + gx * .07, d, gu, .14, .14)], 'black', 8)
        for s in (-1, 1): m.beam(butt + d * .98, butt + d * .86 + gx * .13 * s - gu * .24, .025, .025, 'black')
        grip, fore, tip = .28, .66, 1.06
    elif T['gun'] == 'pistol':
        if g == 'aim': butt = at(.50) + rt * .10 + fw0 * .50
        elif g == 'port': butt, d = at(-.16) + rt * .27 + fw * .06, V((0, .45, -1)).normalized(); gx = X; gu = gx.cross(d); G = basis(gx, d, gu)      # at his side
        m.box(butt + d * .12, (.045, .26, .06), 'black', G); m.box(butt - gu * .06, (.045, .06, .14), 'black', G); grip, fore, tip = .0, .0, .28
    else: m.box(butt + d * .20, (.05, .40, .075), 'black', G); m.box(butt + d * .50, (.036, .24, .036), 'black', G); m.box(butt + d * .33 - gu * .12, (.036, .055, .20), 'black', G); grip, fore, tip = .18, .36, .62
    hands = {1: butt + d * grip - gu * .05, -1: butt + d * fore - gu * .05}
    if T['gun'] == 'pistol' and g == 'aim': hands[-1] = at(.12) - rt * .30 - fw * .02      # one hand is enough
    if T['gun'] == 'pistol' and g == 'port': hands[-1] = at(.08) - rt * .27 + fw * (.10 - .5 * p['lf'][1])
    if 'rh' in p: hands = {1: V(p['rh']), -1: V(p['lh'])}
    for s, h in hands.items():
        el, ha = ik(sh[s], h, .29, .30, V((.55 * s, -.25, -1)))
        a, b = side_axes_fwd(sh[s], el); m.loft([(sh[s] + (sh[s] - el).normalized() * .05, a, b, .055, .055), (sh[s], a, b, .078, .08), (el, a, b, .058, .06)], 'coat', 6)
        a, b = side_axes_fwd(el, ha); m.loft([(el, a, b, .06, .062), (ha, a, b, .042, .045)], 'coat', 6)
        end = ha + (ha - el).normalized() * .03; m.box(end, (.085, .095, .09), 'black' if mine else 'skin', G)
        if s == 1 and p.get('stone'): m.ball(end + V((0, 0, .07)), .07, 'black')
    if p.get('flash'):
        t = butt + d * tip; right = d.cross(Z).normalized()
        for k in range(5): a = 2 * math.pi * k / 5; e = (right * math.cos(a) + d * .35 + Z * math.sin(a)).normalized() * .22; m.add([t + d * .02, t + e * .5 + right * .04 + d * .07, t + e + d * .16, t + e * .5 - right * .04 + d * .07], [(0, 1, 2, 3), (3, 2, 1, 0)], 'flash', .5)
        m.add([t - right * .05, t + right * .05, t + d * .46, t + Z * .07, t - Z * .05], [(0, 1, 2), (0, 2, 3), (1, 3, 2), (0, 2, 4), (1, 4, 2)], 'flash', .5)
    if p.get('roll'):
        r = Matrix.Rotation(-math.pi / 2 * p['roll'], 4, 'X'); m.v = [r @ V(q) for q in m.v]; low = sorted(q[2] for q in m.v)[len(m.v) // 50]; m.v = [(q[0], q[1] - .85 * p['roll'], max(.01, q[2] - low)) for q in m.v]
    return m


def leads(side, name, k, pose):
    """A handler with his dog, as large as he is drawn. When he has his hands free his rifle hangs on his back, and he holds the lead."""
    free = name in ('stand', 'walk'); swing = .10 * math.sin(2 * math.pi * k / 8) if name == 'walk' else 0
    if free: pose = dict(pose, gun='back', rh=(.33, .06 - swing, pose['ph'] - .10), lh=(-.36, .20, pose['ph'] + .06))
    m = coloured(side, soldier(side, 'handler', pose)); hand = V((-.36 * WIDE * TALL, .22 * 1.3 * TALL, (pose['ph'] + .05) * TALL)) if free else V((-.16 * WIDE * TALL, .10, .92 * TALL)) if not pose.get('roll') else V((-.62, -.15, .06))
    it, collar = dog(dict(t=k / 8), name); lead(it, hand, collar); o = len(m.v); m.v += [tuple(q) for q in it.v]; m.f += [[i + o for i in f] for f in it.f]; m.m += it.m; m.r += it.r
    return m


def coloured(side, m):
    """Blue is only yours, red only theirs. The rest is black and white."""
    c = 'blue' if side == 'ours' else 'red'; names = dict(coat=c, dark=c + '_dark', hat=c + '_dark', black='ink', skin='white', flash='flash'); m.m = [names[q] for q in m.m]
    m.v = [(p[0] * WIDE * TALL, p[1] * 1.3 * TALL, p[2] * TALL) for p in m.v]; return m


def basis(x, y, z): return Matrix((x, y, z)).transposed()


def side_axes_fwd(a, b):
    z = (b - a).normalized(); x = V((1, 0, 0)); x = (x - z * x.dot(z))
    x = x.normalized() if x.length > .1 else z.cross(V((0, 1, 0))).normalized()
    return x, z.cross(x)
