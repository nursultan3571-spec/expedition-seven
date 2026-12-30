/* Рисует кадры героев в PNG: строки — шаг, стойка, шаг со спины, стойка со спины; 12 кадров в строке. Отдельно крупный вид со спины и птицы.
   node tools/heroes/render.js <куда>   (нужен playwright с Chromium) */
const { chromium } = require('playwright'), fs = require('fs'), path = require('path');
const HEROES = [['stefan', { id: 1, sub: 'guard' }], ['vera', { id: 2, sub: 'red', g: 'f' }], ['darian', { id: 5, sub: 'scout' }]];
(async () => {
  const b = await chromium.launch(), p = await b.newPage(); p.on('pageerror', e => { console.log(e.message); process.exitCode = 1; });
  await p.setContent('<canvas id=c></canvas><script>' + ['figure.js', 'back.js'].map(f => fs.readFileSync(path.join(__dirname, f), 'utf8')).join('\n') + '</script>');
  const shot = (fn, arg) => p.evaluate(fn, arg), put = (n, d) => fs.writeFileSync(path.join(process.argv[2], n + '.png'), Buffer.from(d, 'base64'));
  await p.evaluate(() => { window.sheet = (w, h, draw) => { const c = document.getElementById('c'); c.width = w; c.height = h; const g = c.getContext('2d'); g.clearRect(0, 0, w, h); draw(g); return c.toDataURL('image/png').split(',')[1]; }; });
  for (const [n, h] of HEROES) {
    put(n, await shot(h => { const N = 12, Q = 168, s = 2.1, sd = (h.id || 1) * 7919 % 97; return sheet(N * Q, 4 * Q, g => { for (let i = 0; i < N; i++) { const a = i / N * TAU, x = (i + .5) * Q;
      figure(g, x, Q * .96, s, h, { t: (a - sd) / 7, pose: 'walk', noShadow: 1 }); figure(g, x, Q * 1.96, s, h, { t: (a - sd) / 1.8, noShadow: 1 });
      figureBack(g, x, Q * 2.96, s, h, { ph: a, pose: 'walk' }); figureBack(g, x, Q * 3.96, s, h, { ph: a }); } }); }, h));
    /* крупно со спины — для раскрытия пейзажа */
    put(n + '_big', await shot(h => { const N = 6, Q = 440; return sheet(N * Q, Q, g => { for (let i = 0; i < N; i++) figureBack(g, (i + .5) * Q, Q * .96, 5.5, h, { ph: i / N * TAU }); }); }, h));
  }
  put('birds', await shot(() => sheet(384, 128, g => [[-30, -8], [-6, 2], [22, 10]].forEach(([w, m], i) => { g.save(); g.translate(64 + i * 128, 66); g.fillStyle = '#2f2a33'; g.beginPath(); g.moveTo(-52, w); g.quadraticCurveTo(-26, m - 12, 0, -5); g.quadraticCurveTo(26, m - 12, 52, w); g.quadraticCurveTo(26, m + 2, 5, 6); g.lineTo(0, 13); g.lineTo(-5, 6); g.quadraticCurveTo(-26, m + 2, -52, w); g.fill(); g.restore(); }))));
  await b.close();
})();
