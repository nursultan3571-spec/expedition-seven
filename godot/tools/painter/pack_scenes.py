"""Рисует земли, дали и предметы для картин сцен и складывает их в art/scenery: python3 tools/painter/pack_scenes.py [имя ...]
Имена — как в scene_land.cpp и scene_props.cpp, без имён рисуется всё. Нужны g++, numpy и Pillow."""
import pathlib, re, subprocess, sys
from topng import pam

HERE = pathlib.Path(__file__).resolve().parent; ROOT = HERE.parents[1]; TO = ROOT / 'art/scenery'
(HERE / 'out').mkdir(exist_ok=True); TO.mkdir(exist_ok=True)
params = re.search(r'\[params\].*', (ROOT / 'art/heroes/stefan.webp.import').read_text(), re.S).group(0)
only = sys.argv[1:] or ['']
for src in ('scene_land', 'scene_props'):
    subprocess.run(['g++', '-O3', '-march=native', '-ffast-math', '-std=c++17', f'{src}.cpp', '-o', src], cwd=HERE, check=True)
jobs = [subprocess.Popen([f'./{src}', k], cwd=HERE, stdout=subprocess.PIPE, text=True) for src in ('scene_land', 'scene_props') for k in only]
total = 0
for name in sorted({line.split()[0] for j in jobs for line in j.communicate()[0].splitlines()}):
    to = TO / f'{name}.webp'
    pam(str(HERE / f'out/{name}.pam')).save(to, quality=82, method=6, exact=False); total += to.stat().st_size
    setup = to.with_name(to.name + '.import')
    if not setup.exists():
        setup.write_text(f'[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[deps]\n\nsource_file="res://art/scenery/{to.name}"\n\n{params}')
    print(name, to.stat().st_size // 1024, 'КБ')
print('всего', round(total / 1e6, 2), 'МБ')
