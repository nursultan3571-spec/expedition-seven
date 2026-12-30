"""Собирает картинки нода для Godot: атлас мелочи, краска и чернильный набросок.
   python3 tools/pack_art.py <готовые webp из godot-handoff/art> <out рисовальщика> <png героев>"""
import sys, json, os
import numpy as np
from PIL import Image
HAND, OUT, HERO = sys.argv[1:4]
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ART = ROOT + '/art/region_01'
def pam(f):
    b = open(f, 'rb').read(); i = b.index(b'ENDHDR\n'); h = dict(l.split() for l in b[:i].decode().split('\n')[1:] if len(l.split()) == 2)
    return Image.fromarray(np.frombuffer(b[i + 7:], np.uint8).reshape(int(h['HEIGHT']), int(h['WIDTH']), 4))
def save(im, f, q=92): im.save(f, 'WEBP', quality=q, method=5, alpha_quality=95); print(f.replace(ROOT, ''), im.size, os.path.getsize(f) >> 10, 'КБ')
def ink_of(n): return Image.open(f'{HAND}/ink_wash/{n}.webp').convert('RGBA')
def sk_of(n): return Image.open(f'{HAND}/sketch/{n}.webp').convert('RGBA').getchannel('A')   # яркость = чернила
def new_ink(n): return pam(f'{OUT}/{n}_w.pam')
def new_sk(n): return Image.fromarray(np.array(pam(f'{OUT}/{n}_s.pam'))[:, :, 0])
def atlas(names, ink, sk, W, fa, fs, pad=6):
    x = y = pad; rh = 0; rect = {}; ims = {n: ink(n) for n in names}
    for n in sorted(names, key=lambda n: -ims[n].height):
        w, h = ims[n].size
        if x + w + pad > W: x = pad; y += rh + pad * 2; rh = 0
        rect[n] = [x, y, w, h]; x += w + pad * 2; rh = max(rh, h)
    H = y + rh + pad; A = Image.new('RGBA', (W, H)); S = Image.new('L', (W, H))
    for n, (a, b, w, h) in rect.items(): A.paste(ims[n], (a, b)); S.paste(sk(n), (a, b))
    save(A, fa); save(S, fs); return {'size': [W, H], 'rects': rect}
sizes = {}
for n in ['gr', 'mL', 'mR', 'bL', 'bR', 'pk', 'f1', 'f2', 'f3', 'h1', 'h2', 'c1', 'c2']:
    i = ink_of(n); sizes[n] = i.size; save(i.convert('RGB') if 0 else i, f'{ART}/map/{n}.webp'); save(sk_of(n), f'{ART}/sketch/{n}.webp', 80)
at = atlas(['t%d' % k for k in range(8)] + ['tower', 'sign', 'tent0', 'tent1', 'tent2'], ink_of, sk_of, 1024, f'{ART}/map/atlas.webp', f'{ART}/sketch/atlas.webp')
for n in ['cl0', 'cl1', 'cl2']: save(ink_of(n), f'{ART}/map/{n}.webp')
for n in ['w1', 'w2', 'w3', 'w4', 'w5', 'ledge', 'tb0', 'tb1']: i = ink_of(n); sizes[n] = i.size; save(i, f'{ART}/vista/{n}.webp')
for n in ['vp', 'vl', 'vr', 'vf', 'vh', 'camp']: i = new_ink(n); sizes[n] = i.size; save(i, f'{ART}/vista/{n}.webp'); save(new_sk(n), f'{ART}/sketch/{n}.webp', 80)
for n in ['near', 'vale']: i = new_ink(n).convert('RGB'); sizes[n] = i.size; save(i, f'{ART}/vista/{n}.webp', 88)
save(new_sk('vale'), f'{ART}/sketch/vale.webp', 80)
nn = ['grass%d' % k for k in range(4)] + ['rock%d' % k for k in range(3)] + ['tb0', 'tb1']
an = atlas(nn, lambda n: ink_of(n) if n[0] == 't' else new_ink(n), lambda n: sk_of(n) if n[0] == 't' else new_sk(n), 1024, f'{ART}/vista/atlas_near.webp', f'{ART}/sketch/atlas_near.webp')
for f in os.listdir(HERO): save(Image.open(f'{HERO}/{f}').convert('RGBA'), f'{ROOT}/art/heroes/{f[:-4]}.webp', 95)
json.dump({'sizes': sizes, 'atlas': at, 'atlas_near': an}, open(ROOT + '/data/regions/region_01_art.json', 'w'), indent=1)
