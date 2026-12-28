"""Reads a level file (docs/LEVELS.md) for drawing. Everything here is in centimetres, x east and y south.
The game itself checks it: game/tests/test_mission_level.gd."""
import hashlib, json, math
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
LEVELS = ROOT / 'game/data/levels'
WIDE, DOWN = 160, 139
DOOR, WINDOW = 120, 100
GROUND = {'grass', 'road', 'path', 'yard', 'field', 'crops', 'bushes', 'water', 'bridge', 'ford'}


def load(name):
    path = LEVELS / f'{name}.json'
    level = json.loads(path.read_text())
    level['id'] = name
    level['hash'] = file_hash(path)
    return level


def file_hash(path):
    """Written into the pictures' index, so a test sees when a level was changed and not drawn again."""
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def centre(c, r): return 80 + WIDE * c + 80 * (r % 2), 80 + DOWN * r    # of a hex


def size(level): return WIDE * level['cols'] + 80, 80 + DOWN * (level['rows'] - 1) + 80


def openings(a, b, spots):
    """The pieces of a wall that are left between the openings. Spots: (middle, width) along the wall."""
    long = math.dist(a, b); at = lambda t: (a[0] + (b[0] - a[0]) * t / long, a[1] + (b[1] - a[1]) * t / long)
    pieces, last = [], 0
    for middle, wide in sorted(spots):
        if middle - wide / 2 > last: pieces.append((at(last), at(middle - wide / 2)))
        last = max(last, middle + wide / 2)
    if last < long: pieces.append((at(last), b))
    return pieces


def sides(h):
    """Each outer wall of a house, from its west or north end."""
    x, y, w, d = h['x'], h['y'], h['w'], h['d']
    return {'n': ((x, y), (x + w, y)), 's': ((x, y + d), (x + w, y + d)), 'w': ((x, y), (x, y + d)), 'e': ((x + w, y), (x + w, y + d))}


def corners(h): x, y, w, d = h['x'], h['y'], h['w'], h['d']; return [(x, y), (x + w, y), (x + w, y + d), (x, y + d)]


def line_pieces(line):
    """The pieces of a line on the ground, with its gaps taken out. A gap counts along the whole line."""
    out, run = [], 0
    for a, b in zip(line['points'], line['points'][1:]):
        long = math.dist(a, b)
        spots = [(g['at'] - run, g['width']) for g in line.get('gaps', []) if -g['width'] / 2 < g['at'] - run < long + g['width'] / 2]
        out += openings(tuple(a), tuple(b), spots); run += long
    return out


def inside(p, polygon):
    hit = False
    for (x0, y0), (x1, y1) in zip(polygon, polygon[1:] + polygon[:1]):
        if (y0 > p[1]) != (y1 > p[1]) and p[0] < (x1 - x0) * (p[1] - y0) / (y1 - y0) + x0: hit = not hit
    return hit
