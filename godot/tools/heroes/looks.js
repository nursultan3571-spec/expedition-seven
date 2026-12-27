/* Рисует фигурки всех подклассов, врагов и встречных в PNG той же функцией, что в HTML-демке. Герой со спины — отдельный лист в backs. На каждый лист две картинки: краска и линии пера (*.pen.png).
   Герой: 8 кадров в строке, строки — шаг, стойка, действия (4 кадра удара, 2 сидит, лежит, упал). Враг: 4 кадра в строке, строки — стойка, стойка, удар.
   node tools/heroes/looks.js <куда>, затем python3 tools/heroes/pack_looks.py <откуда>   (нужен playwright с Chromium) */
const { chromium } = require('playwright'), fs = require('fs'), path = require('path');
const HEROES = JSON.parse(fs.readFileSync(path.join(__dirname, '../../data/heroes/heroes.json'), 'utf8')).classes, FOES = JSON.parse(fs.readFileSync(path.join(__dirname, '../../data/battle/foes.json'), 'utf8')).foes;
/* видимое оружие; имена совпадают с Hero.look() */
const ARMS = { guard: { _sword: { wp: 'Меч и щит' }, _spear: { wp: 'Копьё и щит' }, _hammer: { wp: 'Молот и щит' } }, bers: { _axe: { wp: 'Секира' }, _sword: { wp: 'Двуручный меч' } }, pala: { _shield: { role: 'Бастион' }, _sword: { role: 'Штурмовик' } } };
(async () => {
  const b = await chromium.launch(), p = await b.newPage(); p.on('pageerror', e => { console.log(e.message); process.exitCode = 1; });
  await p.setContent('<canvas id=c></canvas><script>let UNIT=3.15;' + ['figure.js', 'back.js', 'foe.js', 'folk.js', 'pen.js'].map(f => fs.readFileSync(path.join(__dirname, f), 'utf8')).join('\n') + '</script>');
  await p.evaluate(cols => { for (const k in cols) SUBS[k] = { col: cols[k] }; window.sheet = (w, h, draw) => { const c = document.getElementById('c'); c.width = w; c.height = h; const g = c.getContext('2d'); g.clearRect(0, 0, w, h); draw(g); return c.toDataURL('image/png').split(',')[1]; }; window.both = f => [0, 1].map(k => { PEN = k; return f(); }); const small = ell; ell = (c, x, y, a, b, f, r) => { c.tiny = PEN && Math.max(a, b) < 1.8; small(c, x, y, a, b, f, r); c.tiny = false; }; }, Object.fromEntries(Object.entries(HEROES).map(([k, s]) => [k, s.colors])));
  const put = (d, n, two) => two.forEach((s, k) => { fs.mkdirSync(path.join(process.argv[2], d), { recursive: true }); fs.writeFileSync(path.join(process.argv[2], d, n + (k ? '.pen' : '') + '.png'), Buffer.from(s, 'base64')); });
  let n = 0;
  for (const sub in HEROES) for (const ppl of HEROES[sub].peoples) for (const g of ['m', 'f']) for (const [arm, build] of Object.entries(ARMS[sub] || { '': {} })) {
    const h = { id: 3 + n * 5, sub, ppl, g, build }; n++;
    const name = `${sub}_${ppl.toLowerCase()}${g}${arm}`;
    /* со спины: шесть кадров стойки, крупно, для раскрытия пейзажа */
    put('backs', name, await p.evaluate(h => { const N = 6, Q = 320, s = 4; UNIT = s; return both(() => sheet(N * Q, Q, c => { for (let i = 0; i < N; i++) { c.save(); c.beginPath(); c.rect(i * Q, 0, Q, Q); c.clip(); figureBack(c, (i + .5) * Q, Q * .96, s, h, { ph: i / N * TAU, arms: 1 }); c.restore(); } })); }, h));
    put('looks', name, await p.evaluate(h => { const Q = 288, s = 3.15, sd = h.id * 7919 % 97, T = 2 * Math.PI; UNIT = s; return both(() => sheet(8 * Q, 3 * Q, c => { for (let i = 0; i < 8; i++) {
      const x = (i + .5) * Q, y = r => (r + .96) * Q, a = i / 8 * T, box = r => { c.save(); c.beginPath(); c.rect(i * Q, r * Q, Q, Q); c.clip(); };
      box(0); figure(c, x, y(0), s, h, { t: (a - sd) / 7, pose: 'walk', noShadow: 1 }); c.restore(); box(1); figure(c, x, y(1), s, h, { t: (a - sd) / 1.8, noShadow: 1 }); c.restore();
      box(2); const t = -sd / 1.8; if (i < 4) figure(c, x, y(2), s, h, { t, swing: 1 - i * .25, noShadow: 1 }); else if (i < 6) figure(c, x, y(2), s, h, { t: t + (i - 4) * 1.7, pose: 'sit', noShadow: 1 }); else if (i === 6) figure(c, x - 8 * s, y(2), s, h, { t, pose: 'lie' }); else figure(c, x - 30 * s, y(2) - 9, s, h, { t, pose: 'down', noShadow: 1 }); c.restore(); } })); }, h));
  }
  for (const art of new Set(Object.values(FOES).map(f => f.art))) put('foes', art, await p.evaluate(art => { const Q = 432, s = 2.85; UNIT = s; return both(() => sheet(4 * Q, 3 * Q, c => { for (let i = 0; i < 12; i++) { const x = (i % 4 + .5) * Q, y = (Math.floor(i / 4) + .94) * Q, T = 2 * Math.PI, w = { bird: 6, thug: 1.8, chief: 1.8, merc: 1.8, bow: 1.8 }[art] || 2.4; foe(c, x, y, s, art, i < 8 ? { t: i / 8 * T / w, i: 0 } : { t: 0, i: 0, swing: 1 - (i - 8) * .25 }); } })); }, art));
  /* встречные: сетка та же, что у врагов */
  const people = await p.evaluate(() => Object.keys(FOLK));
  for (const who of people) put('folk', who, await p.evaluate(who => { const Q = 432, s = 2.85; UNIT = s; return both(() => sheet(4 * Q, 3 * Q, c => { for (let i = 0; i < 12; i++) folk(c, (i % 4 + .5) * Q, (Math.floor(i / 4) + .94) * Q, s, who, i < 8 ? { t: i / 8 * 2 * Math.PI / (who === 'horse' ? 2 : 1.8) } : { swing: 1 - (i - 8) * .25 }); })); }, who));
  await b.close(); console.log('героев', n, 'встречных', people.length, 'врагов', new Set(Object.values(FOES).map(f => f.art)).size);
})();
