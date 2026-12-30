"""Музыка дороги, ветер и тема раскрытия. python3 tools/make_audio.py <временная папка>, нужен ffmpeg."""
import os, subprocess, sys, wave
import numpy as np
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); TMP = sys.argv[1]; SR = 44100
rng = np.random.default_rng(7)
def hz(m): return 440 * 2 ** ((m - 69) / 12)
def reverb(x, sec, wet, circular):
    n = int(sec * SR); t = np.arange(n) / SR; out = np.zeros((2, x.shape[1] + (0 if circular else n)))
    for c in range(2):
        ir = rng.normal(size=n) * np.exp(-t * 5.2 / sec) * np.minimum(1, t / .03)
        L = out.shape[1]; f = np.fft.rfftfreq(L, 1 / SR); I = np.fft.rfft(ir, L) / (1 + (f / 2600) ** 2); w = np.fft.irfft(np.fft.rfft(x[c], L) * I, L)
        d = np.zeros(L); d[:x.shape[1]] = x[c]; out[c] = d + w / np.sqrt((ir ** 2).sum()) * wet
    return out
def add(buf, at, s, pan, gain):
    i = np.arange(int(at * SR), int(at * SR) + len(s))
    if WRAP: i %= buf.shape[1]
    else: k = i < buf.shape[1]; i = i[k]; s = s[k]
    np.add.at(buf[0], i, s * gain * np.cos(pan * np.pi / 2)); np.add.at(buf[1], i, s * gain * np.sin(pan * np.pi / 2))
def pad(m, dur, att, rel, bright=1.0, swell=None):
    t = np.arange(int(dur * SR)) / SR; env = np.clip(t / att, 0, 1) ** 1.5 * np.clip((dur - t) / rel, 0, 1) ** 1.5; s = 0
    for d in (-.07, .0, .06):
        f = hz(m + d) * (1 + .0012 * np.sin(2 * np.pi * (.13 + d) * t + d * 40))
        ph = 2 * np.pi * np.cumsum(f) / SR + rng.random() * 6
        for k in range(1, 9): s = s + np.sin(k * ph) / k ** 1.7 * np.exp(-(k - 1) * .55 / (bright if swell is None else np.maximum(.15, swell(t) * bright)))
    return s / 3 * env
def pluck(m, dur=3.2, hard=1.0):
    t = np.arange(int(dur * SR)) / SR; f = hz(m)
    return sum(np.sin(2 * np.pi * f * k * (1 + .0004 * k * k) * t) * np.exp(-t * (1.1 + .75 * k)) / k ** (1.5 / hard) for k in range(1, 7)) * np.minimum(1, t / .004) * np.clip((dur - t) / .3, 0, 1)
def flute(m, dur):
    t = np.arange(int(dur * SR)) / SR; f = hz(m) * (1 + .004 * np.sin(2 * np.pi * 4.6 * t) * np.clip(t - .5, 0, 1)); ph = 2 * np.pi * np.cumsum(f) / SR
    b = np.convolve(rng.normal(size=len(t)), np.ones(24) / 24, 'same')
    return (np.sin(ph) + .22 * np.sin(2 * ph) + .06 * np.sin(3 * ph) + b * .10) * np.clip(t / .25, 0, 1) * np.clip((dur - t) / .7, 0, 1)
def write(name, x, peak, q):
    x = x / np.abs(x).max() * peak; f = f'{TMP}/{name}.wav'
    with wave.open(f, 'wb') as w: w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x.T * 32767).astype('<i2').tobytes())
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', f, '-c:a', 'libvorbis', '-q:a', str(q), f'{ROOT}/audio/{name}.ogg'], check=True); print(name, x.shape[1] / SR, 'с', os.path.getsize(f'{ROOT}/audio/{name}.ogg') >> 10, 'КБ')
# дорога: 8 аккордов по 9 секунд, замкнуты в кольцо
WRAP = True; BAR = 9.0; CH = [[38, 57, 62, 65], [36, 55, 60, 64], [41, 53, 60, 65], [43, 55, 62, 67], [38, 57, 62, 69], [34, 53, 58, 65], [36, 55, 60, 67], [45, 52, 57, 64]]
x = np.zeros((2, int(BAR * 8 * SR)))
for i, c in enumerate(CH):
    for j, m in enumerate(c): add(x, i * BAR - 1, pad(m, BAR + 3.5, 3.2, 3.8, .8), .25 + .5 * j / 3, .20 if j else .30)
    for k in range(6):
        if rng.random() < .72: add(x, i * BAR + k * 1.5 + rng.normal() * .03, pluck(c[1 + rng.integers(3)] + (12 if rng.random() < .55 else 0)), rng.uniform(.25, .75), rng.uniform(.10, .20))
for at, m, d in [(9.5, 74, 2.8), (12.5, 72, 1.6), (14.2, 69, 3.6), (28, 74, 1.6), (29.7, 77, 3.0), (33, 76, 1.5), (34.6, 74, 4.2), (55, 72, 2.0), (57.2, 74, 1.6), (59, 69, 4.4)]: add(x, at, flute(m, d), .58, .085)
write('road', reverb(x, 3.6, .55, True), .7, 3)
# ветер: шум с медленно гуляющей высотой, тоже кольцом
n = 24 * SR; F = np.fft.rfft(rng.normal(size=n)); f = np.fft.rfftfreq(n, 1 / SR); t = np.arange(n) / n * 2 * np.pi; w = np.zeros((2, n))
for k, (c, b) in enumerate([(190, 110), (380, 130), (720, 190)]):
    for ch in range(2): w[ch] += np.fft.irfft(F * np.exp(-((f - c) / b) ** 2) * np.exp(1j * rng.random(len(F)) * 6), n) * (1 + .7 * np.sin(t * (2 + k) + k * 2 + ch * .5)) * (1.3 - .35 * k)
write('wind', w, .6, 1)
# раскрытие: взгляд поднимается с 0-й по 6-ю секунду, вершина около 9.5, потом затихает
WRAP = False; x = np.zeros((2, 18 * SR)); up = lambda t: np.clip(t / 7.5, .05, 1) ** 1.6
for m, p, g in [(26, .5, .42), (38, .45, .34), (45, .55, .24), (50, .35, .20), (57, .65, .17)]: add(x, 0, pad(m, 9.8, 5.0, 1.2, 1.3, up) * up(np.arange(int(9.8 * SR)) / SR), p, g)
for i, (at, m) in enumerate([(1.2, 62), (2.3, 65), (3.3, 69), (4.2, 72), (5.1, 74), (5.9, 77), (6.7, 81)]): add(x, at, pluck(m, 4), .3 + .06 * i, .10 + .02 * i)
for at, m, d in [(3.0, 57, 2.2), (5.0, 60, 2.0), (6.8, 62, 2.9)]: add(x, at, pad(m, d, .5, .9, 1.6), .42, .20)
for m, p, g in [(29, .5, .46), (41, .5, .36), (48, .4, .26), (53, .6, .24), (60, .35, .22), (65, .65, .20), (69, .5, .16), (72, .45, .12)]: add(x, 9.3, pad(m, 8.2, .55, 6.8, 1.7), p, g)
t = np.arange(4 * SR) / SR; add(x, 9.35, np.sin(2 * np.pi * (44 + 24 * np.exp(-t * 9)) * t) * np.exp(-t * 1.7), .5, .7)
for at, m in [(9.4, 77), (9.75, 84), (10.6, 81), (11.8, 77), (13.2, 72)]: add(x, at, pluck(m, 5), .6, .13)
write('reveal', reverb(x, 4.2, .6, False), .85, 4)
