#!/usr/bin/env python3
"""WalkMap's own sounds for Replay your day, made from noise and tones
(no recordings, so nothing to license). Writes Media/Sound/*.ogg.

    python3 tools/Sound/make_sounds.py
"""
import os
import subprocess
import tempfile
import wave

import numpy as np

RATE = 44100
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "Media", "Sound")
rng = np.random.default_rng(1414)


def t(seconds):
    return np.arange(int(RATE * seconds)) / RATE


def lowpass(x, cutoff):
    # One-pole low-pass, run twice for a softer slope.
    a = np.exp(-2 * np.pi * cutoff / RATE)
    for _ in range(2):
        y = np.empty_like(x)
        prev = 0.0
        for i, v in enumerate(x):
            prev = (1 - a) * v + a * prev
            y[i] = prev
        x = y
    return x


def highpass(x, cutoff):
    return x - lowpass(x, cutoff)


def env(n, attack, decay):
    k = np.arange(n) / RATE
    rise = np.clip(k / max(attack, 1e-4), 0, 1)
    return rise * np.exp(-np.maximum(k - attack, 0) / decay)


def place(total, clip, at):
    start = int(at * RATE)
    end = min(len(total), start + len(clip))
    total[start:end] += clip[:end - start]


def norm(x, peak=0.8):
    m = np.max(np.abs(x)) or 1
    return x / m * peak


def fade(x, seconds=0.02):
    n = int(seconds * RATE)
    x[:n] *= np.linspace(0, 1, n)
    x[-n:] *= np.linspace(1, 0, n)
    return x


# ---------- the sounds
def footstep(seed):
    r = np.random.default_rng(seed)
    n = int(0.16 * RATE)
    crunch = highpass(lowpass(r.standard_normal(n), 2600), 250) * env(n, 0.004, 0.035)
    heel = np.sin(2 * np.pi * 85 * t(0.16)) * env(n, 0.002, 0.03) * 0.6
    return fade(norm(crunch + heel, 0.7), 0.005)


def gallop():
    # Three hooves, the beat of a canter.
    total = np.zeros(int(0.62 * RATE))
    for at, strength in ((0.0, 0.8), (0.11, 0.65), (0.22, 1.0)):
        n = int(0.12 * RATE)
        thump = np.sin(2 * np.pi * (110 + 40 * np.exp(-t(0.12) * 40)) * t(0.12)) * env(n, 0.001, 0.025)
        clop = highpass(lowpass(rng.standard_normal(n), 3500), 900) * env(n, 0.001, 0.012) * 0.7
        place(total, (thump + clop) * strength, at)
    return fade(norm(total, 0.75), 0.005)


def splash():
    n = int(0.7 * RATE)
    noise = rng.standard_normal(n)
    water = highpass(lowpass(noise, 3000), 400) * env(n, 0.03, 0.18)
    k = t(0.7)
    bubbles = sum(np.sin(2 * np.pi * f * k * (1 + 0.6 * k)) * env(n, 0.005, 0.04) * 0.15
                  * (k > d) for f, d in ((600, 0.05), (820, 0.12), (700, 0.22)))
    return fade(norm(water + bubbles, 0.6))


def wind():
    n = int(2.4 * RATE)
    k = t(2.4)
    noise = rng.standard_normal(n)
    swell = 0.5 - 0.5 * np.cos(2 * np.pi * k / 2.4)
    gust = 1 + 0.4 * np.sin(2 * np.pi * 0.9 * k)
    whoosh = lowpass(noise, 700) * swell * gust
    return fade(norm(whoosh, 0.55), 0.2)


def waves():
    n = int(2.8 * RATE)
    k = t(2.8)
    noise = rng.standard_normal(n)
    wash = lowpass(noise, 1100) * np.clip(np.sin(np.pi * k / 2.8), 0, 1) ** 2
    hiss = highpass(noise, 3000) * np.clip(np.sin(np.pi * (k - 0.9) / 1.6), 0, 1) ** 3 * 0.25
    return fade(norm(wash + hiss, 0.55), 0.2)


def ghost():
    k = t(2.6)
    wobble = 1 + 0.004 * np.sin(2 * np.pi * 5 * k)
    tone = (np.sin(2 * np.pi * 330 * wobble * k) + 0.5 * np.sin(2 * np.pi * 495 * wobble * k)
            + 0.3 * np.sin(2 * np.pi * 247 * k))
    shape = np.sin(np.pi * k / 2.6) ** 2
    airy = lowpass(rng.standard_normal(len(k)), 1800) * 0.15
    return fade(norm((tone + airy) * shape, 0.4), 0.2)


def kill():
    n = int(0.25 * RATE)
    k = t(0.25)
    body = np.sin(2 * np.pi * (70 + 90 * np.exp(-k * 30)) * k) * env(n, 0.001, 0.06)
    hit = lowpass(rng.standard_normal(n), 1500) * env(n, 0.001, 0.015) * 0.6
    return fade(norm(body + hit, 0.75), 0.005)


def death():
    k = t(2.2)
    n = len(k)
    toll = sum(a * np.sin(2 * np.pi * f * k) * np.exp(-k / d)
               for f, a, d in ((65, 1.0, 0.9), (98, 0.5, 0.7), (131, 0.35, 0.5), (156, 0.25, 0.4)))
    strike = lowpass(rng.standard_normal(n), 400) * env(n, 0.002, 0.05) * 0.5
    return fade(norm(toll + strike, 0.75), 0.05)


SOUNDS = {
    "Step1": lambda: footstep(1),
    "Step2": lambda: footstep(2),
    "Gallop": gallop,
    "Splash": splash,
    "Wind": wind,
    "Waves": waves,
    "Ghost": ghost,
    "Kill": kill,
    "Death": death,
}


def write(name, samples):
    os.makedirs(OUT, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, name + ".wav")
        with wave.open(path, "wb") as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(RATE)
            w.writeframes((np.clip(samples, -1, 1) * 32767).astype("<i2").tobytes())
        subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", path, "-c:a", "libvorbis",
                        "-q:a", "3", os.path.join(OUT, name + ".ogg")], check=True)


if __name__ == "__main__":
    for name, make in SOUNDS.items():
        write(name, make())
        print("Media/Sound/%s.ogg" % name)
