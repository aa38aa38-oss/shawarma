#!/usr/bin/env python3
"""合成兩首原創配樂 (純程式合成，沒有取樣任何現成音樂)：

  music_boss.ogg  地球最終戰：快速、壓迫的戰鬥曲 (D 小調, 168 BPM)
  music_epic.ogg  結局：史詩英雄曲 (D 大調, 92 BPM)，銅管主旋律 + 弦樂 + 定音鼓

需要 ffmpeg。  python tools/make_music.py
"""
import os, subprocess, tempfile, wave
import numpy as np

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "game", "assets")
SR = 32000
rng = np.random.default_rng(11)


def hz(n):
    return 440.0 * 2 ** ((n - 69) / 12.0)


def tt(d):
    return np.arange(int(SR * d)) / SR


def smooth(x, cut):
    """用 FFT 做低通 (比逐點濾波快很多)"""
    f = np.fft.rfft(x)
    fr = np.fft.rfftfreq(len(x), 1.0 / SR)
    return np.fft.irfft(f / (1.0 + (fr / cut) ** 4), len(x))


def saw(f, t, harm=14, detune=0.0, vib=0.0):
    y = np.zeros_like(t)
    ph = f * (1 + detune) * t
    if vib > 0:
        ph = ph + vib * f / 5.5 * np.sin(2 * np.pi * 5.5 * t) * np.clip((t - 0.15) * 4, 0, 1)
    for k in range(1, harm + 1):
        if f * k > SR * 0.45:
            break
        y += np.sin(2 * np.pi * ph * k) / k
    return y * 0.6


def env(t, a, d, sus, r):
    total = t[-1] if len(t) else 0
    e = np.where(t < a, t / max(a, 1e-4), sus + (1 - sus) * np.exp(-(t - a) / max(d, 1e-4)))
    return e * np.clip((total - t) / max(r, 1e-4), 0, 1)


def brass(n, dur, bright=2600.0):
    t = tt(dur)
    f = hz(n)
    y = saw(f, t, vib=0.006) + saw(f, t, detune=0.004, vib=0.006) + 0.5 * saw(f / 2, t, 8)
    return smooth(y, bright) * env(t, 0.05, 0.25, 0.75, 0.12)


def strings(notes, dur):
    t = tt(dur)
    y = np.zeros_like(t)
    for n in notes:
        for dt_ in (-0.005, 0.0, 0.006):
            y += saw(hz(n), t, 8, dt_, 0.004)
    return smooth(y, 1700.0) * env(t, 0.35, 1.0, 0.85, 0.35) / (len(notes) * 1.6)


def choir(notes, dur):
    t = tt(dur)
    y = np.zeros_like(t)
    for n in notes:
        f = hz(n)
        for k, a in ((1, 1.0), (2, 0.45), (3, 0.3), (4, 0.08)):
            y += a * np.sin(2 * np.pi * f * k * t + 0.9 * np.sin(2 * np.pi * (4.7 + k * 0.2) * t))
    return y * env(t, 0.5, 1.0, 0.9, 0.5) / (len(notes) * 1.7)


def kick(power=1.0):
    t = tt(0.22)
    f = 150 * (40 / 150) ** (t / t[-1])
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 16) * power


def snare():
    t = tt(0.17)
    return smooth(rng.uniform(-1, 1, len(t)), 5500) * np.exp(-t * 24) + 0.4 * np.sin(2 * np.pi * 190 * t) * np.exp(-t * 30)


def hat(length=0.035):
    t = tt(length)
    x = rng.uniform(-1, 1, len(t))
    return (x - smooth(x, 6000)) * np.exp(-t * 90)


def timpani(n, dur=0.9):
    t = tt(dur)
    f = hz(n) * (1 + 0.12 * np.exp(-t * 28))
    ph = 2 * np.pi * np.cumsum(f) / SR
    return (np.sin(ph) + 0.35 * np.sin(1.5 * ph)) * np.exp(-t * 4.2) + 0.25 * smooth(rng.uniform(-1, 1, len(t)), 900) * np.exp(-t * 30)


def cymbal(dur=2.2, swell=False):
    t = tt(dur)
    x = rng.uniform(-1, 1, len(t))
    x = x - smooth(x, 3500)
    return x * ((t / dur) ** 2.5 if swell else np.exp(-t * 2.4))


class Track:
    def __init__(self, seconds):
        self.n = int(SR * seconds)
        self.y = np.zeros(self.n)

    def put(self, x, at, vol=1.0):
        i = int(at * SR) % self.n
        while len(x) > 0:            # 超出結尾的尾音繞回開頭，循環才接得順
            m = min(len(x), self.n - i)
            self.y[i:i + m] += x[:m] * vol
            x = x[m:]
            i = 0

    def save(self, name, reverb=0.25, drive=1.1):
        y = self.y.copy()
        for delay, g in ((0.043, 0.55), (0.097, 0.42), (0.161, 0.3), (0.263, 0.2)):
            y += np.roll(self.y, int(delay * SR)) * g * reverb
        y = np.tanh(y / (np.percentile(np.abs(y), 99.5) + 1e-9) * drive)
        y = y / np.abs(y).max() * 0.86
        tmp = os.path.join(tempfile.gettempdir(), name + ".wav")
        with wave.open(tmp, "wb") as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(SR)
            w.writeframes((y * 32767).astype(np.int16).tobytes())
        out = os.path.join(OUT, name + ".ogg")
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", tmp, "-c:a", "libvorbis", "-q:a", "1", out], check=True)
        os.remove(tmp)
        print(name, "%.1f 秒" % (self.n / SR), "%d KB" % (os.path.getsize(out) // 1024), "rms=%.3f" % np.sqrt(np.mean(y ** 2)))


# ====================== 地球最終戰 ======================
def boss():
    beat = 60.0 / 168
    bar = beat * 4
    s16 = beat / 4
    roots = [38, 38, 34, 36, 38, 38, 41, 33]          # D D Bb C D D F A
    riff = [0, 0, 12, 0, 0, 10, 0, 7, 0, 0, 12, 0, 13, 12, 10, 7]
    # (拍, 長度拍, 音高)
    lead = [
        [(0, 1.5, 74), (1.5, .5, 77), (2, 2, 76)], [(0, 1, 74), (1, 1, 72), (2, 2, 69)],
        [(0, 1.5, 70), (1.5, .5, 74), (2, 2, 77)], [(0, 1, 76), (1, 1, 79), (2, 2, 76)],
        [(0, .75, 81), (.75, .75, 79), (1.5, .5, 77), (2, 1, 76), (3, 1, 74)], [(0, 3, 77), (3, 1, 76)],
        [(0, 1, 77), (1, 1, 81), (2, 1, 84), (3, 1, 81)], [(0, 2, 81), (2, .5, 80), (2.5, .5, 81), (3, 1, 85)],
    ]
    tr = Track(bar * 32)
    for b in range(32):
        r = roots[b % 8]
        t0 = b * bar
        sec = b // 8                                   # 0 開場  1 主旋律  2 高潮  3 再現
        for s in range(16):
            at = t0 + s * s16
            t = tt(s16 * 0.95)
            tr.put(smooth(saw(hz(r + riff[s]), t, 16), 1100) * env(t, 0.004, 0.08, 0.5, 0.02), at, 0.5)
            if s % 4 == 0 or (sec >= 2 and s in (10, 14)):
                tr.put(kick(), at, 0.95)
            if s in (4, 12):
                tr.put(snare(), at, 0.7)
            if sec >= 1 or s % 2 == 0:
                tr.put(hat(), at, 0.28 if s % 2 == 0 else 0.15)
        # 強力和弦重擊
        for at_beat in ([0, 1.5, 3] if b % 2 == 0 else [0, 2.5]):
            d = beat * 0.45
            t = tt(d)
            chord = sum(saw(hz(r + 24 + iv), t, 14, dt_) for iv in (0, 7, 12) for dt_ in (-0.004, 0.004))
            tr.put(smooth(np.tanh(chord * 1.4), 2600) * env(t, 0.005, 0.12, 0.4, 0.05), t0 + at_beat * beat, 0.2)
        tr.put(choir([r + 24, r + 27 if r in (38, 33) else r + 28, r + 31], bar), t0, 0.16 + 0.12 * (sec >= 2))
        if sec >= 1:
            for at_beat, ln, n in lead[b % 8]:
                tr.put(brass(n - (12 if sec == 1 else 0), ln * beat * 0.97, 3200), t0 + at_beat * beat, 0.3)
        if b % 8 == 0:
            tr.put(cymbal(), t0, 0.4)
            tr.put(timpani(38), t0, 0.8)
        if b % 8 == 7:
            for k in range(8):                          # 過門
                tr.put(snare(), t0 + 2 * beat + k * beat / 4, 0.3 + 0.06 * k)
                tr.put(timpani(45 - k, 0.3), t0 + 2 * beat + k * beat / 4, 0.35)
            tr.put(cymbal(bar, True), t0, 0.3)
    tr.save("music_boss", reverb=0.18, drive=1.25)


# ====================== 結局：史詩英雄曲 ======================
def epic():
    beat = 60.0 / 92
    bar = beat * 4
    D, A, Bm, G, Em, Fsm = (50, [62, 66, 69]), (45, [61, 64, 69]), (47, [62, 66, 71]), (43, [62, 67, 71]), (40, [64, 67, 71]), (42, [61, 66, 69])
    prog = [D, A, Bm, G, D, A, G, A,   D, Fsm, G, A, Bm, G, A, D]
    theme = [
        [(0, 1, 62), (1, .75, 66), (1.75, .25, 66), (2, 2, 69)], [(0, 1.5, 73), (1.5, .5, 71), (2, 2, 69)],
        [(0, 1, 71), (1, 1, 74), (2, 1.5, 78), (3.5, .5, 76)], [(0, 3, 74), (3, 1, 71)],
        [(0, 1, 69), (1, .75, 74), (1.75, .25, 76), (2, 2, 78)], [(0, 1.5, 76), (1.5, .5, 74), (2, 2, 73)],
        [(0, 1, 71), (1, 1, 74), (2, 1, 79), (3, 1, 78)], [(0, 4, 76)],
        [(0, 1, 74), (1, .75, 78), (1.75, .25, 78), (2, 2, 81)], [(0, 1.5, 78), (1.5, .5, 76), (2, 2, 73)],
        [(0, 1, 74), (1, 1, 79), (2, 2, 83)], [(0, 1, 81), (1, 1, 79), (2, 2, 76)],
        [(0, 1.5, 78), (1.5, .5, 81), (2, 2, 83)], [(0, 1, 79), (1, 1, 78), (2, 1, 76), (3, 1, 74)],
        [(0, 1, 76), (1, 1, 78), (2, 1, 79), (3, 1, 81)], [(0, 4, 86)],
    ]
    tr = Track(bar * 16)
    for b, (root, chord) in enumerate(prog):
        t0 = b * bar
        big = b >= 8
        tr.put(strings([root, root + 12] + chord, bar * 1.04), t0, 0.5)
        tr.put(choir([c + (12 if big else 0) for c in chord], bar), t0, 0.22 if big else 0.12)
        for k in range(8):                              # 低音弦樂推進
            t = tt(beat * 0.46)
            tr.put(smooth(saw(hz(root - 12 + (7 if k in (3, 7) else 0)), t, 14), 700) * env(t, 0.01, 0.2, 0.6, 0.05), t0 + k * beat / 2, 0.3)
        for at_beat, ln, n in theme[b]:
            tr.put(brass(n, ln * beat * 0.98, 2300 if not big else 3200), t0 + at_beat * beat, 0.42)
            if big:
                tr.put(brass(n - 12, ln * beat * 0.98, 1800), t0 + at_beat * beat, 0.25)
        tr.put(timpani(root - 12), t0, 0.75)
        tr.put(timpani(root - 12), t0 + 2 * beat, 0.45)
        if big:
            tr.put(timpani(root - 5, 0.4), t0 + 3 * beat, 0.35)
            tr.put(timpani(root - 5, 0.4), t0 + 3.5 * beat, 0.4)
            for at_beat in (1, 3):
                tr.put(snare(), t0 + at_beat * beat, 0.25)
        if b in (0, 4, 8, 12, 15):
            tr.put(cymbal(2.8), t0, 0.32 if b != 15 else 0.5)
        if b in (7, 14):
            tr.put(cymbal(bar, True), t0, 0.35)
            for k in range(12):                          # 滾奏漸強
                tr.put(timpani(root - 12, 0.25), t0 + 2 * beat + k * beat / 6, 0.12 + 0.04 * k)
    tr.save("music_epic", reverb=0.42, drive=1.0)


boss()
epic()
