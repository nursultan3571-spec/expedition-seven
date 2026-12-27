/* Герой со спины: для мест, где отряд останавливается и смотрит вдаль. Размеры те же, что у figure().
   o.arms — любой подкласс с его оружием и народом (листы art/backs); без него — трое из шоукейса, как были. */
function figureBack(c, x, y, s, h, o = {}) {
  const [A, D] = SUBS[h.sub].col, sd = (h.id || 1) * 7919 % 97, ph = o.ph || 0, hair = HAIR[sd % 6], skin = SKIN[sd % 3], sub = h.sub;
  const walk = o.pose === 'walk' ? Math.sin(ph) : 0, bob = o.pose === 'walk' ? Math.abs(Math.cos(ph)) * 1.6 : Math.sin(ph) * .5, wind = Math.sin(ph + 1) * 1.6;
  c.save(); c.translate(x, y); c.scale(s, s); c.translate(0, -bob);
  ln(c, [[-3.6, -18], [-3.8, bob - 1 - Math.max(0, walk) * 3]], '#33291f', 5.6); ln(c, [[3.6, -18], [3.8, bob - 1 - Math.max(0, -walk) * 3]], '#3c3024', 5.6);
  if (o.arms) { c.save(); c.translate(sub === 'archer' || sub === 'scout' ? 12 : 14, -29); c.rotate(.07); weapon(c, h, 0); c.restore(); }
  else if (sub === 'red') { c.save(); c.translate(13, -30); ln(c, [[0, 26], [0, -34]], '#4a2a20', 2.8); ell(c, 0, -38, 5, 6.5, '#ff8a3d'); ell(c, 0, -37, 2.6, 4, '#ffe08a'); c.restore(); }
  if (!o.arms && sub === 'scout') { c.save(); c.translate(11, -30); c.strokeStyle = '#7b5229'; c.lineWidth = 2.6; c.beginPath(); c.moveTo(1, -20); c.quadraticCurveTo(13, -2, 1, 17); c.stroke(); ln(c, [[1, -20], [1, 17]], '#efe6cf', .9); c.restore(); }
  /* руки */ ln(c, [[-9, -38], [-12, -25]], D, 5); ln(c, [[9, -38], [12, -27]], A, 5); ell(c, 12, -26, 2.6, 2.6, skin);
  /* плащ во всю спину, подол шевелит ветер */
  c.fillStyle = D; c.beginPath(); c.moveTo(-8, -43); c.quadraticCurveTo(-13, -26, -13 - walk + wind * .4, -7); c.quadraticCurveTo(-6 + wind, -4, 0 + wind, -7); c.quadraticCurveTo(7 + wind, -4, 13 - walk + wind, -8); c.quadraticCurveTo(12, -26, 8, -43); c.quadraticCurveTo(0, -47, -8, -43); c.fill();
  c.fillStyle = A; c.beginPath(); c.moveTo(-8, -43); c.quadraticCurveTo(-12, -28, -12 - walk + wind * .4, -9); c.lineTo(-4 + wind * .7, -8); c.quadraticCurveTo(-4, -28, -1, -45); c.quadraticCurveTo(-5, -46, -8, -43); c.fill();
  c.fillStyle = 'rgba(255,240,205,.20)'; c.beginPath(); c.moveTo(-8, -42); c.quadraticCurveTo(-11, -28, -11.5, -12); c.lineTo(-8.5, -11); c.quadraticCurveTo(-8, -28, -5, -44); c.fill();
  ln(c, [[3, -40], [4 + wind * .6, -10]], 'rgba(20,16,20,.28)', 1.6);
  if (h.ppl === 'N') for (let i = -2; i < 3; i++) ell(c, i * 4, -42 + Math.abs(i), 4.6, 4, i % 2 ? '#8d7a63' : '#a89478');
  /* голова */
  if (h.ppl === 'E' && sub !== 'scout' && sub !== 'quiet') { poly(c, [[-5, -53], [-14, -58], [-6, -48]], skin); poly(c, [[5, -53], [14, -58], [6, -48]], skin); }
  if (sub === 'guard') { ell(c, 0, -51, 7.4, 8, skin); c.fillStyle = '#9fb0bb'; c.beginPath(); c.arc(0, -52.5, 9, Math.PI * .92, TAU * 1.04); c.lineTo(7.5, -44); c.lineTo(-7.5, -44); c.fill(); c.fillStyle = 'rgba(255,255,255,.35)'; c.beginPath(); c.ellipse(-4, -55, 2.4, 5, .5, 0, TAU); c.fill(); ln(c, [[-8, -48.5], [8, -48.5]], '#7f909b', 1.8); }
  else if (sub === 'scout' || sub === 'quiet') { c.fillStyle = D; c.beginPath(); c.moveTo(-10, -44); c.quadraticCurveTo(-12, -62, 0, -63); c.quadraticCurveTo(12, -62, 10, -44); c.quadraticCurveTo(0, -38, -10, -44); c.fill(); c.fillStyle = A; c.beginPath(); c.moveTo(-9.6, -45); c.quadraticCurveTo(-11, -61, 0, -62.4); c.quadraticCurveTo(-3, -52, -1, -42); c.quadraticCurveTo(-6, -42, -9.6, -45); c.fill(); }
  else if (o.arms && h.g === 'm') { ell(c, 0, -50, 7.4, 8, skin); c.fillStyle = hair; c.beginPath(); c.moveTo(-8.6, -51); c.quadraticCurveTo(-8.4, -62, 0, -62); c.quadraticCurveTo(8.4, -62, 8.6, -51); c.quadraticCurveTo(8, -45, 4, -43.5); c.quadraticCurveTo(0, -42.5, -4, -43.5); c.quadraticCurveTo(-8, -45, -8.6, -51); c.fill(); ln(c, [[-3, -60], [-4, -47]], 'rgba(255,220,170,.28)', 1.6); }
  else { ell(c, 0, -51, 7.6, 8.2, skin); c.fillStyle = hair; c.beginPath(); c.moveTo(-8.6, -52); c.quadraticCurveTo(-8, -62, 0, -62); c.quadraticCurveTo(8, -62, 8.6, -52); c.quadraticCurveTo(10 + wind * .5, -40, 6 + wind, -32); c.quadraticCurveTo(0 + wind, -29, -6 + wind * .6, -32); c.quadraticCurveTo(-10, -42, -8.6, -52); c.fill(); ln(c, [[-3, -60], [-4 + wind * .4, -35]], 'rgba(255,220,170,.28)', 1.6); }
  if (sub === 'pala') { ln(c, [[-8.4, -54], [8.4, -54]], '#f0d27a', 2); }
  if (sub === 'guard' || (sub === 'pala' && (h.build || {}).role === 'Бастион')) { /* щит на спине */ c.save(); c.translate(0, -28); c.fillStyle = D; c.beginPath(); c.moveTo(-9.5, -11); c.quadraticCurveTo(0, -15, 9.5, -11); c.quadraticCurveTo(10.5, 6, 0, 15); c.quadraticCurveTo(-10.5, 6, -9.5, -11); c.fill(); c.strokeStyle = '#d3c08a'; c.lineWidth = 1.9; c.stroke(); ell(c, 0, -1, 3.6, 3.6, '#e6cf86'); c.restore(); }
  if (sub === 'scout' || sub === 'archer') { /* колчан */ c.save(); c.translate(-4, -32); c.rotate(-.28); rect(c, -3.4, -9, 6.8, 21, '#6d4a2b', 2); rect(c, -3.4, -9, 6.8, 2.6, '#a9804e'); for (const q of [-2, 0, 2]) { ln(c, [[q, -9], [q * 1.3, -16]], '#d9c9a4', 1.1); poly(c, [[q * 1.3 - 1.6, -18.5], [q * 1.3 + 1.6, -18.5], [q * 1.3, -13.5]], '#c94a3a'); } c.restore(); }
  c.restore();
}
