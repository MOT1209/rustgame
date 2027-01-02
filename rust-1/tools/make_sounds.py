#!/usr/bin/env python3
"""Makes every sound of the game from plain maths, so nothing needs a licence.

    python3 rust-1/tools/make_sounds.py        (needs numpy and ffmpeg)

Writes assets/sounds/*.ogg. The same numbers always give the same sounds.
"""
import subprocess
import wave
from pathlib import Path

import numpy as np

RATE = 32000
OUT = Path(__file__).resolve().parent.parent / "assets" / "sounds"
rng = np.random.default_rng(7)


def t(seconds):
    return np.arange(int(RATE * seconds)) / RATE


def noise(seconds, low=0.0, high=16000.0):
    """White noise between two frequencies."""
    n = int(RATE * seconds)
    spectrum = np.fft.rfft(rng.standard_normal(n))
    f = np.fft.rfftfreq(n, 1 / RATE)
    spectrum *= 1 / (1 + (f / high) ** 4) * (1 - 1 / (1 + (f / max(low, 1e-6)) ** 4) if low else 1)
    x = np.fft.irfft(spectrum, n)
    return x / np.abs(x).max()


def fade(x, attack, decay):
    """Rises in `attack` seconds, then dies away."""
    at = np.arange(len(x)) / RATE
    return x * np.minimum(1, at / max(attack, 1e-4)) * np.exp(-np.maximum(0, at - attack) / decay)


def tone(freq, seconds, harmonics=(1.0,)):
    """A tone; freq may be a curve over time."""
    at = t(seconds)
    phase = 2 * np.pi * np.cumsum(np.broadcast_to(freq, at.shape)) / RATE
    return sum(a * np.sin(phase * (i + 1)) for i, a in enumerate(harmonics)) / sum(harmonics)


def curve(*points, seconds):
    """Straight lines between evenly spaced values."""
    return np.interp(np.linspace(0, 1, int(RATE * seconds)), np.linspace(0, 1, len(points)), points)


def mix(*parts):
    """Adds sounds that start at different times: (start, sound) or sound."""
    parts = [p if isinstance(p, tuple) else (0.0, p) for p in parts]
    out = np.zeros(max(int(s * RATE) + len(x) for s, x in parts))
    for s, x in parts:
        out[int(s * RATE):int(s * RATE) + len(x)] += x
    return out


def voice(pitch, seconds, rough, formants, breath=0.15):
    """Something like a throat: a buzzing tone through a few resonances."""
    n = int(RATE * seconds)
    wobble = np.interp(np.arange(n), np.arange(0, n, 400), rng.standard_normal(len(np.arange(0, n, 400))))
    buzz = tone(pitch * (1 + rough * wobble), seconds, [1 / (i + 1) for i in range(24)]) + breath * noise(seconds, 200, 6000)
    spectrum = np.fft.rfft(buzz)
    f = np.fft.rfftfreq(n, 1 / RATE)
    shape = sum(a / (1 + ((f - c) / w) ** 2) for c, w, a in formants)
    return np.fft.irfft(spectrum * shape, n)


def hull(x, attack, release):
    at = np.arange(len(x)) / RATE
    return x * np.minimum(1, at / attack) * np.minimum(1, (at[-1] - at) / release)


def loop(x, seconds=1.0):
    """Blends the end into the start, so it repeats without a click."""
    k = int(RATE * seconds)
    ramp = np.linspace(0, 1, k)
    head = x[:k] * np.sqrt(ramp) + x[-k:] * np.sqrt(1 - ramp)
    return np.concatenate([head, x[k:-k]])


def pluck(freq, seconds=1.6, bright=0.5):
    return fade(tone(freq, seconds, [1, bright * 0.5, bright * 0.3, bright * 0.12]), 0.005, seconds * 0.28)


def pad(freq, seconds):
    x = sum(tone(freq * d, seconds, [1, 0.35, 0.12]) for d in (0.997, 1.0, 1.004)) / 3
    return hull(x, seconds * 0.35, seconds * 0.45)


NOTE = {n: 220.0 * 2 ** (i / 12) for i, n in enumerate(["A", "A#", "B", "C", "C#", "D", "D#", "E", "F", "F#", "G", "G#"])}


def hz(name):
    """"A3" -> 220"""
    octave = int(name[-1]) - 3 - (0 if name[:-1] in ("A", "A#", "B") else 1)
    return NOTE[name[:-1]] * 2.0 ** octave


def day_music():
    bar = 4.0
    chords = [("A3", "C4", "E4"), ("F3", "A3", "C4"), ("C3", "G3", "E4"), ("G3", "B3", "D4")] * 2
    tune = ["E4", "", "A4", "G4", "", "E4", "C4", "", "G4", "", "E4", "D4", "", "", "D4", "E4"] * 2
    parts = [(i * bar, 0.28 * pad(hz(n), bar * 1.35)) for i, chord in enumerate(chords) for n in chord]
    parts += [(i * bar / 2, 0.34 * pluck(hz(n))) for i, n in enumerate(tune) if n]
    parts += [(i * bar + k * 0.5, 0.10 * pluck(hz(chord[k % 3]) * 2, 1.0)) for i, chord in enumerate(chords) for k in range(1, 8, 2)]
    return loop(mix(*parts)[:int(RATE * (bar * 8 + 1.0))])


def night_music():
    bar = 6.0
    chords = [("A2", "E3", "C4"), ("F2", "C3", "G#3"), ("D2", "A3", "F4"), ("E2", "B3", "G#3")]
    parts = [(i * bar, 0.30 * pad(hz(n), bar * 1.4)) for i, chord in enumerate(chords) for n in chord]
    parts += [(i * 1.5, 0.30 * fade(tone(curve(70, 42, seconds=0.5), 0.5), 0.005, 0.14)) for i in range(16) if i % 4 in (0, 1)]
    parts += [(s, 0.16 * pluck(hz(n), 2.4, 0.2)) for s, n in [(3, "C5"), (4.5, "B4"), (9, "G#4"), (15, "A4"), (16.5, "F4"), (21, "E4")]]
    return loop(mix(*parts)[:int(RATE * (bar * 4 + 1.0))])


def rain():
    drops = mix(*[(rng.uniform(0, 6.8), rng.uniform(0.1, 0.5) * fade(tone(rng.uniform(900, 3200), 0.03), 0.001, 0.006)) for _ in range(420)])
    bed = noise(7.0, 500, 7000)
    return loop(0.5 * bed + 0.6 * np.pad(drops, (0, max(0, len(bed) - len(drops))))[:len(bed)])


def fire():
    bed = 0.25 * noise(4.0, 60, 500)
    pops = mix(*[(rng.uniform(0, 3.8), rng.uniform(0.2, 1.0) * fade(noise(0.05, 800, 6000), 0.001, 0.008)) for _ in range(46)])
    return loop(bed + 0.7 * np.pad(pops, (0, max(0, len(bed) - len(pops))))[:len(bed)], 0.5)


def night():
    at = t(8.0)
    crickets = np.sin(2 * np.pi * 4300 * at) * (np.sin(2 * np.pi * 27 * at) > 0) * (np.sin(2 * np.pi * 0.7 * at) > 0.2)
    wind = noise(8.0, 80, 420) * (0.6 + 0.4 * np.sin(2 * np.pi * at / 8.0))
    return loop(0.10 * crickets + 0.5 * wind)


def sounds():
    thud = lambda f=90, s=0.22: fade(tone(curve(f * 1.8, f * 0.6, seconds=s), s), 0.002, 0.06)
    return {
        "swing": hull(noise(0.20, 500, 2600), 0.08, 0.10) * 0.6,
        "hit": mix(thud(120), 0.7 * fade(noise(0.10, 300, 3500), 0.001, 0.02)),
        "hurt": mix(thud(80), 0.5 * hull(voice(curve(190, 120, seconds=0.26), 0.26, 0.03, [(650, 120, 1), (1100, 150, 0.6)]), 0.01, 0.12)),
        "clang": mix(*[fade(tone(f, 0.7), 0.001, 0.12) * a for f, a in ((1180, 0.5), (1873, 0.4), (2790, 0.3), (4120, 0.2))], 0.4 * fade(noise(0.05, 1500), 0.001, 0.01)),
        "bow_draw": hull(noise(0.45, 250, 900) * (np.sin(2 * np.pi * 34 * t(0.45)) > 0.2), 0.05, 0.1) * 0.5,
        "bow_shoot": mix(fade(tone(curve(260, 150, seconds=0.25), 0.25, (1, 0.5, 0.3)), 0.001, 0.05), 0.5 * hull(noise(0.16, 900, 5000), 0.01, 0.12)),
        "arrow_land": mix(thud(190, 0.14), 0.5 * fade(tone(420, 0.18), 0.001, 0.05)),
        "chop": mix(thud(150, 0.16), 0.9 * fade(noise(0.09, 500, 3200), 0.001, 0.018)),
        "mine": mix(0.6 * fade(tone(2100, 0.22, (1, 0.6, 0.4)), 0.001, 0.03), fade(noise(0.10, 900, 7000), 0.001, 0.016)),
        "break": mix(thud(70, 0.4), fade(noise(0.5, 150, 2600), 0.002, 0.11)),
        "tree": mix(fade(noise(0.9, 120, 1400) * (rng.random(int(RATE * 0.9)) > 0.5), 0.3, 0.25), (0.65, 1.4 * thud(55, 0.5))),
        "door": mix(0.5 * hull(tone(curve(240, 330, 260, seconds=0.35), 0.35, (1, 0.8, 0.6, 0.4)), 0.08, 0.1), (0.28, thud(110, 0.2))),
        "build": mix(thud(140, 0.15), (0.13, thud(170, 0.15)), 0.4 * fade(noise(0.25, 700, 4000), 0.001, 0.03)),
        "craft": mix(*[(i * 0.09, 0.5 * pluck(f, 0.5, 0.8)) for i, f in enumerate((523, 659, 784))]),
        "pickup": mix(0.5 * pluck(660, 0.25), (0.06, 0.5 * pluck(990, 0.35))),
        "click": 0.4 * fade(tone(900, 0.05), 0.001, 0.010),
        "goal": mix(*[(i * 0.12, 0.5 * pluck(f, 1.0, 0.7)) for i, f in enumerate((523, 659, 784, 1047))]),
        "win": mix(*[(i * 0.22, 0.45 * pluck(f, 1.8, 0.8)) for i, f in enumerate((392, 523, 659, 784, 1047))], (0.9, 0.5 * mix(*[pad(f, 3.2) for f in (262, 330, 392, 523)]))),
        "eat": mix(*[(i * 0.17, fade(noise(0.11, 300, 2400), 0.01, 0.03)) for i in range(3)]) * 0.7,
        "drink": mix(*[(i * 0.20, 0.6 * hull(tone(curve(260, 520, seconds=0.13), 0.13), 0.02, 0.05)) for i in range(3)]),
        "step_grass": 0.5 * fade(noise(0.13, 700, 4200), 0.02, 0.03),
        "step_hard": mix(0.6 * thud(150, 0.10), 0.3 * fade(noise(0.06, 400, 2600), 0.001, 0.012)),
        "splash": hull(noise(0.45, 350, 3200), 0.04, 0.35) * 0.7,
        "growl": hull(voice(curve(70, 95, 64, seconds=0.75), 0.75, 0.12, [(320, 90, 1), (760, 160, 0.5)], 0.5), 0.10, 0.25),
        "howl": hull(voice(curve(260, 430, 470, 455, 300, seconds=2.4), 2.4, 0.006, [(520, 160, 1), (1050, 220, 0.35)], 0.05), 0.35, 0.8),
        "roar": hull(voice(curve(95, 130, 110, 62, seconds=1.3), 1.3, 0.14, [(420, 140, 1), (900, 200, 0.7), (1900, 400, 0.25)], 0.7), 0.08, 0.5),
        "shout": hull(voice(curve(150, 215, 170, seconds=0.45), 0.45, 0.03, [(720, 110, 1), (1180, 140, 0.8), (2500, 300, 0.3)]), 0.03, 0.15),
        "hurt_animal": hull(voice(curve(520, 700, 380, seconds=0.28), 0.28, 0.03, [(900, 260, 1), (1700, 300, 0.5)]), 0.01, 0.14),
        "hurt_person": hull(voice(curve(200, 165, seconds=0.24), 0.24, 0.03, [(600, 110, 1), (1050, 140, 0.7)]), 0.01, 0.12),
        "death_animal": hull(voice(curve(430, 300, 150, seconds=0.8), 0.8, 0.05, [(700, 220, 1), (1400, 260, 0.4)]), 0.02, 0.5),
        "death_person": hull(voice(curve(190, 150, 85, seconds=0.9), 0.9, 0.04, [(560, 120, 1), (980, 150, 0.6)], 0.3), 0.02, 0.5),
        "horn": hull(tone(curve(174, 176, 220, 220, 220, seconds=1.8), 1.8, (1, 0.8, 0.6, 0.45, 0.3, 0.2)), 0.12, 0.6),
        "thunder": mix(fade(noise(3.0, 25, 260), 0.05, 0.9), 0.5 * fade(noise(0.5, 100, 1800), 0.01, 0.12)),
        "rain": rain(), "fire": fire(), "night": night(),
        "music_day": day_music(), "music_night": night_music(),
        # New ones come last, so the noise of the others stays the same.
        "shot": mix(1.2 * thud(75, 0.35), fade(noise(0.5, 200, 9000), 0.001, 0.05), 0.4 * fade(noise(0.7, 80, 900), 0.002, 0.16)),
        "deny": mix(0.5 * hull(tone(190, 0.14, (1, 0.6, 0.4)), 0.01, 0.03), (0.18, 0.5 * hull(tone(150, 0.2, (1, 0.6, 0.4)), 0.01, 0.05))),
        "geiger": mix(*[(s, fade(noise(0.012, 1800, 9000), 0.0005, 0.003)) for s in (0.0, 0.05, 0.16, 0.19, 0.33)]),
    }


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for name, x in sounds().items():
        x = np.clip(x / np.abs(x).max() * 0.85, -1, 1)
        raw = OUT / (name + ".wav")
        with wave.open(str(raw), "wb") as f:
            f.setnchannels(1)
            f.setsampwidth(2)
            f.setframerate(RATE)
            f.writeframes((x * 32767).astype("<i2").tobytes())
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", str(raw), "-c:a", "libvorbis", "-q:a", "3",
                        "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact", str(raw.with_suffix(".ogg"))], check=True)
        raw.unlink()
        print(name, round(len(x) / RATE, 2), "s")


if __name__ == "__main__":
    main()
