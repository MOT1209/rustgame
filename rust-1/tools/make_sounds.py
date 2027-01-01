"""Makes every sound of the game from noise and sine waves, so there is nothing
to license. Run from the project folder: python tools/make_sounds.py"""
import wave
import numpy as np

RATE = 22050
rng = np.random.default_rng(7)


def t(s): return np.arange(int(RATE * s)) / RATE
def noise(s): return rng.uniform(-1, 1, int(RATE * s))
def decay(s, k): return np.exp(-k * t(s))
def tone(freq, s, shape=np.sin):
    f = np.broadcast_to(freq, (int(RATE * s),))
    return shape(2 * np.pi * np.cumsum(f) / RATE)
def low(x, k):
    """Moving average: takes the sharp highs away."""
    return np.convolve(x, np.ones(k) / k, "same")
def high(x, k): return x - low(x, k)
def saw(p): return 2 * ((p / (2 * np.pi)) % 1) - 1
def fade(x, a=0.005, b=0.03):
    x = x.copy(); n = max(1, int(RATE * a)); m = max(1, int(RATE * b))
    x[:n] *= np.linspace(0, 1, n); x[-m:] *= np.linspace(1, 0, m); return x
def mix(s, *parts):
    out = np.zeros(int(RATE * s))
    for at, x in parts:
        i = int(RATE * at); n = min(len(x), len(out) - i); out[i:i + n] += x[:n]
    return out
def save(name, x, loud=0.8, loop=False):
    if not loop: x = fade(x)
    x = x / max(1e-6, np.abs(x).max()) * loud
    with wave.open(f"assets/sounds/{name}.wav", "wb") as f:
        f.setnchannels(1); f.setsampwidth(2); f.setframerate(RATE)
        f.writeframes((x * 32767).astype("<i2").tobytes())
def round_loop(x, s=0.6):
    """Blends the end into the start so the loop has no seam."""
    n = int(RATE * s); k = np.linspace(0, 1, n)
    head = x[:n] * k + x[-n:] * (1 - k)
    return np.concatenate([head, x[n:-n]])


# --- tools and things ---
save("chop", low(noise(.22), 9) * decay(.22, 26) + tone(150 * decay(.22, 6), .22) * decay(.22, 22), .9)
save("stone", high(noise(.2), 5) * decay(.2, 38) * .7 + tone(820, .2) * decay(.2, 45) * .5 + tone(210, .2) * decay(.2, 30), .8)
save("metal", sum(tone(f, .5) * decay(.5, k) for f, k in [(1240, 11), (1873, 15), (2710, 21), (410, 18)]) + high(noise(.5), 4) * decay(.5, 50), .6)
save("leaves", high(noise(.28), 7) * decay(.28, 15) * (1 + .6 * np.sin(2 * np.pi * 31 * t(.28))), .45)
save("break", mix(.5, (0, low(noise(.4), 6) * decay(.4, 13)), (.06, low(noise(.3), 4) * decay(.3, 22)), (.13, tone(95, .3) * decay(.3, 14))), .9)
save("place", mix(.3, (0, tone(130 * decay(.3, 5), .3) * decay(.3, 18)), (0, low(noise(.2), 8) * decay(.2, 30))), .8)
save("craft", mix(.5, (0, tone(660, .16) * decay(.16, 14)), (.1, tone(880, .18) * decay(.18, 12)), (.2, tone(1320, .3) * decay(.3, 10))), .45)
save("pickup", mix(.22, (0, tone(520, .1) * decay(.1, 18)), (.06, tone(780, .16) * decay(.16, 18))), .4)
save("click", high(noise(.04), 3) * decay(.04, 130), .4)
save("card", mix(.5, (0, tone(1400, .1)), (.16, tone(1400, .1)), (.3, tone(2100, .18))), .3)
save("deny", tone(190, .3, lambda p: np.sign(np.sin(p))) * decay(.3, 5), .25)
save("door", mix(.5, (0, low(tone(np.linspace(260, 170, int(RATE * .3)), .3, saw) * .3 * (.6 + .4 * np.sin(2 * np.pi * 17 * t(.3))), 6)), (.3, tone(90, .2) * decay(.2, 20))), .6)
save("eat", mix(.55, *[(x, low(noise(.1), 5) * decay(.1, 34)) for x in (0, .17, .34)]), .6)
save("drink", mix(.6, *[(x, tone(np.linspace(300, 520, int(RATE * .1)), .1) * decay(.1, 18)) for x in (0, .18, .36)]), .5)
save("step", low(noise(.12), 12) * decay(.12, 34), .35)
save("step_wood", mix(.14, (0, tone(115, .12) * decay(.12, 34)), (0, low(noise(.1), 7) * decay(.1, 48) * .5)), .4)
save("splash", low(noise(.45), 4) * decay(.45, 9), .5)

# --- weapons ---
save("swing", low(noise(.24), 7) * np.sin(np.pi * t(.24) / .24) ** 2, .4)
save("punch", mix(.2, (0, tone(140 * decay(.2, 8), .2) * decay(.2, 24)), (0, low(noise(.1), 10) * decay(.1, 36))), .9)
save("draw", low(tone(np.linspace(140, 260, int(RATE * .5)), .5, saw), 8) * (.5 + .5 * np.sin(2 * np.pi * 23 * t(.5))) * .5, .25)
save("bow", mix(.35, (0, tone(190, .35) * decay(.35, 18)), (0, high(noise(.2), 6) * decay(.2, 24) * .5)), .7)
save("stick", mix(.16, (0, tone(230, .14) * decay(.14, 38)), (0, noise(.03) * .4)), .7)
save("shot", mix(.7, (0, noise(.12) * decay(.12, 26) * 1.4), (0, low(noise(.7), 14) * decay(.7, 8) * 1.5), (0, tone(85 * decay(.4, 4), .4) * decay(.4, 11))), .95)

# --- voices ---
def voice(f, s, rough=.15, k=8): return low(tone(f * (1 + rough * low(noise(s), 90) * 3), s, saw), k)
n = lambda s: int(RATE * s)
bend = np.concatenate([np.linspace(280, 520, n(.45)), np.linspace(520, 500, n(.9)), np.linspace(500, 330, n(.65))])
howl = (tone(bend * (1 + .012 * np.sin(2 * np.pi * 5.5 * t(2.0))[:len(bend)]), len(bend) / RATE) + .25 * tone(bend * 2, len(bend) / RATE))
save("howl", howl * np.interp(np.linspace(0, 1, len(howl)), [0, .1, .7, 1], [0, 1, .8, 0]), .7)
save("growl", voice(70, 1.2, .3, 14) * (.6 + .4 * np.sin(2 * np.pi * 27 * t(1.2))) * np.sin(np.pi * t(1.2) / 1.2), .9)
save("snort", mix(.5, (0, low(noise(.18), 6) * decay(.18, 12)), (.22, low(noise(.26), 8) * decay(.26, 9))), .7)
save("bite", mix(.3, (0, voice(120, .2, .3) * decay(.2, 10)), (.09, high(noise(.08), 4) * decay(.08, 50))), .8)
save("hurt_animal", voice(np.linspace(420, 220, n(.35)), .35, .2) * decay(.35, 6), .7)
save("hurt", low(tone(np.linspace(230, 140, n(.28)), .28, saw), 12) * decay(.28, 8) + low(noise(.28), 12) * decay(.28, 14) * .4, .7)
save("fall", mix(.5, (0, tone(75, .35) * decay(.35, 12)), (.05, low(noise(.3), 12) * decay(.3, 13))), .8)
save("alert", mix(.6, (0, tone(620, .14)), (.2, tone(620, .14)), (.4, tone(820, .18))), .3)
save("geiger", mix(.5, *[(x, high(noise(.008), 3)) for x in np.sort(rng.uniform(0, .48, 9))]), .35)
save("thunder", low(noise(3.2), 60) * np.interp(t(3.2), [0, .08, .5, .9, 3.2], [0, 1, .4, .8, 0]), .95)
save("win", mix(1.2, *[(i * .12, tone(f, .6) * decay(.6, 5)) for i, f in enumerate([523, 659, 784, 1047])]), .45)

# --- background, as loops ---
S = 8.0
slow = lambda s, a, b, k: a + b * low(noise(s), int(RATE * k)) / max(1e-6, np.abs(low(noise(s), int(RATE * k))).max())
save("wind", round_loop(low(noise(S), 28) * slow(S, .6, .4, .7)), .5, True)
save("rain", round_loop(high(noise(S), 9) * .5 + low(noise(S), 5) * .5), .45, True)
fire = low(noise(5.0), 30) * .6
for x in rng.uniform(0, 4.9, 60):
    c = high(noise(.02), 3) * decay(.02, 160) * rng.uniform(.3, 1); i = int(x * RATE); fire[i:i + len(c)] += c * .5
save("fire", round_loop(fire), .5, True)
crick = np.zeros(n(6.0))
for who, f in enumerate([4100, 3650, 4600]):
    for k in np.arange(.2 + who * .31, 5.5, .95 + who * .27):
        c = tone(f, .34) * (np.sin(2 * np.pi * 26 * t(.34)) > 0) * np.sin(np.pi * t(.34) / .34) * (.5 - .12 * who); i = int(k * RATE); crick[i:i + len(c)] += c
save("crickets", low(crick, 2), .3, True)
birds = np.zeros(n(9.0))
for k in [.4, .75, 2.3, 4.1, 4.4, 4.7, 6.6, 7.9]:
    f0 = rng.uniform(2300, 3600); s = .14
    c = tone(f0 + rng.uniform(300, 800) * np.sin(np.pi * t(s) / s * rng.integers(1, 3)), s) * np.sin(np.pi * t(s) / s) * rng.uniform(.3, 1); i = int(k * RATE); birds[i:i + len(c)] += c
save("birds", birds, .25, True)

# --- music: slow chords and a few plucked notes ---
L = 38.4; bar = 4.8; song = np.zeros(n(L))
chords = [(110, 164.8, 220, 261.6), (87.3, 174.6, 220, 261.6), (130.8, 164.8, 196, 261.6), (98, 146.8, 196, 246.9)] * 2
scale = [440, 523.3, 587.3, 659.3, 784, 880]
for i, ch in enumerate(chords):
    s = bar * 1.25; env = np.interp(t(s), [0, 1.5, bar, s], [0, 1, .8, 0])
    for f in ch:
        pad = (tone(f * 1.002, s) + tone(f * .998, s) + .3 * tone(f * 2, s)) * env * .16
        idx = (int(i * bar * RATE) + np.arange(len(pad))) % len(song); song[idx] += pad
    for beat in (0.0, 1.2, 1.8, 3.0, 3.6):
        if rng.random() < .72:
            f = scale[rng.integers(0, 6)]; p = (tone(f, 1.6) + .35 * tone(f * 2, 1.6)) * decay(1.6, 3.2) * .22
            idx = (int((i * bar + beat) * RATE) + np.arange(len(p))) % len(song); song[idx] += p
save("music", song, .6, True)
