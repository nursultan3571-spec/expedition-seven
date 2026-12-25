// Проверки сцены «Тракт» в Camera.html. Запуск: node prototypes/tests/camera.test.js [папка для снимков]
// Нужен Playwright с Chromium. Бой прокручивается прямыми вызовами tick(), случайности в нём нет.
const { chromium } = require('playwright');
const path = require('path');
const url = 'file://' + path.resolve(__dirname, '../Camera.html');
const shotsDir = process.argv[2];

// Общие помощники, выполняются на странице.
function helpers() {
  window.STEP = 1 / 60;
  // Чистая сцена: герои стоят на местах и не умирают, врагов расставляет тест.
  window.arena = () => {
    size = 7; start(0); run = false; autoFire = 1e9;
    units = units.slice(0, 7);
    units.forEach(h => { h.hold = true; h.hp = h.max = 1e6; h.cd = 1e9; });
  };
  window.foe = (x, y, extra = {}) => {
    const a = { x, y, i: 0, e: 1, bow: false, boss: false, hp: 1e6, max: 1e6, cd: 0, air: 0, hit: 0, flash: 0, slot: -1, ...extra };
    units.push(a); return a;
  };
  // Поставить n врагов в контакт с героем h.
  window.engage = (h, n) => { for (const s of [0, 1, 5, 2, 4, 3].slice(0, n)) foe(slots(h)[s].x, slots(h)[s].y, { target: h, slot: s }); };
  window.play = sec => { for (let i = 0; i < sec / STEP; i++) tick(STEP); };
  window.idx = u => units.indexOf(u);
}

const tests = {
  'при 3 в контакте следующий вступает в бой с передним героем': () => {
    arena(); const h = units[1]; engage(h, 3);
    const a = foe(300, h.y); play(25);
    return { ok: a.target === h && inContact(a, h) && !a.broke, target: idx(a.target), n: count(h) };
  },
  'при 4 в контакте следующий доходит до тыла': () => {
    arena(); const h = units[1]; engage(h, 4);
    const a = foe(300, h.y); play(25);
    return { ok: a.target.bow && inContact(a, a.target) && a.broke && count(h) === 4, target: idx(a.target), n: count(h) };
  },
  'подходящие, но не дошедшие враги проход не открывают': () => {
    arena(); const h = units[1];
    for (const s of [0, 1, 5, 2]) foe(400 + s * 50, h.y, { target: h, slot: s });
    const a = foe(300, h.y); tick(STEP);
    return { ok: count(h) === 0 && a.target === h };
  },
  'открытый участок одного не открывает соседей': () => {
    arena(); const h = units[1]; engage(h, 4);
    const got = [0, 2, 3].map(i => { const a = foe(300, units[i].y); tick(STEP); const r = idx(a.target); units.pop(); return r; });
    // Прямой путь к тылу может вести к соседнему герою, поэтому проверяем: цель на линии и это не открытый герой.
    return { ok: got.every(i => i < 4 && i !== 1), got };
  },
  'место освободилось: следующий снова связан': () => {
    arena(); const h = units[1]; engage(h, 4); units[7].hp = 0;
    const a = foe(300, h.y); tick(STEP);
    return { ok: a.target === h };
  },
  'место освободилось до прохода: враг возвращается к герою': () => {
    arena(); const h = units[1]; engage(h, 4);
    const a = foe(300, h.y); tick(STEP); const went = a.target.bow; units[7].hp = 0; tick(STEP);
    return { ok: went && a.target === h };
  },
  'павший герой открывает участок': () => {
    arena(); const h = units[1], y = h.y; h.hp = 0;
    const a = foe(300, y); play(25);
    return { ok: a.target.bow && inContact(a, a.target), target: idx(a.target) };
  },
  'уведённый герой открывает участок': () => {
    arena(); const h = units[1], y = h.y; h.x = -700; h.y = 600;
    const a = foe(300, y); play(25);
    return { ok: a.target.bow && inContact(a, a.target), target: idx(a.target) };
  },
  'связанный враг не бросает героя, когда проход открыт': () => {
    arena(); const h = units[1]; engage(h, 5); play(5);
    return { ok: units.slice(7).every(a => a.target === h) };
  },
  'в тылу нет мест: занимается 5-е место у переднего героя': () => {
    arena(); const h = units[1]; engage(h, 4); [4, 5, 6].forEach(i => engage(units[i], 6));
    const a = foe(300, h.y); tick(STEP);
    return { ok: !a.target.bow, target: idx(a.target) };
  },
  'составы 7, 14 и 21': () => {
    const mix = () => [units.slice(7).filter(a => !a.bow).length, units.slice(7).filter(a => a.bow).length].join('+');
    const r = {};
    for (const n of [7, 14, 21]) { size = n; start(0); r[n] = mix(); if (wave) { wave.go(); r[n] += ' → ' + mix(); } }
    run = false;
    return { ok: r[7] === '5+2' && r[14] === '6+2 → 12+2' && r[21] === '17+4', r };
  },
  'нет победы до второй волны, волна выходит раньше': () => {
    size = 14; start(0); run = false; play(1); units.slice(7).forEach(a => a.hp = 0); tick(STEP); tick(STEP);
    const n = units.slice(7).filter(alive).length;
    return { ok: !end && n === 6 && !wave, n, end };
  },
  'вторая волна выходит на 12-й секунде': () => {
    size = 14; start(0); run = false; units.forEach(a => a.hp = 1e6); play(11.9); const before = units.length; play(.2);
    return { ok: before === 15 && units.length === 21, before, after: units.length };
  },
  'урон: Лис и Мара 15, Эйнар 13, вражеский лучник 7': () => {
    const got = [4, 5, 6].map(i => {
      arena(); const a = foe(units[i].x + 200, units[i].y, { cd: 1e9 }); a.order = pt(a.x, a.y);
      units.forEach(h => h.cd = 1e9); units[i].cd = 0; units[i].lock = a; play(1); return 1e6 - a.hp;
    });
    arena(); const h = units[4]; foe(h.x - 200, h.y, { bow: true, cd: 0 }); play(1); got.push(1e6 - h.hp);
    return { ok: got.join() === '15,13,15,7', got };
  },
  'остальные сцены идут без ошибок и без правила': () => {
    const r = [1, 2, 3, 4, 5].map(k => { start(k); run = false; play(20); draw(); return units.some(a => a.via || a.broke) || $('size').hidden === false; });
    return { ok: !r.includes(true), r };
  },
};

// Бой без приказов: исход, длительность и число прорывов.
const battle = n => {
  size = n; start(0); run = false; const broke = new Set(), stuck = new Map(); let maxStuck = 0;
  while (!end && t < 240) {
    tick(STEP);
    for (const a of units) if (a.broke && alive(a)) {
      broke.add(a); const s = inContact(a, a.target) ? 0 : (stuck.get(a) || 0) + STEP; stuck.set(a, s); maxStuck = Math.max(maxStuck, s);
    }
  }
  return { врагов: n, исход: end, секунд: Math.round(t), героев: heroTeam().filter(alive).length, осталосьВрагов: units.slice(7).filter(alive).length, прорывов: broke.size, дольшеВсегоШёлПослеПрорыва: +maxStuck.toFixed(1) };
};

(async () => {
  const browser = await chromium.launch();
  let failed = 0;
  const open = async opts => {
    const p = await browser.newPage(opts);
    p.on('pageerror', e => { failed++; console.log('ОШИБКА СТРАНИЦЫ', e.message); });
    await p.goto(url); await p.evaluate(`(${helpers})()`); return p;
  };
  const page = await open();
  for (const [name, fn] of Object.entries(tests)) {
    const r = await page.evaluate(`(${fn})()`); if (!r.ok) failed++;
    console.log(r.ok ? 'ok  ' : 'FAIL', name, r.ok ? '' : JSON.stringify(r));
  }
  for (const n of [7, 14, 21]) console.log(JSON.stringify(await page.evaluate(`(${battle})(${n})`)));
  if (shotsDir) for (const [name, viewport] of [['desktop', { width: 1280, height: 900 }], ['phone', { width: 390, height: 844 }]]) {
    const p = await open({ viewport, deviceScaleFactor: 2 });
    await p.evaluate('size=14;start(0);run=false;play(17);draw()'); await p.screenshot({ path: path.join(shotsDir, name + '.png') });
  }
  await browser.close();
  console.log(failed ? `Не прошло: ${failed}` : 'Все проверки прошли');
  process.exit(failed ? 1 : 0);
})();
