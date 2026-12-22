"""Synthesises the game's few close sounds into audio/*.wav (mono, 44.1 kHz, 16-bit).

    python tools/sfx.py

Short near sounds that sit under the music: a fingertip on wood, wax, parchment, a blade,
a drip, a breath, a creak, a bell far away. Dark on purpose (little above 3 kHz), with a room's echo. Everything is made from
filtered noise and decaying partials, so no outside recordings are needed.
"""
import wave
from pathlib import Path

import numpy as np

SR = 44100
OUT = Path(__file__).resolve().parent.parent / "audio"
rng = np.random.default_rng(7)


def t(sec):
    return np.arange(int(SR * sec)) / SR


def env(n, a=0.005, d=0.2, curve=4.0):
    x = np.arange(n) / SR
    att = np.clip(x / max(a, 1e-4), 0, 1)
    dec = np.exp(-curve * np.maximum(x - a, 0) / max(d, 1e-4))
    return att * dec


def noise(n):
    return rng.standard_normal(n)


def lowpass(x, cut):
    # one-pole, run twice
    a = np.exp(-2 * np.pi * cut / SR)
    for _ in range(2):
        y = np.empty_like(x)
        acc = 0.0
        for i, v in enumerate(x):
            acc = (1 - a) * v + a * acc
            y[i] = acc
        x = y
    return x


def highpass(x, cut):
    return x - lowpass(x, cut)


def band(x, lo, hi):
    return lowpass(highpass(x, lo), hi)


def norm(x, peak=0.8):
    m = np.max(np.abs(x)) or 1.0
    return x / m * peak


def save(name, x, peak=0.8):
    OUT.mkdir(exist_ok=True)
    x = norm(x, peak)
    fade = min(len(x), int(SR * 0.01))
    x[-fade:] *= np.linspace(1, 0, fade)
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((x * 32767).astype(np.int16).tobytes())
    print("ok", name)


def room(x, sec=0.5, wet=0.3, cut=1800):
    """The echo of a log room (short, dark) or of a well (long). Keeps the dry sound in front."""
    n = int(SR * sec)
    ir = lowpass(rng.standard_normal(n), cut) * np.exp(-5 * np.arange(n) / n)
    ir[:int(SR * 0.008)] = 0
    ir /= np.sqrt(np.sum(ir ** 2))
    size = len(x) + n
    echo = np.fft.irfft(np.fft.rfft(x, size) * np.fft.rfft(ir, size), size)
    dry = np.concatenate([x, np.zeros(n)])
    return dry + echo * wet


def modes(sec, parts):
    """Struck wood, bone or metal: (frequency, level, decay) partials. Bodies sit above 200 Hz for phone speakers."""
    n, tt = int(SR * sec), t(sec)
    return sum(np.sin(2 * np.pi * f * tt) * a * env(n, 0.002, d, 5) for f, a, d in parts)


def at(x, sec, total):
    """x placed sec seconds into a silence of total seconds."""
    out = np.zeros(int(SR * total))
    i = int(SR * sec)
    k = min(len(x), len(out) - i)
    out[i:i + k] = x[:k]
    return out


def card():  # a card drawn from a leather satchel: a soft dark slide, then it settles
    n = int(SR * 0.26)
    slide = band(noise(n), 350, 2200) * env(n, 0.008, 0.13, 3)
    settle = at(modes(0.12, [(260, 1, 0.05), (510, 0.4, 0.03)]), 0.12, 0.26)
    return room(norm(slide, 0.8) + settle * 0.35, 0.4, 0.22, 1500)


def pick():  # a press: a fingertip on an old table
    n = int(SR * 0.14)
    knock = modes(0.14, [(235, 1, 0.07), (430, 0.5, 0.045), (760, 0.2, 0.025)])
    skin = norm(lowpass(noise(n), 1100) * env(n, 0.003, 0.03, 5), 0.35)
    return room(knock + skin, 0.45, 0.28, 1400)


def hit():  # a blow into flesh: low thud and a wet slap
    n = int(SR * 0.4)
    tt = t(0.4)
    thud = np.sin(2 * np.pi * (75 * tt + 2.4 * (1 - np.exp(-tt * 28)))) * env(n, 0.002, 0.2, 4)
    meat = modes(0.4, [(210, 0.5, 0.09), (340, 0.25, 0.06)])
    slap = norm(band(noise(n), 250, 1700) * env(n, 0.002, 0.07, 5), 0.6)
    return room(thud + meat + slap, 0.5, 0.25, 1300)


def blocked():  # stopped by a guard: an axe in an oak shield
    n = int(SR * 0.3)
    x = modes(0.3, [(165, 1, 0.12), (290, 0.8, 0.1), (610, 0.35, 0.05), (980, 0.12, 0.03)])
    return room(x + norm(band(noise(n), 400, 1900) * env(n, 0.001, 0.03, 5), 0.45), 0.5, 0.3, 1600)


def cut():  # a part severed: a heavy chop, bone giving way and a wet tear
    n = int(SR * 0.7)
    tt = t(0.7)
    chop = np.sin(2 * np.pi * (60 * tt + 3.5 * (1 - np.exp(-tt * 22)))) * env(n, 0.001, 0.28, 4)
    x = chop + norm(band(noise(n), 250, 1500) * env(n, 0.07, 0.28, 3), 0.45)
    for sec, level in [(0.0, 0.8), (0.035, 0.5), (0.085, 0.6), (0.12, 0.3)]:
        f = 480 + 300 * rng.random()
        x = x + at(modes(0.08, [(f, 1, 0.02), (f * 2.3, 0.5, 0.012)]), sec, 0.7) * level
    return room(x, 0.6, 0.28, 1500)


def thump():  # the part falls on the table
    n = int(SR * 0.3)
    x = modes(0.3, [(95, 1, 0.13), (230, 0.6, 0.08), (410, 0.25, 0.05)])
    return room(x + norm(lowpass(noise(n), 800) * env(n, 0.002, 0.05, 5), 0.4), 0.5, 0.28, 1200)


def hurt():  # the hunter is struck: a breath forced out
    n = int(SR * 0.5)
    breath = norm(band(noise(n), 350, 1400) * env(n, 0.03, 0.24, 3), 0.7)
    body = modes(0.5, [(90, 0.8, 0.15), (220, 0.5, 0.09)])
    return room(breath + body, 0.5, 0.22, 1200)


def seal():  # a stamp pressed into warm wax: a dull weight, a soft squash, a faint low ring in D
    n = int(SR * 0.6)
    weight = modes(0.6, [(110, 1, 0.12), (240, 0.6, 0.08)])
    squash = norm(lowpass(noise(n), 750) * env(n, 0.035, 0.13, 4), 0.55)
    ring = modes(0.6, [(293.7, 0.16, 0.5), (440, 0.07, 0.4)])
    return room(weight + squash + ring, 0.7, 0.32, 1300)


def page():  # a heavy parchment leaf turned
    n = int(SR * 0.55)
    tt = t(0.55)
    rustle = lowpass(np.abs(noise(n)), 22)
    rustle = rustle / rustle.max()
    lift = np.exp(-((tt - 0.02) / 0.09) ** 2) + 0.8 * np.exp(-((tt - 0.25) / 0.08) ** 2)
    return room(band(noise(n), 400, 2600) * rustle * lift, 0.4, 0.22, 1700)


def coin():  # old silver dropped into a purse: three dull coins
    x = np.zeros(int(SR * 0.7))
    for sec, f, level in [(0.0, 1180, 1.0), (0.075, 1420, 0.7), (0.17, 1060, 0.5)]:
        x = x + at(modes(0.4, [(f, 1, 0.16), (f * 1.52, 0.5, 0.11), (f * 2.31, 0.2, 0.06), (260, 0.5, 0.04)]), sec, 0.7) * level
    return room(lowpass(x, 3200), 0.5, 0.25, 2000)


def drip():  # a drop falling into a well
    n = int(SR * 0.3)
    tt = t(0.3)
    f = 520 + 600 * np.exp(-tt * 20)
    return room(np.sin(2 * np.pi * np.cumsum(f) / SR) * env(n, 0.002, 0.09, 5), 1.6, 0.4, 1500)


def creak():  # old wood: grains slipping one by one, not a steady buzz
    total = 1.3
    x = np.zeros(int(SR * total))
    sec = 0.05
    while sec < 1.15:
        swell = np.sin(np.pi * sec / 1.2)
        x += at(modes(0.05, [(370, 1, 0.014), (640, 0.6, 0.01), (1150, 0.25, 0.006)]), sec, total) * swell * rng.uniform(0.5, 1)
        sec += rng.uniform(0.8, 1.25) / (28 + 45 * swell)
    return room(x, 0.8, 0.3, 1500)


def bell():  # a far cracked church bell in D
    n = int(SR * 4)
    tt = t(4)
    x = sum(np.sin(2 * np.pi * f * tt) * a * env(n, 0.006, d, 3) for f, a, d in [
        (146.8, 0.7, 3.8), (293.7, 1, 3.2), (295.1, 0.5, 3.0), (349.2, 0.5, 2.2), (440, 0.3, 1.6), (587.3, 0.25, 1.1), (811, 0.1, 0.5)])
    return room(lowpass(x, 1500), 2.0, 0.35, 1000)


def breath():  # the beast's slow breath behind the reeds
    tt = t(2.6)
    draw = np.clip(np.sin(np.pi * tt / 1.1), 0, 1) ** 2 * (tt < 1.1)
    out = np.clip(np.sin(np.pi * (tt - 1.25) / 1.3), 0, 1) ** 2 * (tt > 1.25)
    n = len(tt)
    return room(band(noise(n), 250, 900) * draw * 0.7 + band(noise(n), 120, 600) * out * 1.2, 0.9, 0.3, 900)


def wind():  # a long low wind for the map and the village, loops
    n = int(SR * 8)
    tt = t(8)
    x = lowpass(noise(n), 380)
    am = 0.55 + 0.25 * np.sin(2 * np.pi * tt / 8) + 0.2 * np.sin(2 * np.pi * 3 * tt / 8)
    x = x * am
    # make the loop seamless
    k = int(SR * 0.5)
    x[:k] = x[:k] * np.linspace(0, 1, k) + x[-k:] * np.linspace(1, 0, k)
    return x[:-k]


def water():  # the Miller's rising water
    n = int(SR * 1.2)
    x = lowpass(noise(n), 700) * env(n, 0.3, 0.8, 2)
    tt = t(1.2)
    bub = sum(np.sin(2 * np.pi * (300 + 500 * k) * tt) * env(n, 0.1 * k, 0.05, 5) * 0.2 for k in range(1, 5))
    return room(x + bub, 0.8, 0.3, 1000)


def cursed():  # a hex in the satchel: a low dissonant hum with a whisper in it
    n = int(SR * 1.3)
    tt = t(1.3)
    hum = sum(np.sin(2 * np.pi * f * tt) * a for f, a in [(146.8, 1), (155.6, 0.9), (293.7, 0.4), (311.1, 0.35)])
    whisper = norm(band(noise(n), 500, 1600) * (0.5 + 0.5 * np.sin(2 * np.pi * 5 * tt)), 0.6)
    return room((hum + whisper) * env(n, 0.25, 0.9, 2.5), 1.2, 0.35, 1200)


if __name__ == "__main__":
    for name, fn in [("card", card), ("pick", pick), ("hit", hit), ("blocked", blocked), ("cut", cut), ("thump", thump),
                     ("hurt", hurt), ("seal", seal), ("page", page), ("coin", coin), ("drip", drip), ("creak", creak),
                     ("bell", bell), ("breath", breath), ("wind", wind), ("water", water), ("cursed", cursed)]:
        save(name, fn(), {"wind": 0.5, "breath": 0.5, "pick": 0.4, "seal": 0.5, "card": 0.6, "page": 0.6}.get(name, 0.8))
