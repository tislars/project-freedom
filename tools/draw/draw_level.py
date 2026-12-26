"""Draws a level file: python tools/draw/draw_level.py village [--time night] [--out DIR] [--part x,y,w,h]
Without a name: every level that was changed since it was drawn.
Makes in game/view/mission/levels/<name>/: tiles of the level with its roofs on, a picture of each house cut open, the height of everything, and index.json.
--part draws only a piece, in metres of the picture, as part.png and part-open.png, to try something out."""
import argparse, json, math, shutil, subprocess, sys, tempfile, time
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage as nd
import level as L, things, ink
from camera import HEIGHTS, PPM, STEP, WORK, picture
from measure import Scene

TILE, EDGE = 1024, 48           # a tile, and what is drawn around it and thrown away, in pixels of the game
FADE = 2.0                      # metres past the edge of the level where the colour runs out
QUALITY = 92


def frame(level, meshes):
    """The picture's corner and size in pixels of the game. Wide enough for the paint to run out, and for what stands up at the north edge."""
    w, h = (v / 100 for v in L.size(level)); out = FADE + .1; xs, ys = zip(*(picture(x, y) for x in (0, w) for y in (0, h)))
    high = [picture(v[0], -v[1], v[2])[1] for m in meshes for v in m.v if v[2] > .2]; grid = lambda v: math.floor(v * PPM / 4) * 4
    x0, y0 = grid(min(xs) - out), grid(min(min(ys) - out, *high) - .2); return x0, y0, grid(max(xs) + out) - x0 + 4, grid(max(ys) + out) - y0 + 4


def ink_block(job):
    """In a process of its own. Returns colour and heights of a block, without its margin."""
    m, x0, y0, time_, lamps, walls, warm, size, x, y, w, h = job
    a, pos = ink.draw(m, x0, y0, time_, lamps=lamps, walls=walls, warm=warm)
    # Outside the level the paint runs out, and then the lines.
    d = np.maximum.reduce([-pos[..., 0], pos[..., 0] - size[0], pos[..., 1], -pos[..., 1] - size[1]]); d = d + .2 * ink.noise(d.shape, x0, y0, 70, 50)
    paper = ink.hx(ink.STYLES[time_]['col']['paper']); f = np.clip((d - .2) / (FADE - .8), 0, 1); f = (f * f * (3 - 2 * f))[..., None]; a = a * (1 - f) + paper * f
    e = EDGE; rgb = ink.shrink(a)[e:e + h, e:e + w].clip(0, 1)
    k = WORK // HEIGHTS; z = np.where(d > FADE, 0, pos[..., 2]); z = nd.maximum_filter(z[:z.shape[0] // k * k, :z.shape[1] // k * k].reshape(z.shape[0] // k, k, z.shape[1] // k, k).max((1, 3)), 3)
    q = e * HEIGHTS // PPM; z = z[q:q + h * HEIGHTS // PPM, q:q + w * HEIGHTS // PPM]
    return (rgb * 255 + .5).astype('u1'), (z / STEP + .5).clip(0, 254).astype('u1'), float(f[e:-e, e:-e].min())


def lit_windows(h):
    """Where the light of a house falls out: just outside each lit window, and how far (LEVELS.md)."""
    for v in h.get('windows', []):
        if v.get('lit'):
            a, s = v['at'], v['side']; x, y = {'n': (a, -6), 's': (a, h['d'] + 6), 'w': (-6, a), 'e': (h['w'] + 6, a)}[s]; yield (h['x'] + x) / 100, -(h['y'] + y) / 100, 2.9


class Drawer:
    def __init__(self, level, time_):
        self.level, self.time = level, time_; self.scene = Scene(); rest, houses = things.build(level)
        self.x0, self.y0, self.w, self.h = frame(level, [rest] + [m for pair in houses.values() for m in pair]); self.scene.add(rest); self.houses = {k: (self.scene.add(a), self.scene.add(b)) for k, (a, b) in houses.items()}
        self.extent = {k: a.v + b.v for k, (a, b) in houses.items()}
        self.lamps = [(t['x'] / 100, -t['y'] / 100, 5.2) for t in level.get('things', []) if t['kind'] == 'lamp'] + [q for h in level['houses'] for q in lit_windows(h)]
        flip = lambda p: (p[0] / 100, -p[1] / 100)
        self.walls = [(flip(a), flip(b)) for h in level['houses'] for a, b in L.sides(h).values()] + [(flip(a), flip(b)) for l in level.get('lines', []) if l['kind'] == 'wall' for a, b in L.line_pieces(l)]
        self.warm = [(h['x'] / 100, -(h['y'] + h['d']) / 100, (h['x'] + h['w']) / 100, -h['y'] / 100) for h in level['houses'] if any(v.get('lit') for v in h.get('windows', []))]
        self.open(None)

    def open(self, house):
        for k, (closed, opened) in self.houses.items():
            opened.hide_render = k != house; closed.hide_render = False; closed.visible_camera = k != house

    def measure(self, x, y, w, h, house=None):
        """Measures a block of the game's picture, with a margin. Inside an open house the sun shines as if it has no roof, outside it nothing changes."""
        e = EDGE; box = (self.x0 + x - e) * 3 // 2, (self.y0 + y - e) * 3 // 2, (w + 2 * e) * 3 // 2, (h + 2 * e) * 3 // 2
        self.open(house); m = self.scene.measure(*box)
        if house:
            q = next(v for v in self.level['houses'] if v['id'] == house); X, Y, Z = m['pos'][..., 0], -m['pos'][..., 1], m['pos'][..., 2]
            inside = (X > q['x'] / 100 - .02) & (X < (q['x'] + q['w']) / 100 + .02) & (Y > q['y'] / 100 - .02) & (Y < (q['y'] + q['d']) / 100 + .02)
            self.houses[house][0].hide_render = True; m['sun'] = np.where(inside, self.scene.sun(), m['sun']); self.open(None)
        return m, box

    def job(self, m, box, x, y, w, h):
        return m, box[0], box[1], self.time, self.lamps, self.walls, self.warm, [v / 100 for v in L.size(self.level)], x, y, w, h

    def where(self, house):
        """The block of the picture that a house takes, closed or open."""
        xy = [picture(v[0], -v[1], v[2]) for v in self.extent[house]]; xs, ys = zip(*xy); g = lambda v, up: (math.ceil if up else math.floor)(v / 4) * 4
        x0, y0 = g(min(xs) * PPM - self.x0 - 12, 0), g(min(ys) * PPM - self.y0 - 12, 0); return x0, y0, g(max(xs) * PPM - self.x0 + 12, 1) - x0, g(max(ys) * PPM - self.y0 + 12, 1) - y0


def changed(a, b):
    """Where the open house looks different, a little wider for the ink, soft at the edge."""
    d = np.zeros(a['sun'].shape, bool)
    for k in ('info', 'pos'): d |= (np.abs(a[k] - b[k]) > 2e-3).any(-1)
    d |= np.abs(a['sun'] - b['sun']) > .02
    d = nd.binary_dilation(nd.binary_opening(d, iterations=1), iterations=20); e = EDGE
    return ink.shrink(nd.gaussian_filter(d.astype('f'), 1.5))[e:-e, e:-e, 0].clip(0, 1)


def changed_levels():
    for f in sorted(L.LEVELS.glob('*.json')):
        index = L.ROOT / 'game/view/mission/levels' / f.stem / 'index.json'
        if not f.stem.startswith('test_') and (not index.exists() or json.loads(index.read_text())['hash'] != L.file_hash(f)): yield f.stem


def main():
    p = argparse.ArgumentParser(); p.add_argument('name', nargs='?'); p.add_argument('--time'); p.add_argument('--out'); p.add_argument('--part'); o = p.parse_args()
    if not o.name:
        for name in changed_levels(): subprocess.run([sys.executable, __file__, name], check=True)    # Blender starts afresh for each
        return
    level = L.load(o.name)
    began = time.time(); pool = ink.workers(); d = Drawer(level, o.time or level['time']); out = Path(o.out) if o.out else L.ROOT / 'game/view/mission/levels' / o.name; out.mkdir(parents=True, exist_ok=True)
    if o.part:
        x, y, w, h = (round(float(v) * PPM / 4) * 4 for v in o.part.split(',')); x -= d.x0; y -= d.y0; a = d.measure(x, y, w, h); Image.fromarray(ink_block(d.job(*a, x, y, w, h))[0]).save(out / 'part.png')
        for k in d.houses:
            hx, hy, hw, hh = d.where(k)
            if hx < x + w and hx + hw > x and hy < y + h and hy + hh > y:
                b = d.measure(x, y, w, h, k); Image.fromarray(ink_block(d.job(*b, x, y, w, h))[0]).save(out / f'part-{k}.png')
        print(f'{time.time() - began:.0f} s'); return
    target, out = out, Path(tempfile.mkdtemp())    # the old pictures stay until the new ones are complete
    ratio = PPM // HEIGHTS; heights = np.zeros((d.h // ratio, d.w // ratio), 'u1'); tiles, houses, futures = [], [], []; pixels = 0
    save = lambda im, f: im.save(out / f, quality=QUALITY, method=6, exact=True)
    with pool:
        def finish(kind, args, f):
            nonlocal pixels
            rgb, z, blank = f.result(); x, y, w, h = args[:4]
            if kind == 'tile':
                heights[y // ratio:(y + h) // ratio, x // ratio:(x + w) // ratio] = z
                if blank >= .999: return
                name = f'{x // TILE}-{y // TILE}.webp'; save(Image.fromarray(rgb), name); tiles.append(dict(file=name, x=x, y=y, w=w, h=h))
            else:
                house, mask = args[4:]; name = f'open-{house}.webp'; save(Image.fromarray(np.dstack([rgb, (mask * 255 + .5).astype('u1')])), name)
                small = mask[:h // ratio * ratio, :w // ratio * ratio].reshape(h // ratio, ratio, w // ratio, ratio).max((1, 3)) > .3
                Image.fromarray(np.dstack([z, small.astype('u1') * 255]), 'LA').save(out / f'open-{house}-height.png', optimize=True); houses.append(dict(id=house, file=name, height=f'open-{house}-height.png', x=x, y=y, w=w, h=h))
            pixels += w * h
        def push(kind, args, job):
            futures.append((kind, args, pool.submit(ink_block, job)))
            while len(futures) > 3: finish(*futures.pop(0))    # not everything in memory at once
        for y in range(0, d.h, TILE):
            for x in range(0, d.w, TILE):
                w, h = min(TILE, d.w - x), min(TILE, d.h - y); push('tile', (x, y, w, h), d.job(*d.measure(x, y, w, h), x, y, w, h))
        for k in d.houses:
            x, y, w, h = d.where(k); a, box = d.measure(x, y, w, h); b, _ = d.measure(x, y, w, h, k); push('house', (x, y, w, h, k, changed(a, b)), d.job(b, box, x, y, w, h))
        while futures: finish(*futures.pop(0))
    Image.fromarray(heights).save(out / 'height.png', optimize=True)
    # Where the south edge of a house touches the ground decides which open house is drawn over which.
    houses.sort(key=lambda q: q['y'] + q['h'])
    index = dict(level=o.name, hash=level['hash'], time=d.time, ppm=PPM, x=d.x0, y=d.y0, w=d.w, h=d.h, height=dict(file='height.png', ppm=HEIGHTS, step=STEP), tiles=tiles, houses=houses)
    (out / 'index.json').write_text(json.dumps(index, indent=1) + '\n')
    for f in target.iterdir():
        if f.suffix != '.import' and not (out / f.name).exists(): f.unlink()
    for f in out.iterdir(): shutil.copy(f, target / f.name)
    shutil.rmtree(out); settings(target)
    print(f"{o.name}, {d.time}: {len(tiles)} tiles and {len(houses)} houses, {pixels / 1e6:.0f} million pixels, {sum(f.stat().st_size for f in target.iterdir()) / 1e6:.1f} MB, {time.time() - began:.0f} s")


IMPORT = '[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]\n\ncompress/mode={mode}\ncompress/high_quality={fine}\nmipmaps/generate={mips}\nprocess/fix_alpha_border=false\ndetect_3d/compress_to=0\n'

def settings(out):
    """Tells Godot how to keep the pictures: colour compressed for the graphics chip, heights exactly as they are."""
    for f in out.iterdir():
        if f.suffix == '.webp': text = IMPORT.format(mode=2, fine='true', mips='true')
        elif f.suffix == '.png': text = IMPORT.format(mode=0, fine='false', mips='false')
        else: continue
        note = f.with_name(f.name + '.import')    # an existing one keeps the name Godot gave the picture
        if not note.exists() or f"compress/mode={2 if f.suffix == '.webp' else 0}" not in note.read_text(): note.write_text(text)
    for note in out.glob('*.import'):
        if not note.with_suffix('').exists(): note.unlink()


if __name__ == '__main__': main()
