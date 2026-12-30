"""Собирает большой край из файла региона: рисует землю, расставляет лес и холмы, упаковывает картинки.

   python3 tools/regions/build_region.py chapter_one [--only-scatter]

Читает   data/regions/<имя>.json (места, дороги, реки, горы, постройки) и data/journeys/<имя>.json (часы пути).
Пишет    data/regions/<имя>_scatter.json, data/regions/<имя>_art.json и art/<имя>/.
Рабочие файлы рисовальщика лежат в tools/painter/out и в репозиторий не попадают. Нужны g++, numpy и Pillow.
"""
import json, math, os, random, subprocess, sys
import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
PAINTER = ROOT + '/tools/painter'
OUT = PAINTER + '/out'
SHARED = 'region_01'                       # горы и деревья, уже нарисованные для перевала
SMALL = {'dry': ['d1', 'd2', 'd1', 'ms1'], 'rock': ['f1', 'f2', 'c1', 'c2'], 'silver': ['p1', 'p1', 'h2'], 'north': ['f3', 'h1', 'h2'], 'south': ['h1', 'h2', 'h1', 'f2']}
FLAT = {'ms1': (230, 220), 'h1': (60, 180), 'h2': (50, 160), 'd1': (45, 170), 'd2': (38, 150), 'p1': (55, 170), 'f1': (175, 230), 'f2': (150, 220), 'f3': (190, 220), 'c1': (60, 70), 'c2': (40, 60)}   # высота и глубина для тумана войны и тени
CHAPTER_MOUNTS = ['ms1', 'd1', 'd2', 'p1']
KINDS = ['t0', 't1', 't2', 't3', 't4', 't5', 't6', 't7', 'b0', 'b1', 'b2', 's0', 's1', 'dead', 'reed']


def pam(name):
    b = open(f'{OUT}/{name}.pam', 'rb').read(); i = b.index(b'ENDHDR\n')
    h = dict(l.split() for l in b[:i].decode().split('\n')[1:] if len(l.split()) == 2)
    return Image.fromarray(np.frombuffer(b[i + 7:], np.uint8).reshape(int(h['HEIGHT']), int(h['WIDTH']), 4))


def curve(p):
    """Та же плавная кривая, что cubic_interpolate в scripts/road_path.gd."""
    o = []
    for i in range(len(p) - 1):
        a, b, c, d = p[max(i - 1, 0)], p[i], p[i + 1], p[min(i + 2, len(p) - 1)]
        for k in range(16):
            t = k / 16
            o.append(tuple(.5 * (2 * B + (C - A) * t + (2 * A - 5 * B + 4 * C - D) * t * t + (3 * B - A - 3 * C + D) * t ** 3) for A, B, C, D in zip(a, b, c, d)))
    return o + [tuple(p[-1])]


# --- шум, одинаковый при каждом запуске
def _hash(x, y, s):
    x, y = np.asarray(x, np.int64), np.asarray(y, np.int64)
    h = (x * 374761393 + y * 668265263 + s * 2246822519) & 0xffffffff
    h = ((h ^ (h >> 13)) * 1274126177) & 0xffffffff
    return ((h ^ (h >> 16)) & 0xffffff) / 16777216.0


def noise(x, y, s):
    i, j = np.floor(x), np.floor(y); u, v = x - i, y - j; u, v = u * u * (3 - 2 * u), v * v * (3 - 2 * v)
    a, b, c, d = _hash(i, j, s), _hash(i + 1, j, s), _hash(i, j + 1, s), _hash(i + 1, j + 1, s)
    return (a + (b - a) * u) * (1 - v) + (c + (d - c) * u) * v


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)


class Land:
    """Что где лежит: веса местности и расстояния до дорог и воды на сетке 8 px."""
    CELL = 8

    def __init__(s, reg):
        s.w, s.h = reg['size']; s.reg = reg
        s.roads = {}
        for k, r in reg['roads'].items():
            a, b = (reg['places'][r[q]] for q in ('from', 'to')); s.roads[k] = curve([(a['x'], a['y']), *r['via'], (b['x'], b['y'])])
        s.rivers = [(r['width'], curve(r['points'])) for r in reg['rivers']]
        gx, gy = np.meshgrid(np.arange(0, s.w, s.CELL) + 4., np.arange(0, s.h, s.CELL) + 4.); s.gx, s.gy = gx, gy
        n = (noise(gx * .006, gy * .006, 3) * .6 + noise(gx * .014, gy * .014, 4) * .4 - .5) * .6
        s.weight = {}
        for k, x, y, a, b, amount in reg['lands']:
            q = amount * (1 - smooth(.62, 1.12, np.hypot((gx - x) / a, (gy - y) / b) + n)); s.weight[k] = np.maximum(s.weight.get(k, 0), q)
        s.road_d = s._dist([(reg['roads'][k]['width'], p) for k, p in s.roads.items()], 160)
        s.water_d = s._dist(s.rivers, 260)
        for x, y, a, b in reg['lakes']: s.water_d = np.minimum(s.water_d, 31 + (np.hypot((gx - x) / a, (gy - y) / b) - 1) * min(a, b))

    def _dist(s, lines, reach):
        d = np.full(s.gx.shape, 1e4); C = s.CELL
        for wd, p in lines:
            for (ax, ay), (bx, by) in zip(p, p[1:]):
                x0, x1 = max(0, int((min(ax, bx) - reach) / C)), int((max(ax, bx) + reach) / C) + 1; y0, y1 = max(0, int((min(ay, by) - reach) / C)), int((max(ay, by) + reach) / C) + 1
                X, Y = s.gx[y0:y1, x0:x1], s.gy[y0:y1, x0:x1]
                if not X.size: continue
                L = (bx - ax) ** 2 + (by - ay) ** 2 + 1e-6; t = np.clip(((X - ax) * (bx - ax) + (Y - ay) * (by - ay)) / L, 0, 1)
                d[y0:y1, x0:x1] = np.minimum(d[y0:y1, x0:x1], np.hypot(X - ax - (bx - ax) * t, Y - ay - (by - ay) * t) / wd)
        return d

    def at(s, a, x, y): return float(a[min(int(y / s.CELL), a.shape[0] - 1), min(int(x / s.CELL), a.shape[1] - 1)])


def picture_box(m, sizes):
    k = m.get('scale', 1); w, h = sizes[m['id']]; return m['x'] - w * k / 2, m['y'] - h * k + 10 * k, m['x'] + w * k / 2, m['y'] + 6


def label_boxes(reg, trip):
    """Места надписей: на них не ставим ни холмы, ни деревья. Размер букв задаёт scripts/journey/journey.gd."""
    res = []
    for k, p in reg['places'].items():
        size = {'exit': 46, 'stop': 38}.get(trip['places'][k]['type'], 28); w = len(trip['places'][k]['name']) * size * .30; x, y = p['label']
        res.append((x - w - 14, y - size * .75, x + w + 14, y + size * .75))
    return res


def scatter_hills(land, sizes, seed, labels):
    """Холмы, дюны и скалы: не закрывают дороги, места, постройки и воду."""
    g = random.Random(seed); reg = land.reg; boxes = [picture_box(m, sizes) for m in reg['massifs']]
    keep = [(p['x'], p['y'], 110) for p in reg['props']] + [(p['x'], p['y'], 190) for p in reg['places'].values()]
    pts = np.array([q for p in land.roads.values() for q in p]); wet = np.array([q for _, p in land.rivers for q in p]); res = []
    for _ in range(9000):
        x, y = g.uniform(120, land.w - 120), g.uniform(260, land.h - 60); w = {k: land.at(a, x, y) for k, a in land.weight.items()}
        if w.get('field', 0) > .3 or w.get('town', 0) > .3 or w.get('marsh', 0) > .4 or w.get('forest', 0) > .75: continue
        kind = 'dry' if w.get('dry', 0) > .4 else 'rock' if w.get('rock', 0) > .35 else 'silver' if w.get('silver', 0) > .4 else 'north' if y < 3300 else 'south'
        m = {'id': g.choice(SMALL[kind]), 'x': round(x), 'y': round(y), 'scale': round(g.uniform(.72, 1.12), 2), 'flip': g.random() < .5}
        if m['id'] == 'ms1': m['scale'] = round(m['scale'] * .45, 2)
        a, b, c, d = picture_box(m, sizes)
        if ((pts[:, 0] > a - 26) & (pts[:, 0] < c + 26) & (pts[:, 1] > b - 20) & (pts[:, 1] < d + 24)).any(): continue
        if ((wet[:, 0] > a - 70) & (wet[:, 0] < c + 70) & (wet[:, 1] > b - 60) & (wet[:, 1] < d + 70)).any(): continue
        if any(a - r < px < c + r and b - r < py < d + r for px, py, r in keep) or any(a < C + 30 and c > A - 30 and b < D + 20 and d > B - 20 for A, B, C, D in labels): continue
        far = 60 if kind in ('rock', 'dry') else 150
        if any(a - far < C and c + far > A and b - far * .5 < D and d + far * .5 > B for A, B, C, D in boxes): continue
        h, dp = FLAT[m['id']]; m['height'] = round(h * m['scale']); m['depth'] = round(dp * m['scale']); boxes.append((a, b, c, d)); res.append(m)
        if len(res) >= 150: break
    return res


def scatter_trees(land, massifs, sizes, seed, labels):
    g = random.Random(seed); reg = land.reg; W, H = land.w, land.h; cell = 6; taken = {}; res = []
    block = [(m['x'] - sizes[m['id']][0] * m.get('scale', 1) * .43, m['y'] - sizes[m['id']][1] * m.get('scale', 1) * .86, m['x'] + sizes[m['id']][0] * m.get('scale', 1) * .43, m['y'] - 6) for m in massifs]
    block += [(p['x'] - 175 * p['scale'], p['y'] - 60, p['x'] + 175 * p['scale'], p['y'] + 26) for p in reg['props'] if p['id'] not in ('stump', 'logs', 'stone0', 'stone1', 'sign', 'b0', 'b1', 'b2')]
    block += [(p['x'] - 62, p['y'] - 46, p['x'] + 62, p['y'] + 60) for p in reg['places'].values()]
    block += [(a, b, c, d + 46) for a, b, c, d in labels]
    grid = {}
    for b in block:
        for j in range(int(b[1] // 200), int(b[3] // 200) + 1):
            for i in range(int(b[0] // 200), int(b[2] // 200) + 1): grid.setdefault((i, j), []).append(b)
    n = 420000; X = np.random.default_rng(seed).uniform(30, W - 30, n); Y = np.random.default_rng(seed + 1).uniform(80, H - 30, n)
    con = noise(X * .008, Y * .008, 55); clump = noise(X * .013, Y * .013, 56)
    for x, y, c, cl in zip(X, Y, con, clump):
        i, j = int(y / 8), int(x / 8); rd = land.road_d[i, j]; wd = land.water_d[i, j]; w = {k: a[i, j] for k, a in land.weight.items()}
        if rd < 40 or wd < 52: continue
        fo, si, dy, fi = w.get('forest', 0), w.get('silver', 0), w.get('dry', 0), w.get('field', 0); near = 1.0
        if fo > .3: p = fo * fo * (.35 + .8 * cl); md = 20; north = smooth(7600, 3600, y); k = g.randrange(4) if g.random() < .30 + .55 * north + (c - .5) * 1.2 else 4 + g.randrange(4)
        elif si > .3: p = si * (.10 + .75 * smooth(.42, .7, cl)); md = 27; k = 8 + g.randrange(3)
        elif wd < 88 and c > .56: p = .22; md = 24; k = 14
        elif dy > .4: p = .035; md = 62; k = 11 + g.randrange(2) if g.random() < .9 else 13
        else: p = .002 + (.05 * smooth(.60, .78, cl) if fi < .3 and w.get('town', 0) < .3 else 0); md = 34; k = g.randrange(4) if c > .5 else 4 + g.randrange(4)      # рощицы, а не ровная россыпь
        if g.random() > p or any(b[0] < x < b[2] and b[1] < y < b[3] for b in grid.get((int(x // 200), int(y // 200)), ())): continue
        cx, cy, r = int(x / cell), int(y / cell), math.ceil(md / cell)
        if any((cx + a, cy + b) in taken and math.hypot(a, b * 1.7) * cell < md for b in range(-r, r + 1) for a in range(-r, r + 1)): continue
        taken[cx, cy] = 1; s = g.uniform(.31, .46) * (1.0 if k < 11 else 1.4 if k == 14 else 1.1); res += [round(x), round(y), k, round(s * 100)]
    return res


def hidden(land, massifs, sizes):
    """Сколько пикселей каждой дороги закрыто рисунками гор."""
    masks = {}; res = {}
    for m in massifs:
        if m['id'] not in masks: masks[m['id']] = np.array(picture(m['id'], 'map'))[:, :, 3]
    for k, p in land.roads.items():
        n = 0; spots = []
        for (ax, ay), (bx, by) in zip(p, p[1:]):
            for m in massifs:
                s = m.get('scale', 1); a = masks[m['id']]; h, w = a.shape; u = (ax - m['x']) / s; u = -u if m.get('flip') else u; i, j = int(u + w / 2), int((ay - m['y']) / s + h - 10)
                if ay < m['y'] - m['depth'] * .25 and 0 <= i < w and 0 <= j < h and a[j, i] > 120: n += math.dist((ax, ay), (bx, by)); spots.append((round(ax), round(ay), m['id'])); break
        if n: res[k] = (round(n), spots[0], spots[-1])
    return res


def on_road(land, rects):
    """Постройки, которые стоят на дороге или прячут её за собой. Перекладина и мост перекрывают дорогу нарочно."""
    res = []
    for p in land.reg['props']:
        if p['id'] in ('gate', 'bridge'): continue
        w, h = rects[p['id']][2] * p['scale'] * .42, rects[p['id']][3] * p['scale'] * .8
        for k, line in land.roads.items():
            n = sum(math.dist(a, b) for a, b in zip(line, line[1:]) if p['x'] - w < a[0] < p['x'] + w and p['y'] - h < a[1] < p['y'] + 10)
            if n > 12: res.append((p['id'], p['x'], p['y'], k, round(n)))
    return res


def picture(n, folder):
    p = f'{ROOT}/art/{NAME}/{folder}/{n}.webp'
    return Image.open(p if os.path.exists(p) else f'{ROOT}/art/{SHARED}/{folder}/{n}.webp').convert('RGBA')


def save(im, f, q=90, **kw):
    os.makedirs(os.path.dirname(f), exist_ok=True); im.save(f, 'WEBP', quality=q, method=5, alpha_quality=95, **kw); print(f.replace(ROOT, ''), im.size, os.path.getsize(f) >> 10, 'КБ')


def paint(land):
    os.makedirs(OUT, exist_ok=True); fmt = lambda p: f'{len(p)} ' + ' '.join(f'{x:.1f} {y:.1f}' for x, y in p); reg = land.reg
    with open(OUT + '/land.txt', 'w') as f:
        f.write(f'size {land.w} {land.h}\n')
        for k, p in land.roads.items(): f.write(f"road {reg['roads'][k]['width']} {fmt(p)}\n")
        for w, p in land.rivers: f.write(f'river {w} {fmt(p)}\n')
        for b in reg['beds']: f.write(f"bed {b['width']} {fmt(land.roads[b['road']])}\n")
        for a in reg['lakes']: f.write('lake ' + ' '.join(map(str, a)) + ' 1\n')
        for a in reg['lands']: f.write('land ' + ' '.join(map(str, a)) + '\n')
    for n in ('land', 'props_chapter', 'mount', 'props'):
        if not os.path.exists(f'{OUT}/{n}') or os.path.getmtime(f'{OUT}/{n}') < max(os.path.getmtime(f'{PAINTER}/{q}') for q in (n + '.cpp', 'paint.h', 'specs.h', 'props.h')):
            subprocess.run(['g++', '-O3', '-march=native', '-ffast-math', '-fopenmp', '-std=c++17', f'{PAINTER}/{n}.cpp', '-o', f'{OUT}/{n}'], check=True)
    jobs = [subprocess.Popen([OUT + '/land', OUT + '/land.txt', OUT])] + [subprocess.Popen([OUT + '/mount', m], cwd=PAINTER, stdout=subprocess.DEVNULL) for m in CHAPTER_MOUNTS]
    jobs += [subprocess.Popen([OUT + '/props_chapter'], cwd=PAINTER, stdout=subprocess.DEVNULL), subprocess.Popen([OUT + '/props'], cwd=PAINTER, stdout=subprocess.DEVNULL)]
    if any(j.wait() for j in jobs): sys.exit('Рисовальщик остановился с ошибкой')


def pack(reg):
    A = f'{ROOT}/art/{NAME}'; save(pam('land_w').convert('RGB'), A + '/map/land.webp', 90); save(pam('fields_w').convert('RGB'), A + '/map/fields.webp', 100, lossless=True); save(pam('tile_w').convert('RGB'), A + '/map/tile.webp', 88)
    sketch = lambda n: Image.fromarray(np.array(pam(n + '_s'))[:, :, 0])
    for n in CHAPTER_MOUNTS: save(pam(n + '_w'), f'{A}/map/{n}.webp', 92); save(sketch(n), f'{A}/sketch/{n}.webp', 80)
    names = sorted(set(KINDS) | {p['id'] for p in reg['props']}); ims = {n: pam(n + '_w') for n in names}; W, pad = 1440, 6; x = y = pad; row = 0; rects = {}
    for n in sorted(names, key=lambda n: (-ims[n].height, n)):
        w, h = ims[n].size
        if x + w + pad > W: x = pad; y += row + pad * 2; row = 0
        rects[n] = [x, y, w, h]; x += w + pad * 2; row = max(row, h)
    a = Image.new('RGBA', (W, y + row + pad)); b = Image.new('L', a.size)
    for n, (x, y, w, h) in rects.items(): a.paste(ims[n], (x, y)); b.paste(sketch(n), (x, y))
    save(a, A + '/map/atlas.webp', 92); save(b, A + '/sketch/atlas.webp', 80); return {'size': list(a.size), 'rects': rects}


def main():
    reg = json.load(open(f'{ROOT}/data/regions/{NAME}.json')); trip = json.load(open(f'{ROOT}/data/journeys/{NAME}.json')); land = Land(reg)
    art_file = f'{ROOT}/data/regions/{NAME}_art.json'
    if '--only-scatter' not in sys.argv:
        paint(land); atlas = pack(reg); ids = set(CHAPTER_MOUNTS) | {m['id'] for m in reg['massifs']} | {i for v in SMALL.values() for i in v}
        shared = sorted(i for i in ids if i not in CHAPTER_MOUNTS) + ['cl0', 'cl1', 'cl2']
        json.dump({'sizes': {i: list(picture(i, 'map').size) for i in sorted(ids)}, 'atlas': atlas, 'shared': {i: SHARED for i in shared}}, open(art_file, 'w'), ensure_ascii=False, indent=1)
    sizes = json.load(open(art_file))['sizes']; labels = label_boxes(reg, trip); hills = scatter_hills(land, sizes, 21, labels); every = reg['massifs'] + hills; trees = scatter_trees(land, every, sizes, 77, labels)
    with open(f'{ROOT}/data/regions/{NAME}_scatter.json', 'w') as f:
        f.write('{\n "note": "Создаёт tools/regions/build_region.py, руками не править. trees: x, y, номер в kinds, размер в сотых.",\n "kinds": ' + json.dumps(KINDS) + ',\n "massifs": [\n  ' + ',\n  '.join(json.dumps(m) for m in hills) + '\n ],\n "trees": ' + json.dumps(trees, separators=(',', ':')) + '\n}\n')
    print('холмов', len(hills), 'деревьев', len(trees) // 4)
    for k, p in land.roads.items():
        L = sum(math.dist(a, b) for a, b in zip(p, p[1:])); h = trip['roads'][k]['hours']; print(f"{k:4} {L:6.0f} px  {h:4} ч  {L / h / trip['seconds_per_hour']:5.1f} px/с")
    print('закрыто горами:', hidden(land, every, sizes) or 'ничего')
    print('закрыто постройками:', on_road(land, json.load(open(art_file))['atlas']['rects']) or 'ничего')


if __name__ == '__main__':
    NAME = sys.argv[1]; main()
