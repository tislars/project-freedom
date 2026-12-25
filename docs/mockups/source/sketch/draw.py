"""python draw.py <maps.npz> <style> <out.png> [sprites]  : ink over the measured scene. Works at 1.5x and shrinks at the end."""
import sys, math, numpy as np
from PIL import Image
from scipy import ndimage as nd
import json, os
src, STY, OUT = sys.argv[1:4]; SPR = len(sys.argv) > 4
z = np.load(src); info, pos, nor, sun = z['info'], z['pos'], z['nor'], z['sun'][..., 0]; H, WW = sun.shape
S = (WW / 3840) if not SPR else float(sys.argv[4]) / 1
SHEET = bool(os.environ.get('SHEET')); S *= 48 / 21 if SHEET else 1; C = ['none', 'paper', 'road', 'water', 'wall', 'roof', 'roof2', 'wood', 'stone', 'leaf', 'corn', 'floor', 'dark', 'canvas', 'blue', 'blue_dark', 'red', 'red_dark', 'white', 'ink', 'bank', 'door', 'window', 'flash', 'lamp']
hx = lambda h: np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)], 'f') / 255
base = dict(paper='#EFE6D2', road='#F8F2E4', water='#C3D0CF', wall='#F4EDDC', roof='#DDCDB2', roof2='#CDBD9F', wood='#D8C9AB', stone='#E9DFC9', leaf='#D9D4B4', corn='#DCCB9E', floor='#F1E8D3', dark='#2A2724', canvas='#D3C8AE', blue='#2A6DB5', blue_dark='#1C4F88', red='#C8392A', red_dark='#962619', white='#F8F2E4', ink='#2A2724', bank='#E4D9C0', none='#EFE6D2', door='#93663A', window='#39424A', flash='#F6D27A', lamp='#2A2724')
STYLES = {
    # 1: Lars's sketch, calmer: hatching only where it is dark, heavy outlines round things
    'sketch': dict(ink='#2A2724', line=(2.7, 5.6), hatch=(13, 2.6), cross=True, side=False, wash=.10, grain=.022, col={}),
    # 2: the same pen, with thinned watercolour in the colours of the old painted map
    'wash': dict(ink='#33291f', line=(2.2, 4.4), hatch=(14, 1.9), cross=False, side=False, wash=1., grain=.03, col=dict(paper='#C9C79C', road='#E6D6B0', water='#93ABA9', wall='#EBDFC4', roof='#B0966F', roof2='#8E8878', wood='#B4925F', stone='#C5BDA8', leaf='#8E9A62', corn='#D3B565', floor='#C8A878', canvas='#99997A', bank='#C7B78F', white='#EFE4CC')),
    # 3: printed staff map: tints, dots for shade, height lines and the hexes of the game
    'map': dict(ink='#3a332b', line=(2.4, 5.0), hatch=None, cross=False, side=False, wash=.0, grain=.014, map=True, col=dict(paper='#E3DDBF', road='#F6EFD9', water='#B4C6C4', wall='#F3EBD5', roof='#CDB391', roof2='#B7A88C', wood='#D2BD92', stone='#DDD2B7', leaf='#B4BC8C', corn='#E0CE95', floor='#EADDBF', canvas='#BDB694', bank='#D2C5A1')),
    # 4: chalk on dark paper, for the night
    'night': dict(ink='#D8CDB4', line=(2.4, 4.8), hatch=(13, 2.2), cross=True, side=False, wash=.10, grain=.03, night=True, col=dict(paper='#35322d', road='#4a453d', water='#2a3336', wall='#5b5549', roof='#403b34', roof2='#38342e', wood='#4a443a', stone='#524c41', leaf='#3a3a2f', corn='#4d4634', floor='#5a5344', dark='#171512', canvas='#443f36', bank='#48433a', door='#7a5a38', window='#1c1f22', flash='#F6D27A', lamp='#F6D27A', white='#d8cdb4', none='#35322d', ink='#171512', blue='#4f95dc', blue_dark='#2f6bab', red='#d94a38', red_dark='#a32e22')),
}
for q in ('wash',): STYLES[q]['col'].update(blue='#24528F', blue_dark='#183B69', red='#D64A36', red_dark='#A93122')
STYLES['night']['col'].update(blue='#74B3EF', blue_dark='#4A8CCB', red='#D0402F', red_dark='#9C2A1E')
P = STYLES[STY]; pal = {**base, **P['col']}; night = P.get('night')
g = np.random.default_rng(11)
def noise(sig, seed): f = max(1, int(sig / 3)); q = nd.gaussian_filter(np.random.default_rng(seed).normal(size=(H // f + 8, WW // f + 8)), sig / f); q = nd.zoom(q / q.std(), f, order=1)[:H, :WW]; return q
Y, X = np.mgrid[0:H, 0:WW].astype('f')

# The hand is never quite steady.
wob = 1.5 * S if not SPR else 1.0 * S
dx = (noise(26 * S, 1) * wob + noise(7 * S, 2) * wob * .35); dy = (noise(26 * S, 3) * wob + noise(7 * S, 4) * wob * .35)
take = lambda a: a[np.clip((Y + dy).round().astype(int), 0, H - 1), np.clip((X + dx).round().astype(int), 0, WW - 1)]
raw_cls = info[..., 0]; info, nor, pos_w, sun = take(info), take(nor), take(pos), take(sun)
cl = info[..., 0].astype(int); fr = info[..., 0] - cl; is_ = lambda *n: np.isin(cl, [C.index(q) for q in n])
person = is_('blue', 'blue_dark', 'red', 'red_dark') ; ground = is_('paper', 'road', 'water', 'none')
rnd = info[..., 2] > .5

# ink lines: where a part, a side or a kind of thing ends
code = np.where(rnd, 0, np.round(nor[..., 0] * 7) * 31 + np.round(nor[..., 1] * 7) * 7 + np.round(nor[..., 2] * 7)) * .013 + info[..., 1] * 97 + info[..., 0] * 3.1
def differs(a, t=1e-4): d = np.zeros((H, WW), bool); q = np.abs(np.diff(a, axis=0)) > t; d[1:] |= q; d[:-1] |= q; q = np.abs(np.diff(a, axis=1)) > t; d[:, 1:] |= q; d[:, :-1] |= q; return d
edge = differs(code)
# far behind: the outline of a thing, drawn heavier
VIEW = np.array([math.sin(math.radians(35)) * math.cos(math.radians(50)), -math.cos(math.radians(35)) * math.cos(math.radians(50)), math.sin(math.radians(50))]); dep = pos_w @ VIEW.astype('f'); heavy = differs(dep, .9) & edge
def pen(mask, w, seed):
    d = nd.distance_transform_edt(~mask); return np.clip((w * S / 2 * (1 + .22 * noise(40 * S, seed))) - d + .9, 0, 1)
lw, hw = P['line']; k = .80 if SPR else 1; fig = nd.minimum_filter((rnd & ~is_('leaf')).astype('u1'), 5) > 0      # inside a figure only a thin line
line = np.maximum(pen(edge & ~fig, lw * k, 5), np.maximum(pen(edge & fig, lw * .30, 5) * .7, pen(heavy & ~fig, hw * k, 6)))
soft = is_('road', 'paper') & ~heavy; quiet = nd.minimum_filter(ground.astype('u1'), 3) > 0; line = np.where(quiet, line * .55, line)
line = np.where(nd.binary_dilation(is_('flash'), iterations=max(1, int(3 * S))), 0, line)
if SPR: line = np.where(nd.minimum_filter((cl == 0).astype('u1'), 3) > 0, 0, line)

# colour
col = np.zeros((H, WW, 3), 'f')
for i, n in enumerate(C): col[cl == i] = hx(pal[n])
if STY in ('wash', 'night'):
    # every roof, tree and crate its own mix of paint
    v = np.sin(info[..., 1] * 977); own = is_('roof', 'roof2', 'leaf', 'corn', 'wood', 'stone', 'canvas'); k = (.085 if STY == 'wash' else .10) * v * own
    col = np.clip(col * (1 + k[..., None] * np.array([1.25, 1, .55], 'f')), 0, 1)
if night: col[is_('window') & (np.sin(info[..., 1] * 5531) > .35)] = hx('#F0C163')
col[(cl == C.index('floor')) & (fr > .4)] *= .45 if not night else .6
if (cl == C.index('water')).any(): col[(cl == C.index('water')) & (fr > .4)] = hx('#5f6f70' if not night else '#8a958f')
lit = (sun > .02); nl = np.where(rnd, sun, sun); up = nor[..., 2]
shade = np.zeros((H, WW), 'f'); shade[~lit] = 1; leaf = is_('leaf'); shade[leaf] = np.clip((.30 - sun[leaf]) / .02, 0, 1)
side = (up < .3) & lit & ~rnd                      # sides that get glancing light
east = (nor[..., 0] > .5) & ~rnd                    # sides turned away from the sun
if P['wash']:
    b = noise(60 * S, 7) * .035 + noise(14 * S, 8) * .012
    if STY == 'wash':
        soak = np.exp(-nd.distance_transform_edt(~edge) / (9 * S)); col *= (1 + b * 1.4 - .11 * soak * ~person)[..., None]
        r = np.clip((noise(110 * S, 9) - .9) * .5, 0, .28)[..., None] * is_('paper', 'leaf')[..., None]; col = col * (1 - r) + hx('#A8A866') * r
        sh = nd.gaussian_filter(np.where(leaf, np.clip((.55 - sun) / .5, 0, 1), shade), 1.6 * S); col = col * (1 - .46 * sh[..., None]) + hx('#4f5568') * .46 * sh[..., None] * col
        col = np.where(side[..., None], col * .93, col)
    else: col *= (1 + b * .6)[..., None]
if night:
    glow = np.zeros((H, WW), 'f')
    if not SPR and not SHEET:
        from cones import seen
        for x, y in json.load(open('lamps.json')): q = np.hypot(pos_w[..., 0] - x, pos_w[..., 1] - y); q = np.where(seen(pos_w, x, y, z['solid']), q, 99); glow = np.maximum(glow, (q < 5.2) * .5 + (q < 2.9) * .5)
    glow *= ~person & (pos_w[..., 2] < 2.4) & (up > .9); col = col * (1 + .55 * glow[..., None]) + hx('#6b5a30') * (.22 * glow[..., None]); col = np.where(((shade > .5) & ~person & ~is_('dark'))[..., None], col * .72, col)

# hatching
a = col; inkc = hx(P['ink'])
def hatch(sp, w, ang, seed):
    u = (X * math.cos(ang) + Y * math.sin(ang) + noise(50 * S, seed) * 1.6 * S) / (sp * S); d = np.abs(u - np.round(u)) * sp * S; return np.clip(w * S / 2 * (1 + .30 * noise(18 * S, seed + 1)) - d + .5, 0, 1)
no = person | is_('dark', 'ink', 'white', 'window', 'flash', 'lamp') & (cl != C.index('white'))
if P['hatch']:
    sp, w = P['hatch']; A, B = math.radians(57), math.radians(-33); h1 = hatch(sp, w, A, 20); h2 = hatch(sp, w, B, 22)
    t = shade * h1
    if P['cross']: t = np.maximum(t, np.where(east | (leaf & (sun < .10)), h2, 0))
    if STY == 'sketch': t = np.maximum(t, side * hatch(sp * 1.55, w * .55, A, 24) * .7)
    t *= ~no; f = .85 if STY == 'sketch' else .5 if STY == 'wash' else .42
    a = a * (1 - (t * f)[..., None]) + (hx('#0e0c0a') if night else inkc) * (t * f)[..., None]
if P.get('map'):
    # printed shade: a screen of brown dots
    c = 11 * S; u, v = (X + Y) / 1.414 / c, (X - Y) / 1.414 / c; r = np.hypot(u - np.round(u), v - np.round(v)) * c; tone = np.where(leaf, np.clip((.75 - sun) * .75, 0, .62), shade * .60 + side * .16) * ~no
    d = np.clip(np.sqrt(tone / math.pi) * c * 1.05 - r + .5, 0, 1) * (tone > .02); a = a * (1 - .72 * d[..., None]) + hx('#6e5a45') * .72 * d[..., None]
    if not SPR:
        gx, gy = pos_w[..., 0], pos_w[..., 1]; hgt = np.sin(gx * .11 + 1) * 2.2 + np.sin(gy * .14 - gx * .05) * 2.4 + np.sin(gx * .05 + gy * .07) * 2; q = np.abs(hgt * 1.25 - np.round(hgt * 1.25)); gr = np.hypot(*np.gradient(hgt * 1.25)); e = np.clip(1.4 * S - q / np.maximum(gr, 1e-4) + .5, 0, 1) * is_('paper'); a = a * (1 - .5 * e[..., None]) + hx('#a8713f') * .5 * e[..., None]
        s_ = 1.6 / math.sqrt(3); qx, qy = gx / 1.6, gy / (s_ * 1.5)      # hexes of 1.6 metres
        best = np.full((H, WW), 9., 'f'); sec = best.copy()
        for o in (0, 1):
            for ddx in (0, 1):
                ry = np.floor(qy) + o; cxx = np.floor(qx - .5 * (ry % 2)) + ddx + .5 * (ry % 2); dd = np.hypot(gx - cxx * 1.6, gy - ry * s_ * 1.5); m_ = dd < best; sec = np.where(m_, best, np.minimum(sec, dd)); best = np.where(m_, dd, best)
        hexl = np.clip(1.3 * S - (sec - best) * 80 * S * .5 + .3, 0, 1) * is_('road', 'paper', 'floor') * .22; a = a * (1 - hexl[..., None]) + inkc * hexl[..., None]

# their sight: red dots that shrink with distance; large where he sees you, small where he only notices
if not SPR and not SHEET:
    from cones import cone
    for gd in json.load(open('guards.json')):
        if gd[4] <= 0 or gd[5]: continue
        t = cone(pos_w, gd, z['solid']) * is_('paper', 'road', 'floor')
        c = 12.5 * S; u, v = (X + Y) / 1.414 / c, (X - Y) / 1.414 / c; r = np.hypot(u - np.round(u), v - np.round(v)) * c; d = np.clip(t * c - r + .5, 0, 1) * (t > 0)
        a = a * (1 - d[..., None]) + hx(pal['red']) * d[..., None]
a = a * (1 - line[..., None] * (.94 if not night else .88)) + inkc * line[..., None] * (.94 if not night else .88)
if night and not SPR: pass
if SHEET: gr = nd.gaussian_filter(g.normal(size=(H, WW)), 1.2); a = a * (1 + .02 * (gr / gr.std())[..., None])
elif not SPR:
    # yours: a ring, and the path that is being shown
    from cones import to_px
    for i, (x, y, on) in enumerate(json.load(open('men.json'))):
        if on: continue
        px, py = to_px(x, y, WW, H); q = np.hypot(X - px + dx, (Y - py + dy) / .766); R = 48 * S * 1.35; l = np.clip(2.6 * S * (1 + .15 * noise(30 * S, 60)) - np.abs(q - R) + .5, 0, 1) * (ground | is_('floor')); a = a * (1 - l[..., None]) + hx(pal['blue']) * l[..., None]
    gr = nd.gaussian_filter(g.normal(size=(H, WW)), 1.2 * S); gr /= gr.std(); a = a * (1 + P['grain'] * gr[..., None] + .012 * noise(90 * S, 33)[..., None])
a = np.clip(a, 0, 1)
if SPR:
    body = np.maximum((cl != 0).astype('f'), line); cast = (cl == 0) & ~lit; h = hatch(*(P['hatch'] or (13, 2.4)), math.radians(57), 20) if P['hatch'] else None
    if h is None: c = 11 * S; u, v = (X + Y) / 1.414 / c, (X - Y) / 1.414 / c; h = np.clip(.44 * c * 1.05 - np.hypot(u - np.round(u), v - np.round(v)) * c + .5, 0, 1) * .72
    sa = cast * (h * (.85 if STY in ('sketch', 'map') else .5) if not STY == 'wash' else .30 + .3 * h); al = body + (1 - body) * sa; shc = hx('#0e0c0a') if night else hx('#6e5a45') if STY == 'map' else inkc if STY == 'sketch' else hx('#4a4438')
    if night: sa = cast * (.28 + .3 * h); al = body + (1 - body) * sa
    a = (a * body[..., None] + shc * ((1 - body) * sa)[..., None]); pre = np.dstack([a, al]); im = [Image.fromarray(pre[..., i]).resize((round(WW / 1.5), round(H / 1.5)), Image.BOX) for i in range(4)]; q = np.dstack([np.asarray(i) for i in im]); q[..., :3] /= np.maximum(q[..., 3:], 1e-3); Image.fromarray((q.clip(0, 1) * 255).astype('u1'), 'RGBA').save(OUT)
else: Image.fromarray((a * 255).astype('u1')).resize((round(WW / 1.5), round(H / 1.5)), Image.LANCZOS).save(OUT)
