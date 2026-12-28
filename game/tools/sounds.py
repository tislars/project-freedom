"""Cuts the sounds in view/sounds from the free recordings listed in view/sounds/SOURCES.md.

Needs numpy, scipy and soundfile. Usage: sounds.py <folder with the unpacked sources> <view/sounds>
"""
import sys
from pathlib import Path

import numpy as np
import soundfile as sf
from scipy.signal import butter, resample_poly, sosfiltfilt

SR = 32000
SRC, OUT = Path(sys.argv[1]), Path(sys.argv[2])


def load(name, start=0.0, end=None, pitch=1.0):
    path = next(SRC.rglob(name))
    x, sr = sf.read(path, always_2d=True)
    x = x.mean(1)[int(start * sr):None if end is None else int(end * sr)]
    return resample_poly(x - x.mean(), SR // 100, round(sr * pitch) // 100)


def band(x, low, high):
    if low:
        x = sosfiltfilt(butter(2, low, "high", fs=SR, output="sos"), x)
    if high:
        x = sosfiltfilt(butter(2, high, "low", fs=SR, output="sos"), x)
    return x


def fade(x, begin, end):
    x = x.copy()
    a, b = int(begin * SR), int(end * SR)
    x[:a] *= np.linspace(0, 1, a)
    x[len(x) - b:] *= np.linspace(1, 0, b) ** 2
    return x


def mix(*parts):
    """parts: (second, sound, loudness)."""
    out = np.zeros(max(int(t * SR) + len(x) for t, x, _ in parts))
    for t, x, gain in parts:
        i = int(t * SR)
        out[i:i + len(x)] += x / np.abs(x).max() * gain
    return out


def loudness(x):
    """The loudest 100 ms of what a tablet speaker can play, in dB."""
    y = band(x, 200, None) ** 2
    n = SR // 10
    return 10 * np.log10(np.convolve(y, np.ones(n) / n, "valid").max() + 1e-12)


def save(name, x, level=-15.0):
    for _ in range(4):  # The limiter takes some loudness away, so repeat.
        x = np.tanh(x * 10 ** ((level - loudness(x)) / 20) / 0.85) * 0.85
    sf.write(OUT / f"{name}.ogg", x, SR, format="OGG", subtype="VORBIS", compression_level=0.6)


def loop(x, seconds, cross=2.0):
    n, c = int(seconds * SR), int(cross * SR)
    x = x[:n + c]
    w = np.sqrt(np.linspace(0, 1, c))
    out = x[:n].copy()
    out[:c] = x[:c] * w + x[n:n + c] * w[::-1]
    return out


def engine(rng, seconds=1.9):
    """A diesel that knocks and tracks that squeak, made up here."""
    x = np.zeros(int((seconds + 0.3) * SR))
    knock = band(rng.normal(size=SR // 8), 70, 900) * np.exp(-np.arange(SR // 8) / SR * 38)
    clank = band(rng.normal(size=SR // 14), 1400, 4200) * np.exp(-np.arange(SR // 14) / SR * 70)
    for part, every, loud in ((knock, 0.052, 1.0), (clank, 0.171, 0.22)):
        for t in np.arange(0, seconds, every):
            i = int((t + rng.uniform(0, every / 7)) * SR)
            x[i:i + len(part)] += part / np.abs(part).max() * loud * rng.uniform(0.7, 1)
    return fade(x + band(rng.normal(size=len(x)), 90, 500) * 0.5, 0.25, 0.7)


def knock(rng, low, high, fall, seconds=0.12):
    """A short crack in this band."""
    n = int(seconds * SR)
    return band(rng.normal(size=n), low, high) * np.exp(-np.arange(n) / SR * fall)


def ricochet(rng):
    """A crack on stone, and a whine that falls away."""
    seconds = rng.uniform(0.42, 0.55)
    t = np.arange(int(seconds * SR)) / SR
    high, low = rng.uniform(2700, 3300), rng.uniform(1100, 1500)
    tone = low + (high - low) * np.exp(-t * 4.5) + 45 * np.sin(2 * np.pi * 31 * t)
    whine = np.sin(2 * np.pi * np.cumsum(tone) / SR) * np.exp(-t * 6) * (1 + 0.4 * np.sin(2 * np.pi * 47 * t))
    air = band(rng.normal(size=len(t)), 2000, 5000) * np.exp(-t * 9)
    return fade(mix((0, knock(rng, 700, 7000, 80), 1), (0.012, whine, 0.42), (0.012, air, 0.12)), 0.001, 0.12)


def bark(rng):
    """A large dog, twice: a throat that falls in pitch, through a mouth, with breath."""
    def once(high, seconds):
        t = np.arange(int(seconds * SR)) / SR
        phase = 2 * np.pi * np.cumsum(high * (0.55 + 0.75 * np.exp(-((t - 0.03) / 0.055) ** 2)) * (1 + 0.03 * rng.normal(size=len(t)).cumsum() / 40)) / SR
        throat = np.tanh(sum(np.sin(k * phase) / k for k in range(1, 14)) * 2.2) + rng.normal(size=len(t)) * 0.55
        mouth = band(throat, 350, 1100) + 0.7 * band(throat, 1100, 2400) + 0.15 * band(throat, 2400, 5000)
        return fade(mouth * np.minimum(1, t / 0.012) * np.exp(-np.maximum(0, t - 0.05) * 17), 0.002, 0.05)
    high = rng.uniform(310, 350)
    return mix((0, once(high, 0.24), 1), (rng.uniform(0.27, 0.31), once(high * 0.94, 0.27), 0.85))


def cackle(rng):
    """A few geese at once: each a throat that breaks upwards and falls back, through the nose, again and again."""
    def honk(high, seconds):
        t = np.arange(int(seconds * SR)) / SR; part = t / seconds
        tone = high * (0.72 + 0.42 * np.sin(np.pi * np.minimum(1, part * 1.15)) ** 0.6) * (1 + 0.02 * np.sin(2 * np.pi * 38 * t))
        phase = 2 * np.pi * np.cumsum(tone) / SR
        throat = np.tanh(sum(np.sin(k * phase) / k ** 0.7 for k in range(1, 16)) * 1.6) + rng.normal(size=len(t)) * 0.25
        nose = band(throat, 500, 1500) + 0.9 * band(throat, 1700, 3400) + 0.12 * band(throat, 3400, 6000)
        return fade(nose * np.minimum(1, t / 0.015) * (1 - 0.5 * part), 0.004, 0.06)
    parts = []
    for high, loud, begin in ((rng.uniform(400, 440), 1, 0), (rng.uniform(500, 540), 0.7, 0.09), (rng.uniform(330, 360), 0.8, 0.2)):
        while begin < 0.95:
            parts.append((begin, honk(high * rng.uniform(0.94, 1.06), rng.uniform(0.12, 0.2)), loud * rng.uniform(0.7, 1)))
            begin += rng.uniform(0.24, 0.34)
    return mix(*parts)


def bell():
    """A church bell, made up here: the tones of a cast bell, each with its own fall, and the clapper."""
    t = np.arange(int(2.4 * SR)) / SR
    x = sum(loud * np.sin(2 * np.pi * 392 * high * t) * np.exp(-t * fall) for high, loud, fall in ((.5, .5, .9), (1, 1, 1.6), (1.19, .8, 1.9), (1.5, .45, 2.4), (2, .9, 2.2), (2.51, .35, 3.5), (3.01, .3, 4.5), (4.17, .18, 6)))
    return fade(mix((0, x, 1), (0, knock(np.random.default_rng(4), 900, 5000, 60), .3)), 0.002, 0.8)


def fight():
    """What you hear of a shot besides the gun, and of a walk."""
    click = [fade(load(f, *cut), 0.001, 0.03) for f, *cut in [("clipload1.wav", 0.05), ("singlebullet1.wav", 0.12), ("clipload2.wav", 0.02), ("gun_reload_lock_or_click_sound.mp3", 0, 0.16)]]
    for i, (a, b, c) in enumerate([(3, 1, 2), (3, 0, 2)]):  # Open, back, and shut.
        save(f"bolt_{i + 1}", mix((0, click[a], 0.5), (0.13, click[b], 0.7), (0.27 + 0.02 * i, click[c], 1)), -17)
    for i, (f, a) in enumerate([("hit02.mp3.flac", 0.145), ("hit26.mp3.flac", 0.15)]):
        save(f"thud_{i + 1}", fade(band(load(f, a, a + 0.42, 0.85), 80, 2400), 0.004, 0.2))
    for i, f in enumerate(["Fantozzi-SandL1.flac", "Fantozzi-SandR3.flac", "Fantozzi-SandL2.flac"]):
        save(f"step_{i + 1}", fade(band(load(f), 100, 4000), 0.003, 0.08), -18)
    for i in range(3):  # Nobody gives this one away for free, so it is made up as well.
        save(f"ricochet_{i + 1}", ricochet(np.random.default_rng(10 + i)), -17)
    for i in range(2):  # And so is the dog of a handler.
        save(f"bark_{i + 1}", bark(np.random.default_rng(20 + i)), -16)


def main():
    OUT.mkdir(exist_ok=True)
    rng = np.random.default_rng(3)
    rifle = [fade(load(f, a, a + 1.3), 0.002, 0.8) for f, a in
             [("B_16P.wav", 0.59), ("B_16P.wav", 5.95), ("E_18P.wav", 0.34), ("E_18P.wav", 4.47), ("M_26P.wav", 1.12), ("M_26P.wav", 6.09)]]
    for i, (a, b, c) in enumerate([(0, 3, 4), (2, 5, 1), (4, 1, 3)]):
        save(f"rifles_{i + 1}", mix((0, rifle[a], 1), (0.21 + 0.05 * i, rifle[b], 0.8), (0.52 - 0.04 * i, rifle[c], 0.9)))
    for i, (f, a) in enumerate([("C_36P.wav", 0.61), ("C_36P.wav", 4.44), ("C_34P.wav", 0.72)]):
        save(f"mg_{i + 1}", fade(load(f, a, a + 1.7, 0.93), 0.002, 0.8))
    for i, (f, a) in enumerate([("G_22P.wav", 0.26), ("G_22P.wav", 3.89), ("G_33P.wav", 4.24)]):
        save(f"burst_{i + 1}", fade(load(f, a, a + 1.0, 1.1), 0.002, 0.5))
    boom = [fade(load(f, 0, None, p), 0.002, 0.4) for f, p in
            [("fw_06.ogg", 0.62), ("bang_10.ogg", 0.6), ("cannon_02.ogg", 0.6), ("bang_01.ogg", 0.65), ("bang_08.ogg", 0.6)]]
    for i in range(3):
        order = rng.permutation(5)
        save(f"shells_{i + 1}", band(mix(*[(0.14 * k + rng.uniform(0, 0.06), boom[j], rng.uniform(0.7, 1)) for k, j in enumerate(order)]), 40, 5000), -13)
    for i, p in enumerate([2.6, 2.3]):
        hit = load("NenadSimic*.wav", 0, None, p)
        hit = band(np.tanh(hit / np.abs(hit).max() * 5), 110, 1200)  # The overtones carry it on a small speaker.
        save(f"drum_{i + 1}", fade(hit, 0.004, 0.8))
    save("paper_1", fade(load("snd_use_map.wav", 0.1, 1.2), 0.01, 0.4))
    save("paper_2", fade(load("snd_close_map.wav", 0.3, 1.4), 0.01, 0.4))
    for i, a in enumerate([0.05, 0.45, 0.85]):
        save(f"pencil_{i + 1}", fade(load("pencil_write.flac", a, a + 0.42), 0.03, 0.15))
    save("bell_1", bell(), -16)
    for i in range(2):
        save(f"cackle_{i + 1}", cackle(np.random.default_rng(30 + i)), -16)
    save("engine_1", engine(np.random.default_rng(5)), -17)
    fight()
    save("wind_1", loop(load("wind1.wav", 3, 25), 18), -20)


if __name__ == "__main__":
    main()
