"""Pen and watercolour by day, chalk at night (ADR-064): ink over what measure.py saw. The same hand as docs/mockups/source/sketch/draw.py at tag v0.9.
A picture is drawn in blocks. All chance depends on the place in the whole picture, so neighbours fit."""
import math, multiprocessing, numpy as np
from concurrent.futures import ProcessPoolExecutor
from functools import lru_cache
from PIL import Image
from scipy import ndimage as nd
from camera import BACK, FIGURES, PPM, WORK
from measure import CLASSES as C

S = WORK / 80    # the sketch was tuned at 80 pixels per metre
hx = lambda h: np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)], 'f') / 255
DAY = dict(ink='#33291f', hatch=(14, 1.9), hatched=.5, line=(2.2, 4.4), strong=.94, col=dict(
    none='#C9C79C', paper='#C9C79C', road='#E6D6B0', path='#D8CA9E', yard='#D6C294', field='#BBA377', water='#93ABA9', wall='#EBDFC4', roof='#B0966F', roof2='#8E8878', wood='#B4925F', stone='#C5BDA8',
    leaf='#8E9A62', corn='#D3B565', floor='#C8A878', dark='#2A2724', canvas='#99997A', bank='#C7B78F', white='#EFE4CC', ink='#2A2724', door='#93663A', window='#39424A', flash='#F6D27A', lamp='#2A2724', brick='#BE8A68', beak='#D9812F', grey='#A39B8B',
    blue='#24528F', blue_dark='#183B69', red='#D64A36', red_dark='#A93122'))
NIGHT = dict(ink='#D8CDB4', hatch=(13, 2.2), hatched=.42, line=(2.4, 4.8), strong=.88, col=dict(
    none='#35322d', paper='#35322d', road='#4a453d', path='#443f37', yard='#433d34', field='#3a352b', water='#2a3336', wall='#5b5549', roof='#403b34', roof2='#38342e', wood='#4a443a', stone='#524c41',
    leaf='#3a3a2f', corn='#4d4634', floor='#5a5344', dark='#171512', canvas='#443f36', bank='#48433a', white='#d8cdb4', ink='#171512', door='#7a5a38', window='#1c1f22', flash='#F6D27A', lamp='#F6D27A', brick='#54402f', beak='#7a5a38', grey='#5b5549',
    blue='#74B3EF', blue_dark='#4A8CCB', red='#D0402F', red_dark='#9C2A1E'))
STYLES = dict(day=DAY, night=NIGHT)


def workers():
    """Two processes that draw while Blender measures. They must start before Blender does."""
    pool = ProcessPoolExecutor(2, multiprocessing.get_context('fork')); pool.submit(int).result(); return pool


@lru_cache(None)
def field(sig, seed):
    """A soft random landscape that repeats, but not within a level."""
    f = max(1, int(sig / 3)); n = 384 if f > 12 else 1024
    q = nd.gaussian_filter(np.random.default_rng(seed).normal(size=(n, n)), sig / f, mode='wrap'); return f, (q / q.std()).astype('f')


def noise(shape, x0, y0, sig, seed):
    f, g = field(round(sig, 3), seed); n = len(g)
    u, v = (np.arange(shape[1]) + x0) / f, (np.arange(shape[0]) + y0) / f; i, j = np.floor(u).astype(int), np.floor(v).astype(int); a, b = (u - i).astype('f'), (v - j).astype('f')[:, None]
    rows = g[j % n] * (1 - b) + g[(j + 1) % n] * b
    return rows[:, i % n] * (1 - a) + rows[:, (i + 1) % n] * a


def differs(a, t=1e-4):
    d = np.zeros(a.shape, bool); q = np.abs(np.diff(a, axis=0)) > t; d[1:] |= q; d[:-1] |= q; q = np.abs(np.diff(a, axis=1)) > t; d[:, 1:] |= q; d[:, :-1] |= q; return d


def lamplight(pos, lamps, walls):
    """Two rings of light round each lamp and in front of each lit window, that stop at walls. A lamp is x, y and how far it reaches."""
    glow = np.zeros(pos.shape[:2], 'f'); X, Y = pos[..., 0], pos[..., 1]
    for x, y, far in lamps:
        d = np.hypot(X - x, Y - y); near = d < far
        if not near.any(): continue
        turn = np.linspace(-math.pi, math.pi, 1441); limit = np.full(len(turn), 99.)
        for (ax, ay), (bx, by) in walls:
            dx, dy = np.cos(turn), np.sin(turn); ex, ey = bx - ax, by - ay; det = dx * -ey + dy * ex
            det = np.where(np.abs(det) < 1e-9, 1e-9, det); fx, fy = ax - x, ay - y
            t = (fx * -ey + fy * ex) / det; s = (dx * fy - dy * fx) / det
            limit = np.where((t > 0) & (s >= 0) & (s <= 1), np.minimum(limit, t), limit)
        q = np.where(near & (d < np.interp(np.arctan2(Y - y, X - x), turn, limit) + .02), d, 99)
        glow = np.maximum(glow, (q < far) * .5 + (q < far * .56) * .5)
    return glow


def draw(m, x0, y0, time, figure=False, lamps=(), walls=(), warm=()):
    """Colour of a block, and the places after the hand has shaken. For a figure: itself and its shadow, each with alpha. `warm`: rectangles of rooms with a light on."""
    P = STYLES[time]; night = time == 'night'; sun = m['sun']; shape = H, W = sun.shape
    N = lambda sig, seed: noise(shape, x0, y0, sig * S, seed)
    Y, X = np.mgrid[y0:y0 + H, x0:x0 + W].astype('f')
    # The hand is never quite steady.
    wob = (1.0 if figure else 1.5) * S
    dx, dy = (N(26, a) * wob + N(7, b) * wob * .35 for a, b in ((1, 2), (3, 4)))
    at = np.clip((Y - y0 + dy).round().astype(int), 0, H - 1), np.clip((X - x0 + dx).round().astype(int), 0, W - 1)
    info, nor, pos, sun = (q[at] for q in (m['info'], m['nor'], m['pos'], sun))
    cl = info[..., 0].astype(int); second = info[..., 0] - cl > .4; is_ = lambda *n: np.isin(cl, [C.index(q) for q in n])
    person = is_('blue', 'blue_dark', 'red', 'red_dark'); flat = is_('paper', 'road', 'path', 'yard', 'field', 'water', 'none'); rnd = info[..., 2] > .5; leaf = is_('leaf')

    # Ink lines: where a part, a side or a kind of thing ends. Heavier where something else lies far behind.
    code = np.where(rnd, 0, np.round(nor[..., 0] * 7) * 31 + np.round(nor[..., 1] * 7) * 7 + np.round(nor[..., 2] * 7)) * .013 + info[..., 1] * 97 + info[..., 0] * 3.1
    edge = differs(code); heavy = differs(pos @ np.array(BACK, 'f'), .9) & edge
    def pen(mask, w, seed): return np.clip((w * S / 2 * (1 + .22 * N(40, seed))) - nd.distance_transform_edt(~mask) + .9, 0, 1) if mask.any() else np.zeros(shape, 'f')
    lw, hw = P['line']; fig = nd.minimum_filter((rnd & ~leaf).astype('u1'), 5) > 0      # inside a figure only a thin line
    line = np.maximum(pen(edge & ~fig, lw, 5), np.maximum(pen(edge & fig, lw * .30, 5) * .7, pen(heavy & ~fig, hw, 6)))
    line = np.where(nd.minimum_filter(flat.astype('u1'), 3) > 0, line * .55, line)
    line = np.where(nd.binary_dilation(is_('flash'), iterations=max(1, int(3 * S))), 0, line)
    if figure: line = np.where(nd.minimum_filter((cl == 0).astype('u1'), 3) > 0, 0, line)

    # Colour. Every roof, tree and crate has its own mix of paint.
    col = np.stack([hx(P['col'][n]) for n in C])[cl]
    own = is_('roof', 'roof2', 'leaf', 'corn', 'wood', 'stone', 'canvas', 'brick'); k = (.10 if night else .085) * np.sin(info[..., 1] * 977) * own
    col = np.clip(col * (1 + k[..., None] * np.array([1.25, 1, .55], 'f')), 0, 1)
    if night: col[is_('window') & second] = hx('#F0C163')
    col[is_('floor') & second] *= .6 if night else .45
    col[is_('field') & second] *= .75 if night else .72
    col[is_('water') & second] = hx('#8a958f' if night else '#5f6f70')
    lit = sun > .02; up = nor[..., 2]; shade = (~lit).astype('f'); shade[leaf] = np.clip((.30 - sun[leaf]) / .02, 0, 1); east = (nor[..., 0] > .5) & ~rnd
    b = N(60, 7) * .035 + N(14, 8) * .012
    if not night:
        soak = np.exp(-nd.distance_transform_edt(~edge) / (9 * S)) if edge.any() else np.zeros(shape, 'f'); col = col * (1 + b * 1.4 - .11 * soak * ~person)[..., None]
        r = (np.clip((N(110, 9) - .9) * .5, 0, .28) * is_('paper', 'leaf'))[..., None]; col = col * (1 - r) + hx('#A8A866') * r
        sh = nd.gaussian_filter(np.where(leaf, np.clip((.55 - sun) / .5, 0, 1), shade).astype('f'), 1.6 * S)[..., None]; col = col * (1 - .46 * sh) + hx('#4f5568') * .46 * sh * col
        col = np.where(((up < .3) & lit & ~rnd)[..., None], col * .93, col)
    else:
        col = col * (1 + b * .6)[..., None]
        if not figure:
            glow = lamplight(pos, lamps, walls)
            for a0, b0, a1, b1 in warm: glow = np.maximum(glow, .55 * ((pos[..., 0] > a0) & (pos[..., 0] < a1) & (pos[..., 1] > b0) & (pos[..., 1] < b1)))
            glow = glow * ((pos[..., 2] < 2.4) & (up > .9)); col = col * (1 + .55 * glow[..., None]) + hx('#6b5a30') * (.22 * glow[..., None])
        col = np.where(((shade > .5) & ~person & ~is_('dark'))[..., None], col * .72, col)

    # Hatching in the shade. At night a second time across, on sides turned away.
    def hatch(sp, w, ang, seed):
        u = (X * math.cos(ang) + Y * math.sin(ang) + N(50, seed) * 1.6 * S) / (sp * S); return np.clip(w * S / 2 * (1 + .30 * N(18, seed + 1)) - np.abs(u - np.round(u)) * sp * S + .5, 0, 1)
    h = hatch(*P['hatch'], math.radians(57), 20); t = shade * h
    if night: t = np.maximum(t, np.where(east | (leaf & (sun < .10)), hatch(*P['hatch'], math.radians(-33), 22), 0))
    t = (t * ~(person | is_('dark', 'ink', 'window', 'flash', 'lamp')) * P['hatched'])[..., None]
    a = col * (1 - t) + hx('#0e0c0a' if night else P['ink']) * t
    q = (line * P['strong'])[..., None]; a = np.clip(a * (1 - q) + hx(P['ink']) * q, 0, 1)
    if not figure: return np.clip(a * (1 + .012 * N(90, 33)[..., None]), 0, 1).astype('f'), pos
    # A loose figure keeps only itself, and apart from that its shadow. Under him the shadow goes on, so no light gap shows.
    body = np.maximum((cl != 0).astype('f'), line); cast = ((cl == 0) & ~lit) * ((.28 if night else .30) + .3 * h)
    under = nd.distance_transform_edt(cl != 0, return_distances=False, return_indices=True); cast = np.where(body > 0, cast[tuple(under)], cast)
    return np.dstack([a * body[..., None], body]).astype('f'), np.dstack([np.broadcast_to(hx('#0e0c0a' if night else '#4a4438'), (H, W, 3)) * cast[..., None], cast]).astype('f')


def shrink(a, how=Image.LANCZOS, ppm=PPM):
    """From working pixels to pixels of the game."""
    h, w = a.shape[:2]; size = round(w * ppm / WORK), round(h * ppm / WORK); a = a[..., None] if a.ndim == 2 else a
    return np.dstack([np.asarray(Image.fromarray(a[..., i]).resize(size, how)) for i in range(a.shape[2])])


def cut_out(m, time, foot):
    """A figure and his shadow in half as many pixels, each with the place of his feet in it."""
    out = []
    for a, half in zip(draw(m, 0, 0, time, figure=True), (1, 2)):
        a = shrink(a, Image.BOX, FIGURES / half).clip(0, 1)
        ys, xs = np.nonzero(a[..., 3] > .04); x, y, x1, y1 = xs.min(), ys.min(), xs.max() + 1, ys.max() + 1
        assert x > 0 and y > 0 and x1 < a.shape[1] and y1 < a.shape[0], f'a figure does not fit in its cell: {x, y, x1, y1} of {a.shape}'
        a = a[y:y1, x:x1]; a[..., :3] /= np.maximum(a[..., 3:], 1e-3); out.append(((a.clip(0, 1) * 255 + .5).astype('u1'), int(foot[0] // half - x), int(foot[1] // half - y)))
    return out
