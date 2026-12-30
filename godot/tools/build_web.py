"""Из сборки Godot для браузера делает две удобные: страницу с файлами рядом и один автономный HTML.
   Сначала: mkdir -p build/web build/web_showcase && touch build/.gdignore
   Глава:  godot --headless --path . --export-release Web && python3 tools/build_web.py
   Шоукейс перевала:  godot --headless --path . --export-release "Web showcase" && python3 tools/build_web.py showcase"""
import base64, gzip, json, os, re, shutil, sys
KIND = '_showcase' if 'showcase' in sys.argv[1:] else ''
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); W = f'{ROOT}/build/web{KIND}/'; P = f'{ROOT}/build/page{KIND}/'; ONE = f'{ROOT}/build/expedition-seven{KIND or "_chapter"}.html'
os.makedirs(P, exist_ok=True)
html = open(W + 'index.html', encoding='utf8').read()
if KIND: html = html.replace('Expedition Seven: первая глава', 'Expedition Seven: перевал')
js = open(W + 'index.js', encoding='utf8').read()
MARK = '<!-- движок -->'
raw = {n: open(W + n, 'rb').read() for n in ('index.wasm', 'index.pck')}
gz = {'index.wasm': gzip.compress(raw['index.wasm'], 9, mtime=0), 'index.pck': raw['index.pck']}
work = [f for f in os.listdir(W) if f.endswith('.worklet.js')]
# 1. страница: движок сжат, всё лежит рядом скриптами по 3 МБ, их отдаёт любой хостинг
CHUNK = 3 << 20
table = {}
for n, f in {'index.wasm': 'engine', 'index.pck': 'game'}.items():
    ps = [base64.b64encode(gz[n][i:i + CHUNK]).decode() for i in range(0, len(gz[n]), CHUNK)]
    for k, p in enumerate(ps): open(f'{P}{f}-{k}.js', 'w').write(f'window.E7P = "{p}";\n')
    table[n] = {'parts': [f'{f}-{k}.js' for k in range(len(ps))], 'size': sum(map(len, ps)), 'gzip': n.endswith('wasm')}
for f in ['index.js'] + work: shutil.copy(W + f, P)
open(P + 'index.html', 'w', encoding='utf8').write(html.replace(MARK, f'<script>window.E7 = {json.dumps(table)};</script>\n' + MARK))
# 2. один файл: то же самое в base64, звуковые модули через data:
STEP = 3 * 262144
def parts(n): return ',\n'.join('"' + base64.b64encode(gz[n][i:i + STEP]).decode() + '"' for i in range(0, len(gz[n]), STEP))
def b64len(n): return sum(len(base64.b64encode(gz[n][i:i + STEP])) for i in range(0, len(gz[n]), STEP))
one = html.replace(MARK, '<script>window.E7 = {};\n' + '\n'.join(f'window.E7["{n}"] = {{ size: {b64len(n)}, gzip: {str(n.endswith("wasm")).lower()}, data: () => [{parts(n)}] }};' for n in gz) + '\n'
    + 'window.E7W = ' + json.dumps({f: open(W + f, encoding='utf8').read() for f in work}).replace('</', '<\\/') + ''';
if (window.AudioWorklet) { const add = AudioWorklet.prototype.addModule; AudioWorklet.prototype.addModule = function (u, o) { const t = window.E7W[String(u).split('/').pop()]; return add.call(this, t ? 'data:text/javascript;charset=utf-8,' + encodeURIComponent(t) : u, o); }; }
</script>\n''' + MARK)
one = re.sub(r'<script src="index\.js"></script>', lambda m: '<script>\n' + js.replace('</script', '<\\/script') + '\n</script>', one)
one = re.sub(r'<link[^>]*(icon)[^>]*>', '', one)
open(ONE, 'w', encoding='utf8').write(one)
for d in (W, P): print(d.replace(ROOT, ''), {f: f'{os.path.getsize(d + f) / 1048576:.2f} МБ' for f in sorted(os.listdir(d))})
used = {p for t in table.values() for p in t['parts']}
old = sorted(f for f in os.listdir(P) if re.fullmatch(r'(engine|game)-\d+\.js', f) and f not in used)
if old: print('остались от прошлой сборки и не нужны:', ', '.join(old))
print('один файл', ONE.replace(ROOT, ''), f'{os.path.getsize(ONE) / 1048576:.1f} МБ')
