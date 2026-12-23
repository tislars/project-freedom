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
    for i, (f, p, g) in enumerate([("cannon_02.ogg", 0.8, "B_24P.wav"), ("bang_03.ogg", 0.9, "E_25P.wav"), ("fw_06.ogg", 0.8, "B_24P.wav")]):
        crack = fade(load(g, 1.30 if g[0] == "B" else 0.51, 1.8 if g[0] == "B" else 1.0, 0.7), 0.001, 0.4)
        save(f"cannon_{i + 1}", mix((0, fade(load(f, 0, None, p), 0.002, 0.3), 1), (0, crack, 0.6)), -13)
    for i, f in enumerate(["bang_07.ogg", "bang_09.ogg"]):
        save(f"launch_{i + 1}", band(fade(load(f, 0, 0.6, 0.75), 0.004, 0.5), 90, 700))
    boom = [fade(load(f, 0, None, p), 0.002, 0.4) for f, p in
            [("fw_06.ogg", 0.62), ("bang_10.ogg", 0.6), ("cannon_02.ogg", 0.6), ("bang_01.ogg", 0.65), ("bang_08.ogg", 0.6)]]
    for i in range(3):
        order = rng.permutation(5)
        save(f"shells_{i + 1}", band(mix(*[(0.14 * k + rng.uniform(0, 0.06), boom[j], rng.uniform(0.7, 1)) for k, j in enumerate(order)]), 40, 5000), -13)
    for i, f in enumerate(["bang_06.ogg", "bang_09.ogg"]):
        hiss = band(rng.normal(size=int(1.6 * SR)), 500, 3500) * np.linspace(1, 0, int(1.6 * SR)) ** 2
        save(f"smoke_{i + 1}", mix((0, band(fade(load(f, 0, 0.7, 0.7), 0.004, 0.5), 80, 900), 1), (0.05, fade(hiss, 0.15, 0.5), 0.35)))
    for i, a in enumerate([4.0, 11.0]):
        save(f"tank_{i + 1}", fade(load("engine_sound.mp3", a, a + 1.0, 0.7), 0.2, 0.6))
        save(f"scouts_{i + 1}", fade(load("engine_sound_1.mp3", a, a + 1.9, 1.5), 0.2, 0.6))
    for i, p in enumerate([2.6, 2.3]):
        hit = load("NenadSimic*.wav", 0, None, p)
        hit = band(np.tanh(hit / np.abs(hit).max() * 5), 110, 1200)  # The overtones carry it on a small speaker.
        save(f"drum_{i + 1}", fade(hit, 0.004, 0.8))
    for i, p in enumerate([1.0, 0.85, 1.2]):
        save(f"distant_{i + 1}", band(fade(load("explosion_somewhere_far.mp3", 0, None, p), 0.05, 1.0), 70, 900))
    save("paper_1", fade(load("snd_use_map.wav", 0.1, 1.2), 0.01, 0.4))
    save("paper_2", fade(load("snd_close_map.wav", 0.3, 1.4), 0.01, 0.4))
    for i, a in enumerate([0.05, 0.45, 0.85]):
        save(f"pencil_{i + 1}", fade(load("pencil_write.flac", a, a + 0.42), 0.03, 0.15))
    for i, a in enumerate([5.0, 31.0]):
        save(f"radio_{i + 1}", band(fade(load("radio_noise_loop.wav", a, a + 1.4), 0.1, 0.6), 350, 2800))
    save("wind_1", loop(load("wind1.wav", 3, 25), 18), -20)
    save("rain_1", loop(load("1.ogg", 1, 22), 16), -20)


if __name__ == "__main__":
    main()
