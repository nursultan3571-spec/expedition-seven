"""Короткие звуки игры, костёр и гул боя. python3 tools/make_sounds.py <временная папка>, нужен ffmpeg."""
import os, subprocess, sys, wave
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TMP, SR = sys.argv[1], 44100
rng = np.random.default_rng(11)


def noise(sec, low, high):
    """Шум в полосе частот, не громче единицы."""
    n = int(sec * SR)
    f = np.fft.rfftfreq(n, 1 / SR)
    x = np.fft.irfft(np.fft.rfft(rng.normal(size=n)) * ((f > low) & (f < high)) * np.exp(-f / high), n)
    return x / np.abs(x).max()


def fade(n, attack, speed):
    t = np.arange(n) / SR
    return np.minimum(1, t / attack) * np.exp(-t * speed)


def write(name, x, peak, quality=2):
    x = x / np.abs(x).max() * peak
    f = f'{TMP}/{name}.wav'
    with wave.open(f, 'wb') as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((x * 32767).astype('<i2').tobytes())
    out = f'{ROOT}/audio/{name}.ogg'
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', f, '-c:a', 'libvorbis', '-q:a', str(quality), out], check=True)
    print(name, round(len(x) / SR, 2), 'с', os.path.getsize(out) >> 10, 'КБ')


def tone(freq, sec, speed, attack=.004):
    t = np.arange(int(sec * SR)) / SR
    return (np.sin(2 * np.pi * freq * t) + .3 * np.sin(4 * np.pi * freq * t) * np.exp(-t * 6)) * fade(len(t), attack, speed)


def ring(sec, parts):
    """Складывает куски в кольцо: конец без щелчка переходит в начало."""
    x = np.zeros(int(sec * SR))
    for at, s in parts:
        np.add.at(x, (np.arange(len(s)) + int(at * SR)) % len(x), s)
    return x


n = noise(.16, 250, 1600)
write('hit', n * fade(len(n), .002, 34) + .7 * tone(150, .16, 30), .7)
n = noise(.22, 1400, 5200)
write('shot', n * fade(len(n), .012, 22), .4)
n = noise(.5, 40, 320)
write('fall', n * fade(len(n), .004, 9) + .8 * tone(66, .5, 9), .8)
n = noise(.05, 900, 3200)
write('click', n * fade(len(n), .001, 90), .3)
write('good', np.sum([np.pad(tone(f, 1.5, 3.2, .02), (int(i * .13 * SR), int((.39 - i * .13) * SR))) for i, f in enumerate((440, 587.3, 740))], 0), .35)
# костёр: ровный низкий шорох и редкий треск
crackle = []
for _ in range(110):
    s = noise(rng.uniform(.01, .05), 1000, rng.uniform(2400, 6500))
    crackle.append((rng.uniform(0, 9), s * fade(len(s), .001, rng.uniform(60, 160)) * rng.uniform(.15, 1) ** 2))
body = noise(9, 60, 520)
t = np.arange(len(body)) / len(body) * 2 * np.pi
f = np.fft.rfft(body)
body = np.fft.irfft(f, len(body)) * (.8 + .2 * np.sin(3 * t))
body[:2000] *= np.linspace(0, 1, 2000)
body[-2000:] *= np.linspace(1, 0, 2000)
write('fire', ring(9, crackle) + .22 * body, .7)
# бой: далёкий барабан, два удара и пауза
drum = lambda f, g: g * (tone(f, 1.6, 3.4) + .12 * np.pad(noise(.1, 80, 500) * fade(int(.1 * SR), .002, 40), (0, int(1.6 * SR) - int(.1 * SR))))
write('drums', ring(16, [(b * 2 + d, drum(f, g)) for b in range(8) for d, f, g in ((0, 73.4 if b % 4 < 2 else 65.4, 1), (.62, 73.4 if b % 4 < 2 else 65.4, .55))]), .6)
