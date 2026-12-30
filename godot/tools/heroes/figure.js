const SUBS = { guard: { col: ['#5d7688', '#2f4657'] }, red: { col: ['#c2452d', '#6d1d14'] }, scout: { col: ['#8a7440', '#4c3e1c'] } };
const TAU = Math.PI * 2, lerp = (a, b, t) => a + (b - a) * t;
function ell(c, x, y, a, b, f, r = 0) { c.fillStyle = f; c.beginPath(); c.ellipse(x, y, Math.max(0, a), Math.max(0, b), r, 0, TAU); c.fill(); }
function poly(c, p, f) { c.fillStyle = f; c.beginPath(); p.forEach((q, i) => i ? c.lineTo(q[0], q[1]) : c.moveTo(q[0], q[1])); c.closePath(); c.fill(); }
function ln(c, p, s, w) { c.strokeStyle = s; c.lineWidth = w; c.lineCap = c.lineJoin = 'round'; c.beginPath(); p.forEach((q, i) => i ? c.lineTo(q[0], q[1]) : c.moveTo(q[0], q[1])); c.stroke(); }
function rect(c, x, y, w, h, f, r = 0) { c.fillStyle = f; c.beginPath(); if (c.roundRect) c.roundRect(x, y, w, h, r); else c.rect(x, y, w, h); c.fill(); }
const HAIR = ['#3a2417', '#8a4b22', '#d9b36a', '#1d1a1c', '#b8b2a6', '#6b2f1c'], SKIN = ['#efc9a0', '#d9a679', '#f3d7b8'];
/* Оружие в правой руке. sw — замах, 0..1 */
function weapon(c, h, sw) {
  const sub = h.sub, b = h.build || {};
  const steel = '#dfe5e6', wood = '#6d4a2b';
  const blade = (l, w) => { poly(c, [[-w, 0], [w, 0], [w * .7, -l], [0, -l - 5], [-w * .7, -l]], steel); poly(c, [[0, 0], [w, 0], [w * .7, -l], [0, -l - 5]], '#aebabd'); rect(c, -5, -1, 10, 2.4, '#caa24b'); rect(c, -1.3, 1, 2.6, 7, wood); };
  if (sub === 'guard') { if (b.wp === 'Копьё и щит') { ln(c, [[0, 16], [0, -36]], wood, 2.4); poly(c, [[-3.4, -35], [3.4, -35], [0, -48]], steel); } else if (b.wp === 'Молот и щит') { ln(c, [[0, 7], [0, -18]], wood, 2.8); rect(c, -8, -26, 16, 9, '#8f9ba0', 2); } else blade(23, 2.4); }
  else if (sub === 'bers') { if (b.wp === 'Секира') { ln(c, [[0, 12], [0, -30]], wood, 3); c.fillStyle = steel; c.beginPath(); c.moveTo(0, -31); c.quadraticCurveTo(17, -36, 14, -14); c.quadraticCurveTo(8, -20, 0, -18); c.fill(); } else blade(36, 3.4); }
  else if (sub === 'wind') { ln(c, [[0, 18], [0, -38]], '#8b6b41', 2.2); poly(c, [[-3, -37], [3, -37], [0, -54]], steel); ln(c, [[0, -36], [-9, -31], [-13, -34]], '#d6594a', 2.2); }
  else if (sub === 'quiet') { blade(12, 1.8); c.save(); c.translate(-12, 5); c.rotate(-.5); blade(12, 1.8); c.restore(); }
  else if (sub === 'archer' || sub === 'scout' || h.wp === 'bow') { const L = sub === 'archer' ? 27 : 18; c.strokeStyle = '#7b5229'; c.lineWidth = 2.6; c.beginPath(); c.moveTo(-3, -L); c.quadraticCurveTo(12, 0, -3, L * .8); c.stroke(); ln(c, [[-3, -L], [-3 - sw * 5, 0], [-3, L * .8]], '#efe6cf', .9); }
  else if (sub === 'priest') { ln(c, [[0, 22], [0, -34]], '#c9b88e', 2.6); ell(c, 0, -38, 6, 6, '#ffe59a'); ell(c, 0, -38, 3, 3, '#fffbe6'); }
  else if (sub === 'red') { ln(c, [[0, 22], [0, -30]], '#4a2a20', 2.8); ell(c, 0, -34, 5, 6.5, '#ff8a3d'); ell(c, 0, -33, 2.6, 4, '#ffe08a'); }
  else if (sub === 'frost') { ln(c, [[0, 22], [0, -30]], '#dfe8ee', 2.6); poly(c, [[-5, -34], [0, -44], [5, -34], [0, -27]], '#a9dcf5'); poly(c, [[0, -44], [5, -34], [0, -27]], '#5fa5d0'); }
  else if (sub === 'druid') { ln(c, [[0, 6], [0, -16]], wood, 2.6); c.fillStyle = steel; c.beginPath(); c.moveTo(0, -17); c.quadraticCurveTo(12, -20, 10, -6); c.lineTo(0, -9); c.fill(); }
  else if (sub === 'spell') { blade(22, 2.3); ell(c, 0, 5, 4, 4, 'rgba(120,200,255,.75)'); }
  else if (sub || h.wp === 'sword') blade(24, 2.4); else if (h.wp === 'club') { ln(c, [[0, 6], [0, -20]], wood, 5); }
}
function figure(c, x, y, s, h, o = {}) {
  const S = SUBS[h.sub] || { col: h.col || ['#7c6a4e', '#4a3c28'] }, [A, D] = S.col, sd = (h.id || 1) * 7919 % 97, t = o.t || 0, f = o.face || 1;
  const hair = h.old ? '#cfcabf' : HAIR[sd % 6], skin = SKIN[sd % 3], sub = h.sub, b = h.build || {};
  c.save(); c.translate(x, y); c.scale(s * f, s);
  if (o.pose !== 'lie' && !o.noShadow) ell(c, 0, 1, 16, 4, 'rgba(20,20,25,.28)');
  if (o.pose === 'lie') { const br = 1 + Math.sin(t * 1.5 + sd) * .05; ell(c, 6, 0, 34, 5, 'rgba(10,10,20,.35)'); c.fillStyle = D; c.beginPath(); c.moveTo(-14, 0); c.bezierCurveTo(-12, -17 * br, 18, -18 * br, 36, -5); c.lineTo(38, 0); c.fill(); c.fillStyle = A; c.beginPath(); c.moveTo(-14, 0); c.bezierCurveTo(-10, -14 * br, 10, -15 * br, 22, -4); c.lineTo(22, 0); c.fill(); ell(c, -20, -6, 7, 6.5, skin); ell(c, -23, -7, 6, 6.5, hair); c.restore(); return; }
  if (o.pose === 'down') { c.rotate(1.25); c.translate(-4, -4); }
  const walk = o.pose === 'walk' ? Math.sin(t * 7 + sd) : 0, bob = o.pose === 'walk' ? Math.abs(Math.cos(t * 7 + sd)) * 1.6 : Math.sin(t * 1.8 + sd) * .5, sit = o.pose === 'sit';
  if (sit) c.translate(0, 13);
  c.translate(0, -bob);
  /* плащ */
  c.fillStyle = D; c.beginPath(); c.moveTo(-7, -43); c.quadraticCurveTo(-17 - walk, -22, -14 - walk * 2, sit ? -13 : -7); c.lineTo(6, sit ? -13 : -9); c.lineTo(6, -43); c.fill();
  /* ноги */
  if (sit) { ln(c, [[-2, -17], [11, -24], [14, -14]], '#33291f', 5.5); ln(c, [[-3, -16], [13, -20], [18, -14]], '#4b3b2b', 5.5); } else { ln(c, [[-3, -18], [-4 - walk * 5, bob - 1]], '#33291f', 5.5); ln(c, [[3, -18], [4 + walk * 5, bob - 1]], '#453727', 5.5); }
  /* туловище */
  c.fillStyle = A; c.beginPath(); c.moveTo(-8, -42); c.quadraticCurveTo(-10, -28, -10, -15); c.lineTo(10, -15); c.quadraticCurveTo(10, -30, 8, -42); c.quadraticCurveTo(0, -46, -8, -42); c.fill();
  c.fillStyle = 'rgba(255,240,205,.22)'; c.beginPath(); c.moveTo(2, -44); c.quadraticCurveTo(9, -36, 9, -16); c.lineTo(5, -16); c.quadraticCurveTo(6, -34, 0, -44); c.fill();
  rect(c, -10, -26, 20, 3.4, '#3b2a1a'); rect(c, -1, -26.4, 4, 4, '#d9b65c');
  if (h.ppl === 'N') for (let i = -2; i < 3; i++) ell(c, i * 4, -42 + Math.abs(i), 4.6, 4, i % 2 ? '#8d7a63' : '#a89478');
  /* голова */
  if (sub === 'quiet' || sub === 'scout') { ell(c, -1, -52, 10, 10.5, D); }
  else if (h.g === 'f') { c.fillStyle = hair; c.beginPath(); c.moveTo(-8, -56); c.quadraticCurveTo(-14, -42, -9, -34); c.lineTo(0, -40); c.lineTo(4, -58); c.fill(); }
  if (h.ppl === 'E') poly(c, [[-3, -53], [-13, -58], [-4, -49]], skin);
  ell(c, 1, -51, 7.6, 8.2, skin);
  if (sub === 'guard') { c.fillStyle = '#9fb0bb'; c.beginPath(); c.arc(0, -53, 9, Math.PI, TAU); c.lineTo(9, -51); c.lineTo(-9, -51); c.fill(); rect(c, 3, -53, 2.4, 6, '#7f909b'); }
  else if (sub === 'quiet' || sub === 'scout') { c.fillStyle = A; c.beginPath(); c.arc(-1, -53, 9.5, Math.PI * .85, TAU * .97); c.quadraticCurveTo(0, -58, -8, -46); c.fill(); }
  else { c.fillStyle = hair; c.beginPath(); c.arc(0, -53.5, 8.4, Math.PI * .9, TAU * .99); c.quadraticCurveTo(1, -57, -7, -49); c.fill(); if (sub === 'pala') { ln(c, [[-8, -55], [8, -55]], '#f0d27a', 2); ell(c, 5, -56, 1.8, 1.8, '#fff3c4'); } }
  if (h.g === 'm' && h.ppl === 'N') { c.fillStyle = hair; c.beginPath(); c.moveTo(-3, -48); c.quadraticCurveTo(3, -34, 8, -47); c.quadraticCurveTo(4, -45, -3, -48); c.fill(); }
  ell(c, 4.6, -51.5, 1, 1.3, '#221a18');
  /* оружие */
  const sw = o.swing || 0; c.save(); c.translate(8, -33); c.rotate(-.2 + sw * 1.5 + walk * .08);
c.translate(3, 4); weapon(c, h, sw);
  c.restore();
  if (sub === 'guard' || (sub === 'pala' && b.role === 'Бастион')) { c.save(); c.translate(-9, -29); c.fillStyle = D; c.beginPath(); c.moveTo(-9, -10); c.quadraticCurveTo(0, -14, 9, -10); c.quadraticCurveTo(10, 6, 0, 14); c.quadraticCurveTo(-10, 6, -9, -10); c.fill(); c.strokeStyle = '#d3c08a'; c.lineWidth = 1.8; c.stroke(); ell(c, 0, -1, 3.4, 3.4, '#e6cf86'); c.restore(); }
  c.restore();
}
