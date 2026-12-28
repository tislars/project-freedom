"""Makes the three layers of music in view/sounds, all made up here: no recording is used.

They have the same length, tempo and key, so that they can sound together. Every note and its echo that passes the end goes on at the beginning, so the loop has no seam.
Needs numpy, scipy and soundfile. Usage: music.py <view/sounds>
"""
import struct
import sys
from pathlib import Path

import numpy as np
import soundfile as sf
from scipy.interpolate import CubicSpline
from scipy.signal import butter, sosfilt

SR = 32000
BEAT = 1.0  # Seconds. 15 bars of 4, in phrases of 3 bars, so that it doesn't sound like a march.
LONG = int(60 * BEAT * SR)
PITCH = {name: i for i, name in enumerate("C C# D Eb E F F# G G# A Bb B".split())}
LOUD = {"quiet": -21.0, "wonder": -23.0, "alarm": -20.0}  # The loudest 100 ms on a tablet speaker, in dB. How loud they play is in MissionMusic.


def tone(name):
    return 440 * 2 ** ((PITCH[name[:-1]] - 9) / 12 + int(name[-1]) - 4)


def soften(x, high):
    return sosfilt(butter(2, high, "low", fs=SR, output="sos"), x)


class Layer:
    """A ring of sound, left and right."""

    def __init__(self, seed):
        self.rng = np.random.default_rng(seed)
        self.x = np.zeros((LONG, 2))

    def put(self, beat, note, gain, side=0.0):
        """`side`: -1 is left, 1 is right."""
        at = (int((beat * BEAT + self.rng.uniform(0, 0.012)) * SR) + np.arange(len(note))) % LONG
        angle = (side + 1) * np.pi / 4
        np.add.at(self.x, at, note[:, None] * gain * np.array([np.cos(angle), np.sin(angle)]))

    def waver(self, t):
        """A hand is never quite steady."""
        points = np.arange(0, t[-1] + 1, 0.35)
        return CubicSpline(points, self.rng.normal(size=len(points)).clip(-2, 2))(t)

    def bow(self, beat, name, beats, gain, side=0.0, swell=1.8):
        """A low string, bowed softly: it comes slowly, trembles a little, and has some hair in it."""
        t = np.arange(int((beats * BEAT + 1.5) * SR)) / SR
        shape = np.sin(np.pi / 2 * np.minimum(1, t / swell)) ** 2 * np.minimum(1, np.exp(-(t - beats * BEAT) * 3.2))
        shape *= np.minimum(1, (t[-1] - t) / 0.3)
        shape *= 0.55 + 0.45 * np.sin(np.pi * np.minimum(1, t / (beats * BEAT + 0.5))) ** 1.5  # The bow leans in and lets go.
        drift = self.waver(t)
        bend = 1 + 0.0022 * np.minimum(1, t / 2.5) * np.sin(2 * np.pi * 4.7 * t) + 0.0009 * drift
        phase = 2 * np.pi * np.cumsum(tone(name) * bend) / SR
        x = sum(np.sin(k * phase + self.rng.uniform(0, 6)) * (1 + 0.22 * self.waver(t)) * k ** -1.15 * np.exp(-(k * tone(name) / 620) ** 2) for k in range(1, 13))
        hair = soften(self.rng.normal(size=len(t)), 700) * 0.05
        self.put(beat, (x * (1 + 0.07 * drift) + hair) * shape, gain, side)

    def pluck(self, beat, name, gain, side=0.0, fall=1.3):
        """A low string, plucked with the finger: the high tones are gone first."""
        t = np.arange(int(5 * SR)) / SR
        x = sum(np.sin(2 * np.pi * k * tone(name) * (1 + 0.00012 * k * k) * t) / k * np.sin(np.pi * k * 0.23) * np.exp(-(k * tone(name) / 800) ** 2) * np.exp(-t * fall * (1 + 0.55 * k)) for k in range(1, 11))
        finger = soften(self.rng.normal(size=len(t)), 420) * np.exp(-t * 55) * 0.35
        self.put(beat, (x + finger) * np.minimum(1, t / 0.007) * np.minimum(1, (t[-1] - t) / 0.4), gain, side)

    def drum(self, beat, gain, side=0.0):
        """A large drum, touched with a soft stick and damped at once."""
        t = np.arange(int(1.2 * SR)) / SR
        phase = 2 * np.pi * np.cumsum(82 + 22 * np.exp(-t * 26)) / SR
        x = np.sin(phase) * np.exp(-t * 8) + 0.4 * np.sin(1.59 * phase) * np.exp(-t * 12) + 0.25 * np.sin(2.6 * phase) * np.exp(-t * 17)
        skin = soften(self.rng.normal(size=len(t)), 380) * np.exp(-t * 24) * 0.9
        self.put(beat, (x + skin) * np.minimum(1, t / 0.009) * np.minimum(1, (t[-1] - t) / 0.2), gain, side)

    def room(self, wet, seconds=2.6):
        """The echo of an empty hall, round the ring."""
        t = np.arange(int(seconds * SR)) / SR
        out = self.x.copy()
        for c in (0, 1):
            hall = soften(self.rng.normal(size=len(t)), 900) * np.exp(-t * 6.9 / seconds) * np.minimum(1, t / 0.02)
            hall /= np.sqrt((hall ** 2).sum())
            out[:, c] += wet * np.fft.irfft(np.fft.rfft(self.x.mean(1)) * np.fft.rfft(hall, LONG), LONG)
        return out


def quiet():
    """Six long low notes and three plucked ones in a minute, and mostly nothing."""
    it = Layer(103)
    it.bow(0, "D3", 6, 0.9, -0.25)
    it.pluck(8, "A2", 1.4, 0.3)
    it.bow(13, "F3", 5, 0.6, 0.2)
    it.bow(18.5, "E3", 5, 0.5, 0.2)
    it.pluck(26, "D3", 1.3, -0.3)
    it.pluck(27.5, "A3", 0.8, 0.3)
    it.bow(33, "C3", 5, 0.75, -0.2)
    it.bow(38.5, "G2", 5, 0.9, -0.2)
    it.bow(49, "A2", 5, 0.65, 0.1)
    return it.room(0.55)


def wonder():
    """A slow pulse, two and a rest, and above it a fourth too wide that never comes home."""
    it = Layer(104)
    for bar in range(15):
        for beat, gain in ((0, 1.2), (1, 0.75)) if bar % 3 != 2 else ((0, 1.0),):
            it.pluck(bar * 4 + beat, "D2", gain, -0.1, 1.8)
            it.pluck(bar * 4 + beat, "D3", gain * 0.6, -0.1, 2.4)
    for beat, low, high in ((5, "Eb3", "A3"), (25, "D3", "G#3"), (42, "Eb3", "A3")):
        it.bow(beat, low, 6, 0.36, -0.4, 3)
        it.bow(beat + 1.5, high, 5.5, 0.26, 0.4, 3)
    return it.room(0.4)


def alarm():
    """Low short notes in threes and a two that keep turning, and a drum on their first ones."""
    it = Layer(105)
    turns = ["D2 D2 F2 D2 D2 Eb2 D2 C2".split(), "D2 D2 F2 D2 D2 G2 F2 Eb2".split(), "D2 D2 F2 D2 D2 Eb2 D2 -".split()]
    for bar in range(15):
        for i, name in enumerate(turns[bar % 3]):
            if name == "-":
                continue
            gain = (0.95 if i in (0, 3, 6) else 0.6) * it.rng.uniform(0.88, 1)
            it.pluck(bar * 4 + i / 2, name, gain, 0.12, 2.6)
            it.pluck(bar * 4 + i / 2, name[:-1] + "3", gain * 0.75, -0.12, 3.4)
        for beat, gain in ((0, 0.9), (1.5, 0.45), (3, 0.6)) if bar % 3 != 2 else ((0, 0.8), (1.5, 0.4)):
            it.drum(bar * 4 + beat, gain)
    for beat in (10, 34, 54):
        it.bow(beat, "Eb3", 5, 0.32, 0.3, 2.5)
    return it.room(0.28, 1.8)


def loudness(x):
    """The loudest 100 ms of what a tablet speaker can play, in dB, as in sounds.py."""
    y = (sosfilt(butter(2, 200, "high", fs=SR, output="sos"), x, axis=0) ** 2).mean(1)
    n = SR // 10
    return 10 * np.log10(np.convolve(y, np.ones(n) / n, "valid").max() + 1e-12)


def steady(path):
    """An ogg file gets a number by chance. With a fixed one the same music is the same file."""
    data, at = bytearray(path.read_bytes()), 0
    table = [0] * 256
    for i in range(256):
        r = i << 24
        for _ in range(8):
            r = (r << 1 ^ (0x04C11DB7 if r >> 31 else 0)) & 0xFFFFFFFF
        table[i] = r
    while at < len(data):
        rows = data[at + 26]
        end = at + 27 + rows + sum(data[at + 27:at + 27 + rows])
        data[at + 14:at + 18], data[at + 22:at + 26] = b"PFMU", bytes(4)
        crc = 0
        for b in data[at:end]:
            crc = (crc << 8 & 0xFFFFFFFF) ^ table[crc >> 24 ^ b]
        data[at + 22:at + 26] = struct.pack("<I", crc)
        at = end
    path.write_bytes(data)


def main():
    for name, make in (("quiet", quiet), ("wonder", wonder), ("alarm", alarm)):
        x = make()
        spectrum = np.fft.rfft(x, axis=0)
        high = np.fft.rfftfreq(LONG, 1 / SR)[:, None]
        spectrum *= (high > 45) * (0.35 + 0.65 / (1 + (110 / np.maximum(high, 1)) ** 4))  # Less of what a tablet can't play and headphones would boom with.
        x = np.fft.irfft(spectrum, LONG, axis=0)
        x *= 10 ** ((LOUD[name] - loudness(x)) / 20)
        path = Path(sys.argv[1]) / f"music_{name}.ogg"
        with sf.SoundFile(path, "w", SR, 2, format="OGG", subtype="VORBIS", compression_level=0.7) as out:
            for i in range(0, LONG, SR):  # All at once is too much for the encoder.
                out.write(x[i:i + SR])
        steady(path)


if __name__ == "__main__":
    main()
