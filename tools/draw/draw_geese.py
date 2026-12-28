"""Draws a flock of geese, with the ink of the levels (docs/LEVELS.md): python tools/draw/draw_geese.py [--out folder]
One picture of the whole flock for each thing it does: calm, two of a cackle, and asleep. Then its shadow. They are drawn larger than life, like everyone, and only by day."""
import argparse, json, math
from pathlib import Path
import bpy  # brings mathutils along
import numpy as np
from mathutils import Vector as V
from PIL import Image
import ink
import level as L
from camera import FIGURES, RIGHT, TURN
from draw_level import settings
from draw_soldiers import UP_GROUND, bleed
from measure import Scene
from shapes import Mesh

X, Y, Z = V((1, 0, 0)), V((0, 1, 0)), V((0, 0, 1))
BIG = 1.3
FLOCK = [(-.56, -.42, 0, 'grey'), (.52, -.50, 205, 'white'), (-.40, .40, 160, 'white'), (.62, .34, 330, 'white')]    # where each stands, in metres right and down in the picture, which way it looks there in degrees, 0 to the right, and its wings
LOOKS = dict(calm=['up', 'graze', 'up', 'graze'], up_1=['flap', 'hiss', 'flap', 'hiss'], up_2=['hiss', 'flap', 'hiss', 'flap'], asleep=['sleep'] * 4)


def goose(does, wings):
    """One goose in metres. It looks to the north."""
    m = Mesh('goose'); q = BIG; p = lambda x, y, z: V((x, y, z)) * q
    lies = does == 'sleep'; low = -.17 if lies else 0
    tail, rump, middle, chest, front = p(0, -.42, .40 + low), p(0, -.27, .33 + low), p(0, -.06, .29 + low), p(0, .13, .32 + low), p(0, .22, .37 + low)
    m.loft([(tail, X, Z, .035 * q, .015 * q), (rump, X, Z, .095 * q, .075 * q), (middle, X, Z, .135 * q, .125 * q), (chest, X, Z, .11 * q, .115 * q), (front, X, Z, .05 * q, .06 * q)], 'white', 10)
    way = {'up': [(0, .27, .56), (0, .23, .80), (0, .28, .92)], 'graze': [(0, .40, .40), (0, .50, .22), (.02, .55, .09)], 'hiss': [(0, .38, .46), (0, .55, .46), (0, .70, .50)],
           'flap': [(0, .30, .60), (0, .32, .84), (0, .40, .96)], 'sleep': [(.08, .24, .36), (.12, .10, .36), (.10, -.06, .33)]}[does]
    look = {'up': (0, 1, -.12), 'graze': (0, .5, -.85), 'hiss': (0, 1, -.05), 'flap': (0, .9, .4), 'sleep': (-.2, -1, -.2)}[does]
    neck = [chest.lerp(front, .5) + Z * .03 * q] + [p(*one) for one in way]; thick = (.066, .056, .050, .048)
    for i in range(3): m.tube(neck[i], neck[i + 1], thick[i] * q, thick[i + 1] * q, 'white', 8, r=.3)
    head = neck[-1]; look = V(look).normalized(); side = look.cross(Z).normalized(); crown = side.cross(look); m.loft([(head - look * .06 * q, side, crown, .04 * q, .04 * q), (head, side, crown, .068 * q, .072 * q), (head + look * .07 * q, side, crown, .050 * q, .052 * q)], 'white', 8, r=.3)
    for tilt in ((.06, -.07) if does in ('hiss', 'flap') else (0,)): m.loft([(head + look * .06 * q, side, crown, .050 * q, .044 * q), (head + look * .21 * q + crown * tilt * q, side, crown, .032 * q, .022 * q)], 'beak', 6)
    for s in (-1, 1):
        if does == 'flap':      # wings wide and up
            root = chest + V((s * .07, -.08, .07)) * q; elbow = root + V((s * .24, .02, .34)) * q; tip = root + V((s * .50, -.16, .60)) * q
            for a, b, broad, narrow in ((root, elbow, .15, .17), (elbow, tip, .17, .05)):
                along = V((0, 1, 0)); out = (b - a).normalized().cross(along).normalized(); m.loft([(a, along, out, broad * q, .018 * q), (b, along, out, narrow * q, .010 * q)], wings, 6)
        else: m.loft([(chest + V((s * .10, -.06, .03)) * q, X, Z, .03 * q, .05 * q), (middle + V((s * .115, -.06, .04)) * q, X, Z, .045 * q, .085 * q), (rump + V((s * .06, -.10, .06)) * q, X, Z, .02 * q, .03 * q)], wings, 7)
        if not lies:
            foot = p(s * .07, .0, .02); m.tube(p(s * .07, -.03, .20), foot, .024 * q, .022 * q, 'beak', 6); m.box(foot + V((0, .04, -.005)) * q, (.08 * q, .13 * q, .025), 'beak')
    return m


def flock(looks):
    m = Mesh('flock'); down = -UP_GROUND.normalized()
    for (right, below, turn, wings), does in zip(FLOCK, looks):
        one = goose(does, wings); at = len(m.v); one.place(RIGHT * right + down * below, TURN + math.radians(-90 - turn))
        m.v += one.v; m.f += [[at + i for i in f] for f in one.f]; m.m += one.m; m.r += one.r
    return m


def main():
    p = argparse.ArgumentParser(); p.add_argument('--out'); o = p.parse_args(); out = Path(o.out) if o.out else L.ROOT / 'game/view/mission/geese'; out.mkdir(parents=True, exist_ok=True)
    scene = Scene(); ground = Mesh('ground'); ground.add([(-200, -200, 0), (200, -200, 0), (200, 200, 0), (-200, 200, 0)], [(0, 1, 2, 3)], 'none', .5); scene.add(ground)
    wide, up, down, shade = 200, 220, 150, 140; parts, index, y = [], {}, 0
    for name, looks in LOOKS.items():
        there = [scene.add(flock(looks).place(RIGHT * (wide / FIGURES) + UP_GROUND * (-up / FIGURES)))]; seen = scene.measure(0, 0, (wide * 2 + shade) * 9 // 5, (up + down) * 9 // 5); scene.remove(there)
        index[name] = []
        for im, fx, fy in ink.cut_out(seen, 'day', (wide, up)):
            h, w = im.shape[:2]; index[name] += [0, y, w, h, fx, fy]; parts.append((im, y)); y += h + 4
    sheet = np.zeros((-(-y // 4) * 4, -(-max(im.shape[1] for im, _ in parts) // 4) * 4, 4), 'u1')
    for im, y in parts: sheet[y:y + im.shape[0], :im.shape[1]] = im
    Image.fromarray(bleed(sheet)).save(out / 'geese-day.webp', quality=88, method=6, exact=True); (out / 'geese.json').write_text(json.dumps(dict(ppm=FIGURES, frames=index)) + '\n'); settings(out); print(sheet.shape)


if __name__ == '__main__': main()
