"""Обводит листы из looks.js пером, кладёт акварель и складывает в art/looks, art/backs, art/foes и art/folk:
   python3 tools/heroes/pack_looks.py <папка с PNG>
Рядом с новой картинкой кладёт настройки импорта, такие же, как у прежних листов героев."""
import pathlib, re, sys
from concurrent.futures import ProcessPoolExecutor
import numpy as np
from PIL import Image, ImageFilter

ROOT = pathlib.Path(__file__).resolve().parents[2]
CELL = {'looks': 288, 'foes': 432, 'folk': 432, 'backs': 320}   # сторона клетки листа
DENSITY = {'looks': 1.5, 'foes': 1.5, 'folk': 1.5, 'backs': 4 / 2.1}   # во столько раз лист крупнее листа из HTML-демки
INK, WARM = np.array([.17, .11, .09]), np.array([1, .97, .90])


def blur(a, r): return np.asarray(Image.fromarray(np.clip(a * 255, 0, 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(r)), np.float32) / 255
def widen(a, n): return np.asarray(Image.fromarray(np.clip(a * 255, 0, 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(n)), np.float32) / 255
def smooth(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)


def noise(h, w, cell, seed):
    n = np.random.default_rng(seed).random((int(h / cell) + 3, int(w / cell) + 3)).astype(np.float32)
    y, x = np.arange(h) / cell, np.arange(w) / cell; i, j = y.astype(int), x.astype(int); v, u = (y - i)[:, None], (x - j)[None]
    u, v = u * u * (3 - 2 * u), v * v * (3 - 2 * v)
    return (n[i][:, j] * (1 - u) + n[i][:, j + 1] * u) * (1 - v) + (n[i + 1][:, j] * (1 - u) + n[i + 1][:, j + 1] * u) * v


def paint(color, pen, q, k):
    """Шум повторяется в каждой клетке, поэтому линии и подтёки не прыгают от кадра к кадру."""
    A, P = (np.asarray(i.convert('RGBA'), np.float32) / 255 for i in (color, pen)); H, W = A.shape[:2]
    tile = lambda cell, s: np.tile(noise(q, q, cell * k, s), (H // q, W // q))
    # рука чуть дрожит
    M = np.dstack([A[..., :3] * A[..., 3:], A[..., 3], (1 - P[..., 0]) * P[..., 3]])
    shift = lambda s: ((tile(13, s) - .5) + (tile(5, s + 1) - .5) * .4) * 1.1 * k
    y, x = np.mgrid[0:H, 0:W].astype(np.float32); x, y = np.clip(x + shift(31), 0, W - 1.01), np.clip(y + shift(41), 0, H - 1.01)
    i, j = y.astype(int), x.astype(int); v, u = (y - i)[..., None], (x - j)[..., None]
    M = (M[i, j] * (1 - u) + M[i, j + 1] * u) * (1 - v) + (M[i + 1, j] * (1 - u) + M[i + 1, j + 1] * u) * v
    a, c, pen = M[..., 3], M[..., :3] / np.maximum(M[..., 3:4], 1e-3), M[..., 4]
    pool_n, grain = tile(26, 3) * .65 + tile(11, 4) * .35, tile(1.6, 5) * .5 + tile(3.3, 6) * .5
    # нажим пера гуляет
    press = smooth(.30, .72, tile(9, 1) * .7 + tile(3, 2) * .3)
    line = smooth(.24, .62, blur(pen, .55 * k) * (.80 + .35 * press) + blur(widen(pen, 3), .7 * k) * .42 * press)
    # свет слева сверху: тень справа и снизу, край у неё живой
    solid = smooth(.45, .75, a); s = round(4.5 * k); lit = np.zeros_like(solid); lit[:-s, :-s] = solid[s:, s:]
    shade = smooth(.62, .42, blur(lit, 2 * k) + (pool_n - .5) * .42) * solid
    rim = np.clip(1 - blur(solid, 3 * k), 0, 1) * solid * .18 + blur(line, 1.6 * k) * solid * .16
    c = (c * .92 + WARM * .08) * (1.12 - .26 * (1 - pool_n))[..., None] * (1 - shade[..., None] * np.array([.27, .29, .17]))
    c = np.clip(c * (1 - np.clip(rim, 0, 1)[..., None]) * (1 + (grain - .5) * .16)[..., None], 0, 1)
    alpha = line + a * (1 - line); c = (INK * line[..., None] + c * (a * (1 - line))[..., None]) / np.maximum(alpha, 1e-3)[..., None]
    return Image.fromarray((np.clip(np.dstack([c, alpha]), 0, 1) * 255 + .5).astype(np.uint8), 'RGBA')


def pack(job):
    kind, src = job; to = ROOT / 'art' / kind / (src.stem + '.webp')
    paint(Image.open(src), Image.open(src.with_name(src.stem + '.pen.png')), CELL[kind], DENSITY[kind]).save(to, quality=84, method=5, exact=False)
    setup = to.with_name(to.name + '.import')
    if not setup.exists():
        params = re.search(r'\[params\].*', (ROOT / 'art/heroes/stefan.webp.import').read_text(), re.S).group(0)
        setup.write_text(f'[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[deps]\n\nsource_file="res://art/{kind}/{to.name}"\n\n{params}')
    return to.stat().st_size


if __name__ == '__main__':
    jobs = []
    for d in CELL:
        (ROOT / 'art' / d).mkdir(exist_ok=True)
        jobs += [(d, f) for f in sorted((pathlib.Path(sys.argv[1]) / d).glob('*.png')) if not f.name.endswith('.pen.png')]
    with ProcessPoolExecutor() as run:
        print('листов', len(jobs), 'всего', round(sum(run.map(pack, jobs)) / 1e6, 2), 'МБ')
