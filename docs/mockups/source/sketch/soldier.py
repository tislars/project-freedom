"""A soldier of about 500 triangles. Yours: dark, wool cap, short jacket. Theirs: light, helmet, long coat."""
import math
from mathutils import Vector as V, Matrix
from shapes import Mesh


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

POSES = {
    'stand': dict(ph=.94, lean=.02, twist=0, rf=(.13, -.02, 0), lf=(-.13, .06, 0), gun='port', look=0),
    'aim': dict(ph=.88, lean=.10, twist=-.35, rf=(.16, -.25, 0), lf=(-.12, .22, 0), gun='aim', look=0),
    'kneel': dict(ph=.50, lean=.16, twist=-.25, rf=(.13, -.42, .05), lf=(-.14, .30, 0), gun='aim', look=0, knee=True),
}


def soldier(side, pose, name='soldier', gun='rifle'):
    p = POSES[pose] if isinstance(pose, str) else pose
    m = Mesh(name); mine = side == 'mine'
    cloth, dark, strap = ('my_coat', 'my_trousers', 'my_strap') if mine else ('his_coat', 'his_trousers', 'his_strap')
    X, Y, Z = V((1, 0, 0)), V((0, 1, 0)), V((0, 0, 1))
    pel = V((0, 0, p['ph'])); lean = p['lean']
    up = V((0, math.sin(lean), math.cos(lean)))
    ct, st = math.cos(p['twist']), math.sin(p['twist'])
    fw0 = V((0, math.cos(lean), -math.sin(lean)))
    rt = (X * ct + fw0 * st).normalized(); fw = up.cross(rt).normalized()
    at = lambda h: pel + up * h
    # legs
    for s, key in ((1, 'rf'), (-1, 'lf')):
        hip = pel + X * (.095 * s) + V((0, 0, -.02)); f = V(p[key]); ank = f + V((0, -.03, .10))
        knee, ank = ik(hip, ank, .44, .42, V((.12 * s, 1, .15)))
        if p.get('knee') and s == 1:
            knee = V((.13, -.02, .07)); 
        a, b = side_axes_fwd(hip, knee); m.loft([(hip, a, b, .105, .115), (hip.lerp(knee, .5), a, b, .10, .105), (knee, a, b, .072, .078)], dark, 6)
        a, b = side_axes_fwd(knee, ank); m.loft([(knee, a, b, .075, .08), (knee.lerp(ank, .4), a, b, .075, .085), (ank, a, b, .055, .06)], 'leather' if not mine else 'my_gaiter', 6)
        if mine: m.box(knee + V((0, .05, 0)), (.13, .08, .14), 'my_pad', jitter=.008)
        tilt = Matrix.Rotation(-min(.9, f.z * 4) if not (p.get('knee') and s == 1) else -1.1, 3, 'X')
        m.box(ank + tilt @ V((0, .06, -.055)), (.105, .29, .10), 'boot', tilt, taper=.8)
    # body
    S = lambda h, w, d: (at(h), rt, fw, w, d)
    if mine:
        m.loft([S(-.10, .165, .125), S(.03, .17, .13), S(.12, .145, .11), S(.34, .20, .14), S(.46, .19, .125), S(.53, .09, .085)], cloth, 8)
        m.loft([S(.02, .182, .142), S(.085, .175, .138)], strap, 8)
        for q in (-.13, -.045, .045, .13): m.box(at(.05) + rt * q + fw * .135, (.075, .05, .085), 'my_pouch', basis(rt, fw, up))
        m.box(at(.33) + fw * .115, (.27, .07, .20), 'my_vest', basis(rt, fw, up), taper=.85)
        m.box(at(.31) - fw * .16, (.27, .13, .30), 'my_pack', basis(rt, fw, up), taper=.86)
        m.loft([(at(.42) - fw * .15 - rt * .17, fw, up, .065, .065), (at(.42) - fw * .15 + rt * .17, fw, up, .065, .065)], 'my_roll', 6)
    else:
        kneel = p['ph'] < .8
        hang = V((0, -.02, 0)); low = p['ph'] - (.42 if not kneel else .22)
        flare = max(.21, abs(p['rf'][1]) * .55 + .12)
        m.loft([(V((0, hang.y, low)), X, Y, .225, flare), (pel + V((0, 0, .02)), rt, fw, .175, .14), S(.12, .155, .125), S(.34, .205, .15), S(.46, .195, .13), S(.53, .095, .09)], cloth, 8)
        m.loft([S(.07, .172, .14), S(.13, .168, .137)], strap, 8)
        m.beam(at(.46) + rt * .13 + fw * .10, at(.10) - rt * .13 + fw * .135, .045, .02, strap, up=fw)
        for q in (-.10, .10): m.box(at(.10) + rt * q + fw * .135, (.10, .05, .09), strap, basis(rt, fw, up))
        m.loft([(at(.38) - fw * .17, rt, up, .15, .16), (at(.38) - fw * .27, rt, up, .13, .14)], 'his_pack', 6)
        m.loft([S(.49, .115, .105), S(.56, .10, .095)], 'his_collar', 8)
    # head
    look = lean + p['look']; hu = V((0, math.sin(look), math.cos(look))); hf = V((0, hu.z, -hu.y))
    hc = at(.56) + hu * .10 + hf * .02; H = lambda h, w, d, o=0: (hc + hu * h + hf * o, X, hf, w, d)
    m.loft([H(-.11, .055, .055, -.01), H(-.09, .060, .065, .015), H(-.05, .078, .09, .012), H(.03, .088, .10, 0), H(.09, .08, .095, 0)], 'skin', 8)
    m.box(hc + hf * .105 + hu * -.01, (.03, .035, .05), 'skin', basis(X, hf, hu))
    if mine:
        m.loft([H(.015, .097, .112, -.012), H(.06, .102, .118, -.012)], 'my_band', 8)
        m.loft([H(.06, .096, .11, -.012), H(.12, .088, .10, -.02), H(.165, .045, .055, -.02)], 'my_cap', 8)
    else:
        m.loft([H(.00, .150, .175, -.01), H(.035, .128, .148, -.01), H(.10, .118, .135, -.01), H(.155, .085, .10, -.01), H(.18, .03, .04, -.01)], 'his_helmet', 10)
    # weapon and arms
    sh = {s: at(.44) + rt * (.205 * s) for s in (1, -1)}
    g = p['gun']
    if g == 'aim':  butt, d = at(.45) + rt * .12 + fw0 * .10, V((-.05, 1, .0 if not p.get('knee') else .0)).normalized()
    elif g == 'low': butt, d = at(.27) + rt * .20 + V((0, .08, 0)), V((-.25, 1, -.12)).normalized()
    else: butt, d = at(.10) + rt * .20 + fw * .20, (V((-.62, .22, .75))).normalized()
    gx = d.cross(Z).normalized(); gu = gx.cross(d); G = basis(gx, d, gu)
    if gun == 'rifle':
        m.box(butt + d * .14 - gu * .02, (.045, .30, .10), 'gun_wood', G, taper=.8)
        m.box(butt + d * .52, (.042, .52, .062), 'gun_wood', G)
        m.box(butt + d * .42 + gu * .035, (.036, .26, .04), 'gun', G)
        m.box(butt + d * .93 + gu * .012, (.026, .42, .026), 'gun', G)
        grip, fore = butt + d * .28, butt + d * .60
    elif gun == 'mg':
        m.box(butt + d * .13 - gu * .02, (.05, .28, .12), 'gun_wood', G, taper=.8)
        m.box(butt + d * .45, (.07, .40, .09), 'gun', G)
        m.loft([(butt + d * .62, gx, gu, .042, .042), (butt + d * 1.08, gx, gu, .036, .036)], 'gun', 6)
        m.loft([(butt + d * .47 - gu * .09 - gx * .035, d, gu, .10, .10), (butt + d * .47 - gu * .09 + gx * .035, d, gu, .10, .10)], 'gun', 8)
        grip, fore = butt + d * .28, butt + d * .66
    else:
        m.box(butt + d * .20, (.045, .40, .065), 'gun', G)
        m.box(butt + d * .52, (.03, .26, .03), 'gun', G)
        m.box(butt + d * .33 - gu * .12, (.03, .05, .20), 'gun', G)
        grip, fore = butt + d * .18, butt + d * .36
    for s, h in ((1, grip - gu * .05), (-1, fore - gu * .05)):
        el, ha = ik(sh[s], h, .29, .30, V((.55 * s, -.25, -1)))
        a, b = side_axes_fwd(sh[s], el); m.loft([(sh[s] + (sh[s] - el).normalized() * .05, a, b, .055, .055), (sh[s], a, b, .078, .08), (el, a, b, .058, .06)], cloth, 6)
        a, b = side_axes_fwd(el, ha); m.loft([(el, a, b, .06, .062), (ha, a, b, .042, .045)], cloth, 6)
        m.box(ha + (ha - el).normalized() * .03, (.075, .085, .08), 'my_glove' if mine else 'skin', G)
    return m


def basis(x, y, z): return Matrix((x, y, z)).transposed()

def side_axes_fwd(a, b):
    z = (b - a).normalized(); x = V((1, 0, 0)); x = (x - z * x.dot(z))
    x = x.normalized() if x.length > .1 else z.cross(V((0, 1, 0))).normalized()
    return x, z.cross(x)


def fallen(side):
    """Lies on his back, seen from above."""
    m = soldier(side, dict(ph=.94, lean=0, twist=.1, rf=(.2, .05, .02), lf=(-.12, .02, 0), gun='port', look=0))
    r = Matrix.Rotation(math.pi / 2, 4, 'X')
    m.v = [tuple(r @ V(p) + V((0, .9, .2))) for p in m.v]
    return m
