"""Synthesises the game's few close sounds into audio/*.wav (mono, 44.1 kHz, 16-bit).

    python tools/sfx.py

Silence is the main device: there is no music in a fight, only short near sounds –
paper, wax, a blade, a drip, a breath, a creak, a bell far away. Everything is made from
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


def card():  # a card slid off the hand: dry paper swish
    n = int(SR * 0.22)
    x = band(noise(n), 1800, 7000) * env(n, 0.03, 0.12, 3)
    return x


def pick():  # a card lifted: a short paper tick
    n = int(SR * 0.08)
    return band(noise(n), 2500, 9000) * env(n, 0.002, 0.03, 5)


def hit():  # a blow into flesh: low thud and a wet slap
    n = int(SR * 0.35)
    tt = t(0.35)
    thud = np.sin(2 * np.pi * (70 + 60 * np.exp(-tt * 30)) * tt) * env(n, 0.002, 0.18, 4)
    slap = band(noise(n), 300, 2500) * env(n, 0.001, 0.05, 5) * 0.6
    return thud + slap


def blocked():  # stopped by a guard: wood knock
    n = int(SR * 0.25)
    tt = t(0.25)
    x = sum(np.sin(2 * np.pi * f * tt) * a for f, a in [(220, 1), (470, 0.5), (910, 0.25)]) * env(n, 0.001, 0.09, 5)
    return x + band(noise(n), 800, 3000) * env(n, 0.001, 0.02, 5) * 0.4


def cut():  # a part severed: a heavy chop and a short tear
    n = int(SR * 0.6)
    tt = t(0.6)
    chop = np.sin(2 * np.pi * (55 + 90 * np.exp(-tt * 25)) * tt) * env(n, 0.001, 0.25, 4)
    crack = band(noise(n), 1500, 6000) * env(n, 0.001, 0.03, 6) * 0.9
    tear = band(noise(n), 400, 2200) * env(n, 0.06, 0.25, 3) * 0.35
    return chop + crack + tear


def thump():  # the part falls on the table
    n = int(SR * 0.3)
    tt = t(0.3)
    return np.sin(2 * np.pi * (90 + 40 * np.exp(-tt * 40)) * tt) * env(n, 0.002, 0.1, 5) + band(noise(n), 200, 900) * env(n, 0.001, 0.04, 5) * 0.4


def hurt():  # the hunter is struck: a breath forced out
    n = int(SR * 0.45)
    breath = band(noise(n), 500, 1800) * env(n, 0.01, 0.22, 3)
    tt = t(0.45)
    body = np.sin(2 * np.pi * 95 * tt) * env(n, 0.001, 0.12, 5) * 0.7
    return breath + body


def seal():  # wax pressed: soft squash and a click
    n = int(SR * 0.3)
    squash = lowpass(noise(n), 900) * env(n, 0.02, 0.12, 4)
    tt = t(0.3)
    click = np.sin(2 * np.pi * 1400 * tt) * env(n, 0.001, 0.015, 6) * 0.3
    return squash + click


def page():  # a page turned
    n = int(SR * 0.4)
    x = band(noise(n), 900, 6000)
    am = 0.6 + 0.4 * np.sin(2 * np.pi * 18 * t(0.4))
    return x * am * env(n, 0.08, 0.2, 3)


def coin():  # silver on wood
    n = int(SR * 0.7)
    tt = t(0.7)
    return sum(np.sin(2 * np.pi * f * tt) * a * env(n, 0.001, d, 4) for f, a, d in [(2350, 1, 0.4), (3720, 0.6, 0.3), (5110, 0.3, 0.2)])


def drip():  # a drop falling into water
    n = int(SR * 0.4)
    tt = t(0.4)
    f = 900 + 1200 * np.exp(-tt * 18)
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * env(n, 0.001, 0.08, 5)


def creak():  # old wood
    n = int(SR * 1.1)
    tt = t(1.1)
    f0 = 140 + 25 * np.sin(2 * np.pi * 0.9 * tt)
    pulses = np.sign(np.sin(2 * np.pi * np.cumsum(f0) / SR))
    x = band(pulses, 300, 2500) * (0.5 + 0.5 * np.sin(np.pi * tt / 1.1))
    return x * env(n, 0.2, 0.9, 1.5)


def bell():  # a far church bell
    n = int(SR * 3.5)
    tt = t(3.5)
    x = sum(np.sin(2 * np.pi * f * tt) * a * env(n, 0.003, d, 3) for f, a, d in [(196, 1, 3.0), (392, 0.5, 2.2), (466, 0.35, 1.6), (587, 0.25, 1.2), (784, 0.15, 0.8)])
    return lowpass(x, 2200)


def breath():  # the beast's slow breath, for the silence of a fight
    n = int(SR * 2.4)
    tt = t(2.4)
    shape = np.clip(np.sin(np.pi * tt / 1.1), 0, 1) ** 2 + 0.7 * np.clip(np.sin(np.pi * (tt - 1.2) / 1.1), 0, 1) ** 2
    return band(noise(n), 150, 900) * shape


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
    return x + bub


def cursed():  # a hex in the satchel: a low dissonant hum
    n = int(SR * 1.0)
    tt = t(1.0)
    return (np.sin(2 * np.pi * 110 * tt) + np.sin(2 * np.pi * 116.5 * tt) + 0.5 * np.sin(2 * np.pi * 233 * tt)) * env(n, 0.15, 0.7, 2)


if __name__ == "__main__":
    for name, fn in [("card", card), ("pick", pick), ("hit", hit), ("blocked", blocked), ("cut", cut), ("thump", thump),
                     ("hurt", hurt), ("seal", seal), ("page", page), ("coin", coin), ("drip", drip), ("creak", creak),
                     ("bell", bell), ("breath", breath), ("wind", wind), ("water", water), ("cursed", cursed)]:
        save(name, fn(), 0.5 if name in ("wind", "breath") else 0.8)
