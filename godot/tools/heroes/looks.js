/* Рисует фигурки всех подклассов и врагов в PNG той же функцией, что в HTML-демке.
   Герой: 8 кадров в строке, строки — шаг, стойка, действия (4 кадра удара, 2 сидит, лежит, упал). Враг: 4 кадра в строке, строки — стойка, стойка, удар.
   node tools/heroes/looks.js <куда>, затем python3 tools/heroes/pack_looks.py <откуда>   (нужен playwright с Chromium) */
const { chromium } = require('playwright'), fs = require('fs'), path = require('path');
const HEROES = JSON.parse(fs.readFileSync(path.join(__dirname, '../../data/heroes/heroes.json'), 'utf8')).classes, FOES = JSON.parse(fs.readFileSync(path.join(__dirname, '../../data/battle/foes.json'), 'utf8')).foes;
/* видимое оружие; имена совпадают с Hero.look() */
const ARMS = { guard: { _sword: { wp: 'Меч и щит' }, _spear: { wp: 'Копьё и щит' }, _hammer: { wp: 'Молот и щит' } }, bers: { _axe: { wp: 'Секира' }, _sword: { wp: 'Двуручный меч' } }, pala: { _shield: { role: 'Бастион' }, _sword: { role: 'Штурмовик' } } };
(async () => {
  const b = await chromium.launch(), p = await b.newPage(); p.on('pageerror', e => { console.log(e.message); process.exitCode = 1; });
  await p.setContent('<canvas id=c></canvas><script>' + ['figure.js', 'foe.js'].map(f => fs.readFileSync(path.join(__dirname, f), 'utf8')).join('\n') + '</script>');
  await p.evaluate(cols => { for (const k in cols) SUBS[k] = { col: cols[k] }; window.sheet = (w, h, draw) => { const c = document.getElementById('c'); c.width = w; c.height = h; const g = c.getContext('2d'); g.clearRect(0, 0, w, h); draw(g); return c.toDataURL('image/png').split(',')[1]; }; }, Object.fromEntries(Object.entries(HEROES).map(([k, s]) => [k, s.colors])));
  const put = (d, n, s) => { fs.mkdirSync(path.join(process.argv[2], d), { recursive: true }); fs.writeFileSync(path.join(process.argv[2], d, n + '.png'), Buffer.from(s, 'base64')); };
  let n = 0;
  for (const sub in HEROES) for (const ppl of HEROES[sub].peoples) for (const g of ['m', 'f']) for (const [arm, build] of Object.entries(ARMS[sub] || { '': {} })) {
    const h = { id: 3 + n * 5, sub, ppl, g, build }; n++;
    put('looks', `${sub}_${ppl.toLowerCase()}${g}${arm}`, await p.evaluate(h => { const Q = 192, s = 2.1, sd = h.id * 7919 % 97, T = 2 * Math.PI; return sheet(8 * Q, 3 * Q, c => { for (let i = 0; i < 8; i++) {
      const x = (i + .5) * Q, y = r => (r + .96) * Q, a = i / 8 * T, box = r => { c.save(); c.beginPath(); c.rect(i * Q, r * Q, Q, Q); c.clip(); };
      box(0); figure(c, x, y(0), s, h, { t: (a - sd) / 7, pose: 'walk', noShadow: 1 }); c.restore(); box(1); figure(c, x, y(1), s, h, { t: (a - sd) / 1.8, noShadow: 1 }); c.restore();
      box(2); const t = -sd / 1.8; if (i < 4) figure(c, x, y(2), s, h, { t, swing: 1 - i * .25, noShadow: 1 }); else if (i < 6) figure(c, x, y(2), s, h, { t: t + (i - 4) * 1.7, pose: 'sit', noShadow: 1 }); else if (i === 6) figure(c, x - 8 * s, y(2), s, h, { t, pose: 'lie' }); else figure(c, x - 30 * s, y(2) - 6, s, h, { t, pose: 'down', noShadow: 1 }); c.restore(); } }); }, h));
  }
  for (const art of new Set(Object.values(FOES).map(f => f.art))) put('foes', art, await p.evaluate(art => { const Q = 288, s = 1.9; return sheet(4 * Q, 3 * Q, c => { for (let i = 0; i < 12; i++) { const x = (i % 4 + .5) * Q, y = (Math.floor(i / 4) + .94) * Q, T = 2 * Math.PI, w = { bird: 6, thug: 1.8, chief: 1.8, merc: 1.8, bow: 1.8 }[art] || 2.4; foe(c, x, y, s, art, i < 8 ? { t: i / 8 * T / w, i: 0 } : { t: 0, i: 0, swing: 1 - (i - 8) * .25 }); } }); }, art));
  await b.close(); console.log('героев', n, 'врагов', new Set(Object.values(FOES).map(f => f.art)).size);
})();
