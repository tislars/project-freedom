"""Draws the icon of the app, one of your scouts in pen and watercolour: python tools/draw/draw_icon.py [--kind scout] [--pose walk] [--turn 150] [--out FILE]"""
import argparse, math
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw
import ink, level as L
from camera import RIGHT, TILT, UP, picture
from measure import Scene
from soldier import FRAMES, coloured, soldier

SIZE, BIG = 512, 2.6      # pixels of the icon, and how many times larger than in the game he is
PAPER, ROAD, SEAM = (222, 208, 176), (43, 38, 33), 4


def main():
    p = argparse.ArgumentParser(); p.add_argument('--kind', default='scout'); p.add_argument('--pose', default='walk'); p.add_argument('--turn', type=float, default=150); p.add_argument('--out', default=str(L.ROOT / 'game/icon.png')); o = p.parse_args()
    man = coloured('ours', soldier('ours', o.kind, FRAMES[o.pose][0])).place((0, 0, 0), math.radians(o.turn)); man.v = [tuple(c * BIG for c in v) for v in man.v]
    xs, ys = zip(*(picture(x, -y, z) for x, y, z in man.v)); left, up = math.ceil(-min(xs) * 8 + 4) * 10, math.ceil(-min(ys) * 8 + 4) * 10
    wide, high = left + math.ceil(max(xs) * 8 + 4) * 10, up + math.ceil(max(ys) * 8 + 4) * 10
    scene = Scene()
    flat = UP.copy(); flat.z = 0; flat /= flat.length * math.sin(TILT)
    man = man.place(RIGHT * (left / 80) + flat * (-up / 80)); scene.add(man)
    m = scene.measure(0, 0, wide * 9 // 5, high * 9 // 5); body = ink.draw(m, 0, 0, 'day', figure=True)[0]; body[..., :3] /= np.maximum(body[..., 3:], 1e-3); ys, xs = np.nonzero(body[..., 3] > .04)
    him = Image.fromarray((body.clip(0, 1) * 255 + .5).astype('u1')).crop((xs.min(), ys.min(), xs.max() + 1, ys.max() + 1))
    k = min(SIZE * .70 / him.height, SIZE * .70 / him.width); him = him.resize((round(him.width * k), round(him.height * k)), Image.LANCZOS)
    big = Image.new('RGB', (SIZE * SEAM, SIZE * SEAM), PAPER); pen = ImageDraw.Draw(big); foot = SIZE // 2, SIZE // 2 + him.height // 2 - 14
    road = lambda t: (foot[0] + (t - .5) * SIZE * 1.25, foot[1] - 26 * math.sin((t - .5) * 5) - 60 * (t - .5))      # the dashed way of the route map
    for i in range(0, 60, 2): pen.line([tuple(c * SEAM for c in road((i + j / 6 * 1.15) / 60)) for j in range(7)], ROAD, 9 * SEAM, joint='curve')
    r = him.width * .56; pen.ellipse([c * SEAM for c in (foot[0] - r, foot[1] - r * .30, foot[0] + r, foot[1] + r * .30)], tuple(int(c * .80) for c in PAPER))
    icon = big.resize((SIZE, SIZE), Image.LANCZOS).convert('RGBA'); icon.alpha_composite(him, ((SIZE - him.width) // 2, (SIZE - him.height) // 2)); icon.save(o.out)


if __name__ == '__main__': main()
