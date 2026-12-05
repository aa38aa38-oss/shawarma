#!/usr/bin/env python3
"""合成打擊感音效與開場的災難片音效 (純程式合成，不需要外部素材)。

  python3 tools/make_sfx.py
"""
import os, wave
import numpy as np

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "game", "assets")
SR = 22050
rng = np.random.default_rng(7)


def tt(d):
    return np.linspace(0, d, int(SR * d), endpoint=False)


def noise(t):
    return rng.uniform(-1, 1, len(t))


def lowpass(x, cut):
    cut = np.broadcast_to(cut, x.shape)
    a = 1 - np.exp(-2 * np.pi * cut / SR)
    y, s = np.empty_like(x), 0.0
    for i in range(len(x)):
        s += a[i] * (x[i] - s)
        y[i] = s
    return y


def highpass(x, cut):
    return x - lowpass(x, cut)


def sweep(f0, f1, t):
    f = f0 * (f1 / f0) ** (t / t[-1])
    return np.sin(2 * np.pi * np.cumsum(f) / SR)


def save(name, x, vol=0.9):
    x = x / (np.abs(x).max() + 1e-9) * vol
    fade = min(len(x), 200)
    x[-fade:] *= np.linspace(1, 0, fade)
    with wave.open(os.path.join(OUT, name), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((x * 32767).astype(np.int16).tobytes())
    print(name)


# 切肉：高頻「唰」+ 低頻「啪」+ 一點脆脆的顆粒
t = tt(0.2)
shk = highpass(noise(t), 2500) * np.exp(-t * 28)
thud = sweep(190, 55, t) * np.exp(-t * 24)
crisp = lowpass(noise(t) * (rng.uniform(0, 1, len(t)) > 0.93), 5000) * np.exp(-t * 14)
save("sfx_slice.wav", np.tanh((shk * 0.8 + thud * 1.1 + crisp * 1.6) * 1.6), 0.85)

# 大斬：更厚、更低，帶金屬刀鳴
t = tt(0.42)
body = sweep(150, 32, t) * np.exp(-t * 9)
tear = lowpass(noise(t), np.linspace(7000, 500, len(t))) * np.exp(-t * 12)
ring = (np.sin(2 * np.pi * 1760 * t) + np.sin(2 * np.pi * 2637 * t)) * np.exp(-t * 14)
save("sfx_heavy.wav", np.tanh((body * 1.6 + tear + ring * 0.22) * 2.0), 0.95)

# 斬殺：刀鳴 → 靜一下 → 爆
t = tt(1.3)
sh = highpass(noise(t), 3500) * np.exp(-t * 22) + np.sin(2 * np.pi * 2200 * t) * np.exp(-t * 10) * 0.5
d = np.maximum(t - 0.22, 0)
boom = (sweep(110, 24, t) * 1.5 + lowpass(noise(t), 900) * 2.0) * np.exp(-d * 4.5) * (t > 0.22)
save("sfx_finish.wav", np.tanh((sh * 0.8 + boom) * 1.8), 0.95)

# 空襲警報
t = tt(3.0)
f = 520 + 230 * np.sin(2 * np.pi * 0.55 * t - np.pi / 2)
ph = 2 * np.pi * np.cumsum(f) / SR
sir = (np.sin(ph) + 0.35 * np.sin(2 * ph) + 0.15 * np.sin(3 * ph)) * np.minimum(1, t * 3) * np.minimum(1, (3.0 - t) * 1.5)
save("sfx_siren.wav", sir, 0.5)

# 地鳴
t = tt(2.6)
rum = lowpass(noise(t), 110) * (0.7 + 0.3 * np.sin(2 * np.pi * 7 * t)) + 0.15 * np.sin(2 * np.pi * 38 * t)
save("sfx_rumble.wav", rum * np.minimum(1, t * 2.5) * np.exp(-np.maximum(t - 1.4, 0) * 2.5), 0.9)

# 預告片的「咚——」
t = tt(2.0)
hit = sweep(95, 34, t) * np.exp(-t * 2.4) + 0.5 * sweep(190, 68, t) * np.exp(-t * 5) + lowpass(noise(t), 600) * np.exp(-t * 14) * 2.5
brass = sum(((t * f) % 1.0 - 0.5) for f in (55.0, 55.4, 82.4, 110.3)) * np.exp(-t * 2.0) * np.minimum(1, t * 40)
save("sfx_slam.wav", np.tanh((hit * 1.4 + lowpass(brass, 1100) * 0.8) * 1.5), 0.95)
