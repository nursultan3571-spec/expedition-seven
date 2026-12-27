"""Складывает листы из looks.js в art/looks и art/foes: python3 tools/heroes/pack_looks.py <папка с PNG>
Рядом с новой картинкой кладёт настройки импорта, такие же, как у прежних листов героев."""
import pathlib, re, sys
from PIL import Image

ROOT = pathlib.Path(__file__).resolve().parents[2]
params = re.search(r'\[params\].*', (ROOT / 'art/heroes/stefan.webp.import').read_text(), re.S).group(0)
total = 0
for d in ('looks', 'foes'):
    (ROOT / 'art' / d).mkdir(exist_ok=True)
    for src in sorted((pathlib.Path(sys.argv[1]) / d).glob('*.png')):
        to = ROOT / 'art' / d / (src.stem + '.webp')
        Image.open(src).convert('RGBA').save(to, quality=90, method=6, exact=False)
        total += to.stat().st_size
        setup = to.with_name(to.name + '.import')
        if not setup.exists():
            setup.write_text(f'[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[deps]\n\nsource_file="res://art/{d}/{to.name}"\n\n{params}')
print('всего', round(total / 1e6, 2), 'МБ')
