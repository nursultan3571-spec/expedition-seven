"""Собирает data/regions/region_01_pass.json из выгрузки пробы и описания особых мест."""
import json, os, sys
import numpy as np
from PIL import Image
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
src, vale = sys.argv[1:3]
p = json.load(open(src)); A = json.load(open(ROOT + '/data/regions/region_01_art.json'))
top = np.array(Image.open(ROOT + '/art/region_01/vista/ledge.webp'))[:, :, 3] > 127
prof = top.argmax(0).astype(float)
for _ in range(3): prof[4:-4] = (prof[:-8] + 2 * prof[4:-4] + prof[8:]) / 4
def layer(tex, x, base, scale, speed, haze, phase, dark=1, flip=False): return dict(kind='layer', tex=tex, x=x, base=base, scale=scale, speed=speed, haze=haze, phase=phase, dark=dark, flip=flip)
def cloud(tex, x, y, scale, speed, alpha): return dict(kind='cloud', tex=tex, x=x, y=y, scale=scale, speed=speed, alpha=alpha)
def fogb(y, h, alpha, phase): return dict(kind='mist', y=y, h=h, alpha=alpha, phase=phase)
side = dict(id='gorge', type='side', title='Ветреный перевал', button='К ущелью', from_y=1930, to_y=1640, seconds=21, travel=1080, hour_speed=.035, layers=[
    cloud('cl0', 100, 90, 1.1, .03, .75), cloud('cl2', 900, 170, .8, .03, .65), cloud('cl1', 1500, 60, 1.2, .04, .7),
    layer('w1', -380, 655, .95, .07, .30, 1), layer('w1', 1360, 650, .9, .07, .34, 1, flip=True), fogb(630, 200, .8, 1),
    layer('w2', 330, 740, .72, .13, .12, 2), cloud('cl1', 560, 250, .7, .16, .8), fogb(715, 230, .95, 2),
    layer('w3', -760, 790, .92, .25, .16, 3), layer('w3', 1120, 800, .95, .25, .16, 3, flip=True), fogb(775, 220, .9, 3), dict(kind='birds'),
    layer('w4', -560, 960, 1.0, .52, .03, 4, .96), layer('w5', 1180, 970, 1.0, .52, .03, 5, .96), fogb(840, 200, .7, 4),
    dict(kind='trees', y=745, items=[['tb0', -250, .42], ['tb1', -190, .34], ['tb1', 90, .40], ['tb0', 860, .38], ['tb1', 905, .30], ['tb0', 1530, .44], ['tb1', 1590, .36], ['tb0', 1660, .40], ['tb1', 1990, .42], ['tb0', 2280, .40], ['tb1', 2340, .33]]),
    layer('ledge', -520, 1125, 1, 1, 0, 6), layer('ledge', 2079, 1125, 1, 1, 0, 6, flip=True), dict(kind='party', y=745), fogb(905, 210, .75, 5),
    layer('tb0', -60, 1010, 1.25, 1.6, 0, 7, .42), layer('tb1', 2900, 1010, 1.2, 1.6, 0, 8, .42), layer('tb0', 3180, 1010, 1.5, 1.6, 0, 9, .42)],
    ledge_x=-520, ledge_top=[round(float(v), 1) for v in prof[::10]])
gaze = dict(id='elder', type='gaze', title='Белый Старец', button='К Белому Старцу', at_y=1380, map_view=190, clear=[[175, 120], [80, 170]], dive_seconds=2.4, rise_seconds=2.2,
    party=[[-.31, .03], [-.02, -.05], [.27, .05]], near=dict(tex='near', rect=[905, 1120, 620, 440], edge_z=-1.75),
    # t — секунда, pos — где камера (1 = 100 px карты), fall — её высота как доля той, с которой вид совпадает с картой, pitch — наклон вниз в градусах, fov — угол обзора
    camera=[dict(t=0, pos=[0, 0, -.15], fall=1, pitch=90, fov=40), dict(t=1.4, pos=[0, 0, .62], fall=.77, pitch=69, fov=40), dict(t=2.9, pos=[0, 1.45, 1.35], pitch=47, fov=40),
            dict(t=5.4, pos=[-.10, .66, 1.85], pitch=14, fov=40), dict(t=7.0, pos=[-.14, .56, 1.95], pitch=3, fov=39), dict(t=10.8, pos=[-.10, .50, 2.05], pitch=-23, fov=39), dict(t=12.0, pos=[-.05, .54, 2.15], pitch=-24, fov=39.5),
            dict(t=16.4, pos=[.75, 1.30, 4.3], pitch=-9.5, fov=60), dict(t=19.0, pos=[.90, 1.36, 4.5], pitch=-9.2, fov=60),
            dict(t=21.8, pos=[0, 1.45, 1.35], pitch=47, fov=42), dict(t=23.8, pos=[0, 0, -.15], fall=1, pitch=90, fov=40)], uncut_at=21.6,
    wash=[[0, 0], [4.6, 1], [7.4, 24], [9.4, 48], [12.6, 98], [30, 135]], title_from=14.8, title_to=18.8, theme_at=3.6, hint=260,
    sun=[.30, .62], reveal=dict(elevation=330, radius=1500),
    vale=dict(tex='vale', trees='region_01_vale_trees', px_per_unit=30, x0=1024, z0=-70, profile=[[-70, 1.9], [-46, 1.0], [-34, .1], [-28, -.45], [-22, -1.7], [-16, -3.1], [-9, -3.5], [0, -3.6]], side_rise=3.2),
    layers=[
        dict(kind='card', tex='cl1', x=-34, y=25, z=-95, width=46, haze=.25, drift=.10, shade=1.0), dict(kind='card', tex='cl0', x=30, y=33, z=-95, width=52, haze=.2, drift=.08), dict(kind='card', tex='cl2', x=-6, y=39, z=-95, width=40, haze=.25, drift=.09),
        dict(kind='card', tex='vf', x=-6, z=-88, y=2.5, width=130, haze=.28, haze_low=.45), dict(kind='vale'),
        dict(kind='card', tex='vp', x=6.5, z=-66, y=-1.8, width=78, haze=.05, haze_low=.55), dict(kind='card', tex='cl0', x=-6, y=13.5, z=-64, width=20, haze=.18, drift=.18, fade=.85), dict(kind='card', tex='cl2', x=19, y=17.5, z=-64, width=17, haze=.18, drift=.14, fade=.8),
        dict(kind='mist', x=6, y=4.2, z=-62, w=70, h=8, amount=.95),
        dict(kind='card', tex='vl', x=-29, z=-49, y=-.6, width=40, haze=.05, haze_low=.40), dict(kind='card', tex='vr', x=36, z=-51, y=-.8, width=42, haze=.06, haze_low=.42),
        dict(kind='mist', x=0, y=3.0, z=-46, w=90, h=5, amount=.75),
        dict(kind='card', tex='vh', x=-19, z=-41, y=-.4, width=30, haze_low=.25), dict(kind='card', tex='vh', x=20, z=-42, y=-.5, width=32, haze_low=.25, flip=True),
        dict(kind='trees', z_from=-60, z_to=-28.4), dict(kind='card', tex='camp', x=-2.1, z=-28, y='ground', width=9.6, haze_low=.06, glow=1), dict(kind='smoke', x=-3.0, y=1.9, z=-28), dict(kind='smoke', x=-.2, y=1.7, z=-28),
        dict(kind='trees', z_from=-28.4, z_to=-3), dict(kind='mist', x=-8, y=-1.4, z=-17, w=46, h=3.2, amount=.55), dict(kind='birds', x=-9, y=2.2, z=-24, speed=.55, count=9), dict(kind='birds', x=14, y=9, z=-50, speed=-.5, count=7),
        dict(kind='near'),
        dict(kind='props', items=[['rock1', -1.62, -1.30, .62, 0], ['rock0', 1.30, -1.40, .46, 0], ['tb0', -2.52, -.95, 2.15, .6], ['tb1', -2.70, -.35, 1.7, .6], ['tb1', 2.55, -1.0, 1.95, .6], ['rock2', 2.0, -.45, .80, 0]], grass=130, grass_seed=4)])
out = dict(id='region_01_pass', note='Мир измеряется в пикселях карты, y вниз. Точка объекта — середина нижнего края.', title='Северная окраина', start_hour=8.0, start_at=64, walk_speed=27, hour_speed=.12,
    size=p['size'], road=p['road'], road_valley=p['road_valley'], river=p['river'], elevation=dict(base=26, bumps=[dict(y=1790, radius=230, height=300)]),
    massifs=p['massifs'], props=p['props'], labels=p['labels'], mist=p['mist'], smoke=[[1258, 3345, 128], [1245, 1050, 18]], lamps=[[1335, 3340, 190], [1245, 1055, 230]],
    clouds=[['cl0', 200, 2950, 1, 15], ['cl1', 1500, 2550, 1.2, 12], ['cl2', 2700, 2150, .95, 14], ['cl0', 900, 1750, 1.25, 11], ['cl1', 3000, 1400, 1, 13], ['cl2', 1900, 950, 1.15, 12], ['cl1', 500, 3500, 1.1, 14], ['cl0', 3300, 3150, .9, 13], ['cl2', 1100, 500, 1.2, 12]],
    party=['stefan', 'vera', 'darian'], vistas=[side, gaze], trees=[[t['x'], t['y'], t['id'], t['scale']] for t in p['trees']])
# на уступе остаётся только земля: перед раскрытием кадр карты должен совпасть с первым кадром сцены
road = np.array(p['road'], float); k = int(np.abs(road[:, 1] - gaze['at_y']).argmin()); spot = road[k] + [(gaze['at_y'] - road[k, 1]) * 0, 0]
seg = [(a + (b - a) * (gaze['at_y'] - a[1]) / (b[1] - a[1])) for a, b in zip(road[:-1], road[1:]) if (a[1] - gaze['at_y']) * (b[1] - gaze['at_y']) <= 0]
spot = seg[0] if seg else spot
def clear(x, y): return any(abs(x - spot[0]) < w and -h < y - spot[1] < h + 40 for w, h in gaze['clear'])
n = len(out['trees']); out['trees'] = [t for t in out['trees'] if not clear(t[0], t[1])]; print('у смотровой точки убрано деревьев:', n - len(out['trees']))
for m in out['massifs']:
    if m['id'] in ('c1', 'c2') and abs(m['y'] - spot[1]) < 140 and abs(m['x'] - spot[0]) < 260: m['x'] = round(spot[0] + (-275 if m['x'] < spot[0] else 275)); print('камни отодвинуты', m)
for l in out['labels']:
    if l['text'] == 'Пограничный стан': l.update(x=1235, y=925)   # на прежнем месте надпись закрывал лес
def dump(o): return json.dumps(o, ensure_ascii=False)
with open(ROOT + '/data/regions/region_01_pass.json', 'w') as f:
    f.write('{\n'); ks = list(out)
    for k in ks:
        v = out[k]; end = ',\n' if k != ks[-1] else '\n'
        if k == 'vistas': f.write(' "vistas": ' + json.dumps(v, ensure_ascii=False, indent=1).replace('\n', '\n ') + end)
        else: f.write(f' "{k}": {dump(v)}{end}')
    f.write('}\n')
json.dump(json.load(open(vale)), open(ROOT + '/data/regions/region_01_vale_trees.json', 'w'))
