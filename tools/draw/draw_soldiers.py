"""Draws the sheets of soldiers: python tools/draw/draw_soldiers.py [--kinds rifleman,scout] [--sides ours,enemy] [--times day,night] [--out DIR]
Every pose in six directions, with its shadow on the ground. Next to the sheets comes soldiers.json, with the place of each frame and of the feet in it."""
import argparse, json, math, time
from pathlib import Path
import numpy as np
from PIL import Image
import ink, level as L
from camera import FIGURES, RIGHT, TILT, UP, picture
from draw_level import settings
from measure import SUN, Scene
from shapes import Mesh
from soldier import FRAMES, TYPES, coloured, leads, soldier
from tank import TANK, tank

ROOM = 20                    # pixels around a figure and its shadow, while drawing
LONG, WIDE = 6000, 2048      # how much is measured in one go, and the width of a sheet
NEVER = {('enemy', 'scout'), ('enemy', 'engineer'), ('ours', 'old_hand'), ('ours', 'officer'), ('ours', 'tank'), ('ours', 'handler')}    # no mission has them, and each sheet adds to the app
BY_DAY = {'officer', 'tank', 'handler'}    # all their missions are by day
ORDER = ['stand', 'crouch', 'walk', 'sneak', 'aim', 'shoot', 'throw', 'hit', 'strike', 'work', 'pinned', 'down', 'fallen']


def frames(kind): return TANK if kind == 'tank' else {q: FRAMES[q] for q in TYPES[kind].get('poses', ORDER)}


def extent(mesh):
    """What a figure and its shadow take up around his feet, in tens of pixels, so all sizes stay whole: left, up, right, down."""
    sun = SUN.x / SUN.z, SUN.y / SUN.z; spots = [picture(x, -y, z) for x, y, z in mesh.v] + [picture(x - sun[0] * z, -(y - sun[1] * z)) for x, y, z in mesh.v]
    xs, ys = zip(*spots); return tuple(math.ceil(v * FIGURES / 10) * 10 + ROOM for v in (-min(xs), -min(ys), max(xs), max(ys)))


def pack(frames):
    """Puts the cut-outs in rows, the tallest first."""
    x = y = tall = 0; places = {}
    for key, (im, fx, fy) in sorted(frames.items(), key=lambda q: -q[1][0].shape[0]):
        h, w = im.shape[:2]
        if x + w > WIDE: x, y, tall = 0, y + tall + 4, 0
        places[key] = x, y, w, h, fx, fy; x += w + 4; tall = max(tall, h)
    return places, y + tall


def bleed(sheet):
    """Gives the empty pixels the colour of their nearest neighbour, so no black creeps in when the sheet is made smaller."""
    from scipy import ndimage as nd
    i = nd.distance_transform_edt(sheet[..., 3] < 8, return_distances=False, return_indices=True); sheet[..., :3] = sheet[..., :3][tuple(i)]; return sheet


def main():
    p = argparse.ArgumentParser(); p.add_argument('--kinds', default=','.join([*TYPES, 'tank'])); p.add_argument('--sides', default='ours,enemy'); p.add_argument('--times', default='day,night'); p.add_argument('--out'); o = p.parse_args()
    out = Path(o.out) if o.out else L.ROOT / 'game/view/mission/soldiers'; out.mkdir(parents=True, exist_ok=True); began = time.time(); times = o.times.split(',')
    data = out / 'soldiers.json'; index = json.loads(data.read_text()) if data.exists() else dict(ppm=FIGURES, sheets={})
    with ink.workers() as pool:
        scene = Scene(); ground = Mesh('ground'); ground.add([(-200, -200, 0), (200, -200, 0), (200, 200, 0), (-200, 200, 0)], [(0, 1, 2, 3)], 'none', .5); scene.add(ground)
        for side in o.sides.split(','):
            for kind in o.kinds.split(','):
                if (side, kind) in NEVER: continue
                jobs = {t: {} for t in (['day'] if kind in BY_DAY else times)}
                of = frames(kind); poses = [q for q in ORDER if q in of]; cells = [(pose, d, k) for pose in poses for d in range(6) for k in range(len(of[pose]))]
                figures = {(pose, d, k): (tank(of[pose][k]) if kind == 'tank' else leads(side, pose, k, of[pose][k]) if kind == 'handler' else coloured(side, soldier(side, kind, of[pose][k]))).place((0, 0, 0), math.radians(-90 - 60 * d)) for pose, d, k in cells}
                room = {c: extent(m) for c, m in figures.items()}; todo = sorted(cells, key=lambda c: room[c][1] + room[c][3])
                while todo:
                    row, x = [], 0      # as many next to each other as go in one measurement
                    while todo and x < LONG: c = todo.pop(); row.append((c, x)); x += room[c][0] + room[c][2]
                    up, down = max(room[c][1] for c, _ in row), max(room[c][3] for c, _ in row)
                    there = [scene.add(figures[c].place(RIGHT * ((left + room[c][0]) / FIGURES) + UP_GROUND * (-up / FIGURES))) for c, left in row]
                    m = scene.measure(0, 0, x * 9 // 5, (up + down) * 9 // 5); scene.remove(there)
                    for c, left in row:
                        l, u, r, d = room[c]; cut = slice((up - u) * 9 // 5, (up + d) * 9 // 5), slice(left * 9 // 5, (left + l + r) * 9 // 5); part = {q: v[cut].copy() for q, v in m.items()}
                        for t in jobs: jobs[t][c] = pool.submit(ink.cut_out, part, t, (l, u))
                for t in jobs:
                    parts = {(c, i): part for c, j in jobs[t].items() for i, part in enumerate(j.result())}; places, high = pack(parts); high = -(-high // 4) * 4; sheet = np.zeros((high, WIDE, 4), 'u1')
                    for c, (x, y, w, h, *_) in places.items(): sheet[y:y + h, x:x + w] = parts[c][0]
                    name = f'{side}-{kind}-{t}'; Image.fromarray(bleed(sheet)).save(out / f'{name}.webp', quality=88, method=6, exact=True)
                    index['sheets'][name] = {pose: [[places[(pose, d, k), 0] + places[(pose, d, k), 1] for k in range(len(of[pose]))] for d in range(6)] for pose in poses}
                    print(f'{name}: {WIDE} x {high}, {(out / f"{name}.webp").stat().st_size / 1e6:.1f} MB, {time.time() - began:.0f} s', flush=True)
    index['frame'] = ['x', 'y', 'w', 'h', 'foot x', 'foot y', 'and the same for his shadow, which is drawn at half size']; data.write_text(json.dumps(index, separators=(',', ':')).replace('"sheets":{', '"sheets":{\n').replace(']]]},', ']]]},\n').replace(']]],', ']]],\n') + '\n'); settings(out)


UP_GROUND = UP.copy(); UP_GROUND.z = 0; UP_GROUND /= UP_GROUND.length * math.sin(TILT)      # one metre up in the picture, along the ground

if __name__ == '__main__': main()
