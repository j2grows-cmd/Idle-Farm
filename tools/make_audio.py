#!/usr/bin/env python3
"""Synthesizes every sound in the game: no samples, no third-party assets.

Usage (from the project folder):
    python3 tools/make_audio.py

Writes:
    assets/audio/sfx/*.wav            short mono effects, 44.1 kHz 16-bit
    assets/audio/music/farm_loop.ogg  seamless stereo music loop (needs ffmpeg)

Requires numpy. Tweak the functions below and re-run to change any sound.
"""
import os
import subprocess
import wave

import numpy as np

SR = 44100
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SFX_DIR = os.path.join(ROOT, "assets", "audio", "sfx")
MUSIC_DIR = os.path.join(ROOT, "assets", "audio", "music")
rng = np.random.default_rng(7)


# ------------------------------------------------------------------ helpers

def t_axis(dur):
    return np.arange(int(dur * SR)) / SR


def midi(n):
    return 440.0 * 2 ** ((n - 69) / 12)


def env(t, attack=0.003, decay=0.3):
    a = np.clip(t / max(attack, 1e-6), 0, 1)
    return a * np.exp(-np.maximum(t - attack, 0) / decay)


def lowpass(x, k):
    """Cheap smoothing filter: moving average of k samples."""
    if k <= 1:
        return x
    return np.convolve(x, np.ones(k) / k, mode="same")


def marimba(f, dur=0.5, decay=0.35):
    t = t_axis(dur)
    s = np.sin(2 * np.pi * f * t) * env(t, 0.002, decay)
    s += 0.25 * np.sin(2 * np.pi * f * 4.0 * t) * env(t, 0.001, decay * 0.18)
    s += 0.06 * np.sin(2 * np.pi * f * 9.9 * t) * env(t, 0.001, decay * 0.06)
    return s


def bell(f, dur=1.0, decay=0.5):
    t = t_axis(dur)
    s = np.sin(2 * np.pi * f * t) * env(t, 0.002, decay)
    s += 0.35 * np.sin(2 * np.pi * f * 2.76 * t) * env(t, 0.001, decay * 0.45)
    s += 0.15 * np.sin(2 * np.pi * f * 5.40 * t) * env(t, 0.001, decay * 0.25)
    return s


def kalimba(f, dur=0.6, decay=0.4):
    t = t_axis(dur)
    s = np.sin(2 * np.pi * f * t) * env(t, 0.002, decay)
    s += 0.12 * np.sin(2 * np.pi * f * 2 * t) * env(t, 0.002, decay * 0.5)
    s += 0.08 * np.sin(2 * np.pi * f * 5.3 * t) * env(t, 0.001, 0.03)
    return s


def sweep(f0, f1, dur, decay=None, shape="sine"):
    t = t_axis(dur)
    f = f0 * (f1 / f0) ** (t / dur)
    phase = 2 * np.pi * np.cumsum(f) / SR
    s = np.sin(phase)
    if shape == "tri":
        s = 2 / np.pi * np.arcsin(s)
    e = env(t, 0.002, decay) if decay else np.ones_like(t)
    return s * e


def noise(dur):
    return rng.uniform(-1, 1, int(dur * SR))


def mix(length, parts):
    """parts: list of (start_seconds, signal, gain)"""
    out = np.zeros(int(length * SR))
    for start, sig, gain in parts:
        i = int(start * SR)
        n = min(len(sig), len(out) - i)
        if n > 0:
            out[i:i + n] += sig[:n] * gain
    return out


def finish(x, peak=0.85, fade=0.01):
    x = x - np.mean(x)
    n = int(fade * SR)
    if n and len(x) > n:
        x[-n:] *= np.linspace(1, 0, n)
    m = np.max(np.abs(x)) or 1.0
    return x / m * peak


def write_wav(path, x, channels=1):
    data = (np.clip(x, -1, 1) * 32767).astype("<i2")
    with wave.open(path, "wb") as w:
        w.setnchannels(channels)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())


# ------------------------------------------------------------------ sound effects

def sfx_click():
    return finish(sweep(1500, 900, 0.035, 0.012) + 0.15 * lowpass(noise(0.035), 3) * env(t_axis(0.035), 0.001, 0.006), 0.5)


def sfx_open():
    return finish(sweep(320, 720, 0.12, 0.06) * 0.8 + 0.3 * sweep(640, 1440, 0.12, 0.04), 0.45)


def sfx_close():
    return finish(sweep(700, 300, 0.12, 0.06) * 0.8 + 0.3 * sweep(1400, 600, 0.12, 0.04), 0.4)


def sfx_plant():
    t = t_axis(0.18)
    thump = sweep(260, 90, 0.18, 0.05)
    dirt = lowpass(noise(0.18), 18) * env(t, 0.002, 0.03) * 3.0
    tick = sweep(1800, 1200, 0.18, 0.008) * 0.25
    return finish(thump + dirt + tick, 0.8)


def sfx_water():
    length = 0.42
    t = t_axis(length)
    shh = noise(length)
    shh = (lowpass(shh, 3) - lowpass(shh, 24)) * env(t, 0.03, 0.12) * 0.9
    parts = [(0, shh, 1.0)]
    for i in range(6):
        start = 0.02 + i * 0.045 + rng.uniform(0, 0.02)
        f0 = rng.uniform(500, 800)
        parts.append((start, sweep(f0, f0 * 2.2, 0.05, 0.025), 0.5))
    return finish(mix(length, parts), 0.7)


def sfx_harvest():
    parts = [
        (0.0, marimba(midi(79), 0.35, 0.18), 0.8),
        (0.06, marimba(midi(84), 0.5, 0.25), 1.0),
        (0.06, bell(midi(96), 0.4, 0.12), 0.12),
    ]
    return finish(mix(0.56, parts), 0.8)


def sfx_lucky():
    notes = [84, 88, 91, 96, 100]
    parts = [(i * 0.055, bell(midi(n), 0.7, 0.3), 0.8) for i, n in enumerate(notes)]
    for i in range(8):
        parts.append((0.1 + i * 0.05, sweep(3000 + i * 300, 5000, 0.04, 0.015), 0.08))
    return finish(mix(1.0, parts), 0.8)


def sfx_coin():
    def tone(f, dur, decay):
        t = t_axis(dur)
        return (np.sin(2 * np.pi * f * t) + 0.3 * np.sin(2 * np.pi * 3 * f * t)) * env(t, 0.002, decay)
    return finish(mix(0.45, [(0, tone(988, 0.07, 0.05), 0.7), (0.065, tone(1319, 0.38, 0.14), 1.0)]), 0.7)


def sfx_unlock():
    notes = [72, 76, 79, 84, 88]
    parts = [(i * 0.08, marimba(midi(n), 0.6, 0.3), 0.9) for i, n in enumerate(notes)]
    parts.append((0.32, bell(midi(96), 0.8, 0.3), 0.2))
    return finish(mix(1.1, parts), 0.8)


def sfx_expand():
    length = 1.3
    t = t_axis(0.6)
    wh = noise(0.6)
    # whoosh: band of noise that brightens as it swells
    wh = (lowpass(wh, 4) - lowpass(wh, 40)) * np.sin(np.pi * t / 0.6) ** 2
    parts = [(0, wh, 0.8)]
    for n in (60, 64, 67, 72):
        parts.append((0.42, bell(midi(n), 0.9, 0.45), 0.35))
    parts.append((0.42, marimba(midi(48), 0.8, 0.4), 0.5))
    return finish(mix(length, parts), 0.8)


def sfx_rebirth():
    length = 2.6
    scale = [60, 62, 64, 67, 69, 72, 74, 76, 79, 81, 84, 86, 88, 91, 93, 96]
    parts = [(i * 0.07, bell(midi(n), 0.8, 0.35), 0.45) for i, n in enumerate(scale)]
    t = t_axis(2.2)
    pad = sum(np.sin(2 * np.pi * midi(n) * t * d) for n in (60, 64, 67, 72) for d in (0.998, 1.002))
    pad *= np.clip(t / 0.6, 0, 1) * np.exp(-t / 0.9)
    parts.append((0.4, pad, 0.1))
    return finish(mix(length, parts), 0.8)


def sfx_error():
    a = sweep(220, 190, 0.09, 0.05, "tri")
    b = sweep(196, 165, 0.12, 0.06, "tri")
    return finish(mix(0.3, [(0, a, 1.0), (0.1, b, 1.0)]), 0.55)


def sfx_reward():
    parts = []
    for i in range(7):
        f = rng.choice([1319, 1568, 1760, 2093, 2349])
        parts.append((i * 0.06 + rng.uniform(0, 0.02), bell(f, 0.5, 0.15), 0.6))
    parts.append((0.0, marimba(midi(72), 0.5, 0.25), 0.6))
    parts.append((0.0, marimba(midi(79), 0.5, 0.25), 0.4))
    return finish(mix(0.95, parts), 0.8)


SFX = {
    "click": sfx_click, "open": sfx_open, "close": sfx_close, "plant": sfx_plant,
    "water": sfx_water, "harvest": sfx_harvest, "lucky": sfx_lucky, "coin": sfx_coin,
    "unlock": sfx_unlock, "expand": sfx_expand, "rebirth": sfx_rebirth, "error": sfx_error,
    "reward": sfx_reward,
}


# ------------------------------------------------------------------ music

BPM = 92
BEAT = 60.0 / BPM
BARS = 16
# One chord per bar: root note and chord tones (MIDI numbers).
CHORDS = [
    ("C", [60, 64, 67]), ("Am", [57, 60, 64]), ("F", [53, 57, 60]), ("G", [55, 59, 62]),
    ("C", [60, 64, 67]), ("Am", [57, 60, 64]), ("Dm", [50, 53, 57]), ("G", [55, 59, 62]),
    ("F", [53, 57, 60]), ("G", [55, 59, 62]), ("Em", [52, 55, 59]), ("Am", [57, 60, 64]),
    ("F", [53, 57, 60]), ("G", [55, 59, 62]), ("C", [60, 64, 67]), ("C", [60, 64, 67]),
]
# Melody: (bar, beat, length in beats, MIDI note)
MELODY = [
    (0, 0, 1, 76), (0, 1, 1, 79), (0, 2, .5, 76), (0, 2.5, .5, 74), (0, 3, 1, 72),
    (1, 0, 1.5, 69), (1, 1.5, .5, 72), (1, 2, 2, 76),
    (2, 0, 1, 77), (2, 1, .5, 76), (2, 1.5, .5, 74), (2, 2, 1, 72), (2, 3, 1, 69),
    (3, 0, 1.5, 74), (3, 1.5, .5, 71), (3, 2, 2, 67),
    (4, 0, 1, 76), (4, 1, 1, 79), (4, 2, .5, 81), (4, 2.5, .5, 79), (4, 3, 1, 76),
    (5, 0, 1, 76), (5, 1, .5, 74), (5, 1.5, .5, 72), (5, 2, 2, 69),
    (6, 0, 1, 77), (6, 1, 1, 81), (6, 2, .5, 77), (6, 2.5, .5, 76), (6, 3, 1, 74),
    (7, 0, 1, 71), (7, 1, 1, 74), (7, 2, 2, 79),
    (8, 0, 1.5, 81), (8, 1.5, .5, 79), (8, 2, 1, 77), (8, 3, 1, 76),
    (9, 0, 1.5, 74), (9, 1.5, .5, 76), (9, 2, 1, 74), (9, 3, 1, 71),
    (10, 0, 1, 79), (10, 1, 1, 76), (10, 2, 2, 71),
    (11, 0, 1, 72), (11, 1, 1, 76), (11, 2, 2, 81),
    (12, 0, .5, 81), (12, .5, .5, 79), (12, 1, 1, 77), (12, 2, 1, 72), (12, 3, 1, 77),
    (13, 0, 1, 79), (13, 1, .5, 77), (13, 1.5, .5, 76), (13, 2, 2, 74),
    (14, 0, 1, 76), (14, 1, 1, 74), (14, 2, 2, 72),
    (15, 3, .5, 67), (15, 3.5, .5, 74),
]


def place(buf, start_s, sig, gain, pan=0.0):
    """Adds a mono signal into a stereo loop buffer, wrapping around the end."""
    n = buf.shape[1]
    i = int(start_s * SR) % n
    left, right = gain * (1 - pan) * 0.5 ** 0.5 * 1.2, gain * (1 + pan) * 0.5 ** 0.5 * 1.2
    end = i + len(sig)
    if end <= n:
        buf[0, i:end] += sig * left
        buf[1, i:end] += sig * right
    else:
        k = n - i
        buf[0, i:] += sig[:k] * left
        buf[1, i:] += sig[:k] * right
        buf[0, :end - n] += sig[k:] * left
        buf[1, :end - n] += sig[k:] * right


def make_music():
    length = BARS * 4 * BEAT
    buf = np.zeros((2, int(length * SR)))
    bar = 4 * BEAT
    for b, (_, tones) in enumerate(CHORDS):
        t0 = b * bar
        # warm pad: detuned sines with slow swell
        dur = bar + 0.6
        t = t_axis(dur)
        shape = np.clip(t / 0.5, 0, 1) * np.clip((dur - t) / 0.6, 0, 1)
        for n in tones:
            f = midi(n)
            s = sum(np.sin(2 * np.pi * f * d * t + ph) for d, ph in ((0.997, 0), (1.003, 1.3)))
            s += 0.25 * np.sin(2 * np.pi * f * 2 * t)
            place(buf, t0, s * shape, 0.035, pan=-0.2 if n % 2 else 0.2)
        # bass: root on beats 1 and 3, a pickup on the "and" of 4
        root = tones[0] - 12 if tones[0] >= 55 else tones[0]
        for beat, gain in ((0, 0.22), (2, 0.18), (3.5, 0.1)):
            f = midi(root if beat != 3.5 else root + 7)
            tt = t_axis(BEAT * 1.6)
            s = (np.sin(2 * np.pi * f * tt) + 0.3 * np.sin(4 * np.pi * f * tt)) * env(tt, 0.01, 0.45)
            place(buf, t0 + beat * BEAT, s, gain)
        # kalimba arpeggio in eighth notes
        arp = [tones[0] + 12, tones[1] + 12, tones[2] + 12, tones[1] + 12,
               tones[0] + 24, tones[2] + 12, tones[1] + 12, tones[2] + 12]
        for i, n in enumerate(arp):
            vel = 0.07 if i % 2 == 0 else 0.05
            place(buf, t0 + i * BEAT / 2, kalimba(midi(n), 0.7, 0.3), vel, pan=0.45)
        # soft shaker on off-beats
        for i in range(8):
            tt = t_axis(0.06)
            s = noise(0.06)
            s = (s - lowpass(s, 6)) * env(tt, 0.004, 0.018)
            place(buf, t0 + (i + 0.5) * BEAT / 2 + 0.0, s, 0.05 if i % 2 else 0.035, pan=-0.3)
    for b, beat, dur, n in MELODY:
        start = (b * 4 + beat) * BEAT
        sig = marimba(midi(n), dur * BEAT + 0.8, 0.28 + 0.12 * dur)
        place(buf, start, sig, 0.2, pan=-0.35)
        place(buf, start + 0.23, sig, 0.05, pan=0.5)  # gentle echo
    peak = np.max(np.abs(buf)) or 1.0
    return buf / peak * 0.8


def main():
    os.makedirs(SFX_DIR, exist_ok=True)
    os.makedirs(MUSIC_DIR, exist_ok=True)
    for name, fn in SFX.items():
        path = os.path.join(SFX_DIR, name + ".wav")
        write_wav(path, fn())
        print("wrote", os.path.relpath(path, ROOT))
    music = make_music()
    tmp = os.path.join(MUSIC_DIR, "_farm_loop.wav")
    interleaved = np.empty(music.shape[1] * 2)
    interleaved[0::2] = music[0]
    interleaved[1::2] = music[1]
    write_wav(tmp, interleaved, channels=2)
    out = os.path.join(MUSIC_DIR, "farm_loop.ogg")
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", tmp, "-c:a", "libvorbis", "-q:a", "5", out], check=True)
    os.remove(tmp)
    print("wrote", os.path.relpath(out, ROOT), "(%.1fs loop)" % (music.shape[1] / SR))


if __name__ == "__main__":
    main()
