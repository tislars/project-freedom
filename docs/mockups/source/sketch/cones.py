import math, numpy as np
def to_ground(px, py):
    r, u = (px - 960) / 40, (600 - py) / 40 / math.sin(math.radians(50)); c, s = math.cos(math.radians(35)), math.sin(math.radians(35)); return c * r - s * u, s * r + c * u
def to_px(x, y, W, H):
    c, s = math.cos(math.radians(35)), math.sin(math.radians(35)); k = W / 48; return W / 2 + k * (c * x + s * y), H / 2 - k * (-s * x + c * y) * math.sin(math.radians(50))
def cone(pos, gd, solid, half=36):
    """0 = unseen; else the size of a dot."""
    x, y, yaw, _, R, _ = gd; dx, dy = pos[..., 0] - x, pos[..., 1] - y; d = np.hypot(dx, dy); an = (np.degrees(np.arctan2(-dx, dy)) - yaw + 180) % 360 - 180
    table = []; A = np.linspace(-half, half, 145)
    for a in A:
        q = math.radians(yaw + a); t = np.arange(.3, R, .05); X, Y = x - np.sin(q) * t, y + np.cos(q) * t; hit = np.zeros(len(t), bool)
        for b in solid: hit |= (X > b[0]) & (X < b[2]) & (Y > b[1]) & (Y < b[3])
        table.append(t[hit][0] if hit.any() else 99)
    lim = np.interp(an, A, table); ok = (np.abs(an) < half) & (d < np.minimum(R, lim)) & (d > .7); f = d / R; return np.where(ok, np.where(f < .5, .41 - .12 * f, .30 - .16 * f), 0)

def seen(pos, x, y, solid):
    """Lamplight stops at walls."""
    dx, dy = pos[..., 0] - x, pos[..., 1] - y; A = np.linspace(-math.pi, math.pi, 721); lim = []
    for a in A:
        t = np.arange(.1, 5.4, .05); X, Y = x + np.cos(a) * t, y + np.sin(a) * t; hit = np.zeros(len(t), bool)
        for b in solid: hit |= (X > b[0]) & (X < b[2]) & (Y > b[1]) & (Y < b[3])
        lim.append(t[hit][0] if hit.any() else 99)
    return np.hypot(dx, dy) < np.interp(np.arctan2(dy, dx), A, lim)
