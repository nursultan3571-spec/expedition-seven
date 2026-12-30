/* Записывает походы HTML-демки: бот нажимает её настоящие кнопки, после каждого решения пишем состояние отряда.
   tests/demo_trips.gd повторяет те же решения в Godot и сверяет.
   node tools/demo/record_trips.js <сколько походов> <куда> [первое зерно]   (нужен playwright с Chromium) */
const { chromium } = require('playwright'), fs = require('fs'), path = require('path');
const DEMO = path.resolve(__dirname, '../../../prototypes/chapter-one/expedition-seven.html');
(async () => {
  const [, , many, out, first = '100'] = process.argv;
  const b = await chromium.launch(), p = await b.newPage({ viewport: { width: 1280, height: 760 } });
  p.on('pageerror', e => { console.log('ошибка страницы', e.message); process.exitCode = 1; });
  await p.goto('file://' + DEMO);
  const trips = [];
  for (let i = 0; i < +many; i++) trips.push(await p.evaluate(seed => {
    const E = window.E7, $ = i => document.getElementById(i), dice = E.mul(seed * 31 + 7), any = a => a[Math.floor(dice() * a.length)], steps = [];
    let chance = .5; Math.random = () => chance;
    /* осторожный бот чаще ночует и лечится, смелый лезет в бой, одиночка никого не берёт */
    const kind = seed % 4, alone = kind === 3, speed = any([1, 3, 10]);
    let logged = 0;
    const r9 = v => +v.toFixed(9);
    const snap = () => {
      const S = E.S, q = { mode: S.mode, t: r9(S.t), rng: S.rng >>> 0, coin: S.coin, food: S.food, med: S.med, eat: r9(S.eat), prep: S.prep || '', forks: S.forks, camps: S.camps, fights: S.fights,
        party: S.party.map(h => [h.name, h.sub, h.ppl, h.g, h.trait, Object.values(h.build).sort().join(','), r9(h.fat), r9(h.mood), h.wound ? h.wound.need * 10 + h.wound.sl : 0, h.talk]),
        out: [S.dead.length, S.left.length, S.met.length], done: Object.entries(S.done).map(x => x.join(':')).sort().join(' '), fl: Object.keys(S.fl).sort().join(' '), disc: S.disc.slice(), log: S.log.slice(logged).map(e => [r9(e.t), e.k, e.x]) };
      if (S.mode === 'road') q.at = [S.road.e, r9(S.road.p)]; else if (S.mode !== 'dead') q.node = S.node;
      logged = S.log.length; return q;
    };
    const put = (...c) => steps.push({ do: c, now: snap() });
    const buttons = () => [...$('card').querySelectorAll('.ops:last-child button')].filter(q => !q.disabled);
    const press = s => { const q = buttons().find(k => k.textContent.startsWith(s)); if (!q) throw 'нет кнопки ' + s + ' в «' + $('card').querySelector('h2').textContent + '»'; q.click(); };
    const has = s => buttons().some(k => k.textContent.startsWith(s));
    /* сцена или кандидат на карточке */
    const meet = S => {
      if (S.pending.rec) {
        const h = S.cands[S.pending.rec][0];
        if (!alone && S.party.length < 3 && dice() < .85) { press('Позвать в отряд'); return put('hire'); }
        if (!alone && S.party.length === 3 && dice() < .5) { const i = 1 + Math.floor(dice() * 2), q = buttons()[i - 1]; q.click(); press('Да, ' + h.name); return put('replace', i); }
        press('Отказать'); return put('decline');
      }
      const id = S.pending.id, V = E.EV[id], est = V.fight && steps.filter(q => q.est).length < 2 ? E.estimate(S.party, V.fight, S.prep) : null;
      const open = buttons().map(q => [q, V.o.findIndex(o => q.textContent.startsWith(o.l))]);
      let [q, i] = any(open); if (kind === 1 && V.fight) [q, i] = open.find(x => V.o[x[1]].fight) || [q, i];
      chance = dice(); q.click();
      if (V.o[i].fight) {
        const B = E.V.bat.B, flee = dice() < .15 ? Math.floor(dice() * 300) : -1; let n = 0; const seed9 = Math.floor(chance * 1e9);
        while (E.V.bat && !B.end) { if (n === flee) $('batm').lastChild.click(); E.update(.05); n++; }
        while (E.V.bat) E.update(.1);
        put('fight', id, i, seed9, flee); const L = steps[steps.length - 1]; L.end = [B.end, r9(B.t), B.units.map(u => [r9(u.T.d), r9(u.T.t), u.falls])]; L.report = [...$('card').querySelectorAll('.in li')].map(x => x.textContent); if (est) L.est = [est.win, est.death, est.fall, est.lv];
        if (S.mode === 'dead') return; press('Дальше'); steps[steps.length - 1].text = $('card').querySelector('.lead').textContent;
      } else { put('decide', id, i); steps[steps.length - 1].text = $('card').querySelector('.lead').textContent; steps[steps.length - 1].chips = [...$('card').querySelectorAll('.chip')].map(x => x.textContent); }
      if (S.needLeader) { press(buttons()[0].textContent); const L = [...$('card').querySelectorAll('[data-l]')], k = Math.floor(dice() * L.length); L[k].click(); return put('lead', k); }
      press(buttons()[0].textContent);
    };
    E.V.spd = speed; E.pickScreen(seed);
    for (let k = 0; k < 2; k++) { const L = [...document.querySelectorAll('#card [data-b]')]; if (L.length && dice() < .7) L[Math.floor(dice() * L.length)].click(); }
    { const L = [...document.querySelectorAll('#card [data-pick]')], k = Math.floor(dice() * L.length); L[k].click(); steps.push({ do: ['begin', k, { ...E.S.party[0].build }], now: snap() }); }
    let guard = 0;
    while (guard++ < 3000) {
      const S = E.S; if (S.mode === 'end' || S.mode === 'dead') break;
      if (S.pending) { meet(S); continue; }
      if (S.mode === 'camp') {
        if (S.camp.eve) { const k = Math.floor(dice() * 2); buttons()[k].click(); put('evening', k); press('Вернуться к огню'); continue; }
        const m = s => [...$('campm').children].find(q => q.textContent.startsWith(s)).click();
        if (dice() < .4) { m('Способности'); const k = any(['focus', 'wall', 'watch']), n = { focus: 'Наточить', wall: 'Договориться', watch: 'Назначить' }[k]; press(n); put('prep', k); press('К костру'); }
        if (S.party.some(h => h.wound) && dice() < .7) { m('Лечение'); let c = 0; while (c++ < 3) { const L = buttons().filter(q => !q.textContent.startsWith('К костру')); if (!L.length) break; const W = S.party.map((h, i) => h.wound ? i : -1).filter(i => i >= 0), free = /лечит/.test(L[0].textContent); L[0].click(); put('cure', W[0], free); } press('К костру'); }
        if (S.party.length > 1 && dice() < .7) { m('Разговоры'); const k = Math.floor(dice() * (S.party.length - 1)), nm = S.party[k + 1].name; if (has(nm)) { press(nm); put('talk', k + 1); press('Дальше'); } press('К костру'); }
        if (dice() < .92) { m('Спать'); const n = dice() < .15 ? 20 + Math.floor(dice() * 100) : -1; let q = 0; while (E.V.sleep) { if (q === n) { m('Поднять'); break; } E.update(.1); q++; } put('sleep', n); press('Дальше'); }
        m('В путь'); put('leave'); continue;
      }
      if (S.mode === 'stop') {
        const L = buttons(), sc = L.filter(q => /Короткая сцена/.test(q.textContent)), cand = L.filter(q => /идти с вами/.test(q.textContent));
        if (S.node === 'chamber') { press('Принять грамоту'); put('go'); continue; }
        if (sc.length && dice() < .85) { any(sc).click(); continue; }
        if (!alone && cand.length && S.party.length < 3 && dice() < .8) { const k = Math.floor(dice() * cand.length); cand[k].click(); press('Позвать в отряд'); put('hire_at', k); continue; }
        if (!alone && cand.length && S.party.length === 3 && dice() < .12) { const k = Math.floor(dice() * cand.length), i = 1 + Math.floor(dice() * 2); cand[k].click(); const nm = S.cands[S.node][k].name; buttons()[i - 1].click(); press('Да, ' + nm); put('replace_at', k, i); continue; }
        if (has('Лавка') && S.food < 7 && S.coin > 9 && dice() < .8) { press('Лавка'); press('Пять порций'); put('buy', 1); press('Назад'); continue; }
        if (has('Лавка') && S.med < 1 && S.coin > 9 && dice() < .5) { press('Лавка'); press('Лекарства'); put('buy', 2); press('Назад'); continue; }
        if (has('Ночлег под крышей') && S.t % 24 > 16 && dice() < .6) { press('Ночлег под крышей'); put('camp', true); continue; }
        if (has('Вернуться на развилку') && dice() < .08) { press('Вернуться на развилку'); put('back'); continue; }
        if (has('К последней развилке')) press('К последней развилке'); else press('В путь'); put('go'); continue;
      }
      if (S.mode === 'fork') {
        if (dice() < .05) { [...$('fork').querySelectorAll('.row button')].find(q => q.textContent.startsWith('Разбить')).click(); put('camp', false); continue; }
        const back = [...$('fork').querySelectorAll('.row button')].find(q => q.textContent.startsWith('Вернуться на')); if (back && dice() < .1) { back.click(); put('back'); continue; }
        const L = [...$('fork').querySelectorAll('.road')], e = any(L).dataset.r; $('fork').querySelector(`.road[data-r=${e}]`).click(); $('fork').querySelector('.row .go').click(); put('take', e); continue;
      }
      if (!$('card').hidden) { if (dice() < (kind === 1 ? .6 : .85)) { press('Разбить лагерь'); put('camp', false); } else { press('Идти дальше'); put('walk_on'); } continue; }
      let n = 0; while (E.S.mode === 'road' && $('card').hidden && !E.S.pending) { E.update(.1); n++; } put('walk', n);
    }
    return { seed, speed, steps };
  }, +first + i));
  await b.close();
  fs.writeFileSync(out, '[\n' + trips.map(t => `{"seed": ${t.seed}, "speed": ${t.speed}, "steps": [\n${t.steps.map(s => JSON.stringify(s)).join(',\n')}\n]}`).join(',\n') + '\n]\n');
  const last = trips.map(t => t.steps[t.steps.length - 1].now), n = f => last.filter(f).length;
  console.log(`походов ${trips.length}: дошли ${n(q => q.mode === 'end')}, погибли ${n(q => q.mode === 'dead')}, решений ${trips.reduce((a, t) => a + t.steps.length, 0)}, боёв ${last.reduce((a, q) => a + q.fights, 0)}, сцен ${new Set(last.flatMap(q => q.done.split(' '))).size} вариантов`);
})();
