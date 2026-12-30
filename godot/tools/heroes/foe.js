/* Враги первой главы, функция взята из HTML-демки без изменений. Нужна figure.js. Стоят лицом влево, ступни в начале координат. */
function foe(c, x, y, s, art, o = {}) {
  const t = o.t || 0, sw = o.swing || 0, down = o.dead;
  c.save(); c.globalAlpha *= down ? Math.max(0, 1 - down * 1.2) : 1;
  if (art === 'thug' || art === 'chief' || art === 'merc' || art === 'bow') {
    const P = { thug: ['#7d6a4a', '#4b3d27', 'club'], chief: ['#7c2f2a', '#3d1614', 'sword'], merc: ['#5a6470', '#2c333c', 'sword'], bow: ['#66704a', '#363d22', 'bow'] }[art];
    figure(c, x, y, s * (art === 'chief' ? 1.18 : 1), { id: (o.i || 0) + 3, g: 'm', ppl: art === 'chief' ? 'N' : 'H', col: [P[0], P[1]], wp: P[2] }, { t, face: -1, swing: sw, pose: down ? 'down' : '' }); c.restore(); return;
  }
  c.translate(x, y); c.scale(-s, s); const b = Math.sin(t * 2.4 + (o.i || 0)) * 1.2;
  if (art === 'wolf' || art === 'boar') {
    const k = art === 'boar' ? 1.75 : .95, A = art === 'boar' ? '#5b4234' : '#7d7a72', D = art === 'boar' ? '#35251d' : '#4f4d49'; c.scale(k, k); ell(c, 0, 0, 26, 4.5, 'rgba(20,20,25,.28)'); c.translate(sw * 8, 0);
    for (const [lx, q] of [[-15, 0], [-9, 1], [11, 0], [16, 1]]) ln(c, [[lx, -13], [lx + (q ? 2 : -1), -1]], q ? A : D, 4.6);
    c.fillStyle = A; c.beginPath(); c.moveTo(-22, -20); c.bezierCurveTo(-18, -33 + b, 12, -34 + b, 20, -27); c.bezierCurveTo(24, -16, 10, -9, -14, -11); c.fill();
    c.fillStyle = D; c.beginPath(); c.moveTo(-20, -23); c.bezierCurveTo(-10, -36 + b, 12, -36 + b, 20, -28); c.bezierCurveTo(6, -29, -8, -28, -20, -23); c.fill();
    ln(c, art === 'boar' ? [[-22, -21], [-27, -17]] : [[-21, -20], [-31, -13], [-34, -17]], D, art === 'boar' ? 2 : 5);
    c.fillStyle = A; c.beginPath(); c.moveTo(14, -30); c.lineTo(20, -39 + b); c.lineTo(25, -31); c.quadraticCurveTo(38, -26, 38, -20); c.quadraticCurveTo(28, -14, 17, -18); c.fill();
    ell(c, 27, -26.5, 1.3, 1.3, '#f6c94a'); if (art === 'boar') { ln(c, [[31, -18], [36, -25]], '#f3ead2', 2.6); for (let i = 0; i < 7; i++) ln(c, [[-14 + i * 5, -30 + b], [-17 + i * 5, -36 + b]], '#241812', 1.6); } else poly(c, [[30, -18], [32, -13], [34, -18]], '#f3ead2');
  } else if (art === 'stone' || art === 'shard') {
    const k = art === 'stone' ? 1.55 : .72; c.scale(k, k); ell(c, 0, 0, 24, 5, 'rgba(20,20,25,.3)'); c.translate(0, b * .6); const A = '#8a8d86', D = '#5a5f5b', L = '#b4b6a9';
    poly(c, [[-14, 0], [-12, -18], [-3, -18], [-3, 0]], D); poly(c, [[3, 0], [3, -18], [13, -18], [15, 0]], A);
    poly(c, [[-19, -22], [-15, -47], [2, -53], [18, -46], [19, -23], [6, -15], [-10, -16]], A); poly(c, [[2, -53], [18, -46], [19, -23], [8, -30]], L); poly(c, [[-19, -22], [-15, -47], [-7, -34], [-10, -16]], D);
    c.save(); c.translate(18, -42); c.rotate(-sw * 1.8); poly(c, [[-3, -3], [9, 0], [13, 24], [2, 28], [-4, 14]], A); c.restore(); poly(c, [[-18, -43], [-28, -30], [-26, -12], [-17, -14], [-14, -30]], D);
    poly(c, [[-6, -52], [-5, -65], [6, -67], [12, -55], [8, -49]], A); ell(c, 5, -58, 2.6, 1.8, '#8fe0d0'); ln(c, [[-6, -40], [2, -34], [-2, -26]], '#79c9ba', 1.6); ln(c, [[-14, -47], [0, -52]], '#6f8b4a', 3);
  } else if (art === 'bird') {
    c.scale(1.35, 1.35); ell(c, 0, 0, 20, 4, 'rgba(20,20,25,.25)'); c.translate(sw * 14, -30 + b * 3 + sw * 10); const w = Math.sin(t * 6 + (o.i || 0) * 2) * 16;
    c.fillStyle = '#4d4038'; c.beginPath(); c.moveTo(-4, -4); c.quadraticCurveTo(-26, -22 - w, -46, -6 - w); c.quadraticCurveTo(-28, -2, -6, 8); c.fill(); c.fillStyle = '#6a594c'; c.beginPath(); c.moveTo(2, -6); c.quadraticCurveTo(-8, -32 - w, -26, -34 - w); c.quadraticCurveTo(-16, -8, 2, 6); c.fill();
    ell(c, 2, 2, 15, 8.5, '#5a4a3f', -.2); ell(c, 17, -7, 5.5, 5, '#e2c9b4'); poly(c, [[21, -9], [30, -5], [21, -3]], '#d59a36'); ell(c, 18.5, -8, 1.1, 1.1, '#20160f'); ell(c, 11, -3, 6, 4.5, '#efe7d8'); ln(c, [[2, 9], [6, 17]], '#d59a36', 2.4);
  } else if (art === 'toad') {
    c.scale(.95, .95); ell(c, 0, 0, 26, 5, 'rgba(20,40,40,.35)'); c.translate(sw * 8, b - sw * 6); ell(c, 0, -17, 25, 17, '#53714f'); ell(c, 5, -12, 18, 11, '#9fae74'); for (const [a, d] of [[-14, -27], [-4, -32], [-18, -17]]) ell(c, a, d, 3.6, 3, '#6f8f5c'); ell(c, 15, -31, 6, 6, '#53714f'); ell(c, 16.5, -32, 3.4, 3.4, '#f2d25c'); ell(c, 17.6, -32, 1.2, 2.4, '#1b1b14'); ln(c, [[6, -18], [15, -15], [23, -19]], '#2f4230', 1.8); ln(c, [[-14, -8], [-20, 0], [-12, 0]], '#3f593e', 6); ln(c, [[14, -7], [18, 0], [24, 0]], '#3f593e', 5);
  } else if (art === 'root') {
    ell(c, 0, 0, 22, 4.5, 'rgba(20,20,25,.28)'); const A = '#7d6a5a', D = '#4b3d34'; for (const q of [-14, -5, 6, 14]) ln(c, [[q * .5, -18], [q, -8], [q * 1.4, 0]], D, 5); c.fillStyle = A; c.beginPath(); c.moveTo(-9, -14); c.bezierCurveTo(-16, -34, -6, -48 + b, 3, -50 + b); c.bezierCurveTo(12, -42, 13, -26, 9, -14); c.fill(); ln(c, [[8, -34], [22 + sw * 10, -38 - sw * 8], [30 + sw * 14, -28]], D, 5); ln(c, [[-8, -32], [-20, -24], [-22, -10]], D, 5); ln(c, [[-2, -48 + b], [-9, -62 + b], [-16, -64 + b]], D, 3.4); ln(c, [[2, -49 + b], [8, -62 + b]], D, 3); ell(c, 5, -38, 2, 2.6, '#d8f0c8'); ell(c, -10, -65 + b, 4, 2.6, '#cfdcd6', -.4); ell(c, 9, -64 + b, 4, 2.6, '#e3ece6', .4);
  }
  c.restore();
}
