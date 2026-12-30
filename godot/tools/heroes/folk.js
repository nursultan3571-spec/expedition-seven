/* Встречные без роли в бою: люди и животные. Нужны figure.js и foe.js. Стоят лицом влево, ступни в начале координат, как враги. */
const FOLK = {
  driver: (c, s, o) => figure(c, 0, 0, s, { id: 23, g: 'm', ppl: 'H', col: ['#a8763e', '#5f4322'], wp: 'club' }, { t: o.t, face: -1, swing: o.swing }),
  horse: (c, s, o) => {
    c.scale(-s, s); const b = Math.sin(o.t * 2) * .8, A = '#8f6540', D = '#5d3f28', M = '#3a261a';
    for (const [x, back] of [[-25, 1], [15, 1], [-18, 0], [22, 0]]) { ln(c, [[x, -30], [x + (back ? 2 : -2), -15], [x, -3]], back ? D : A, back ? 5.4 : 6); ln(c, [[x, -2.4], [x + 1.5, -1.6]], M, 5); }
    ln(c, [[-31, -47], [-38, -40 + b], [-39, -22 + b]], M, 5);
    c.fillStyle = A; c.beginPath(); c.moveTo(-32, -44); c.bezierCurveTo(-32, -58, -14, -56, 2, -53); c.bezierCurveTo(14, -53, 18, -58, 26, -74 + b); c.lineTo(37, -72 + b); c.bezierCurveTo(37, -56, 32, -46, 28, -36); c.bezierCurveTo(12, -27, -18, -26, -30, -34); c.closePath(); c.fill();
    c.fillStyle = A; c.beginPath(); c.moveTo(25, -72 + b); c.lineTo(28, -84 + b); c.lineTo(33, -77 + b); c.bezierCurveTo(42, -75 + b, 48, -66 + b, 50, -61 + b); c.bezierCurveTo(49, -56 + b, 43, -56 + b, 38, -61 + b); c.bezierCurveTo(32, -62 + b, 27, -64 + b, 25, -72 + b); c.fill();
    c.fillStyle = M; c.beginPath(); c.moveTo(28, -82 + b); c.bezierCurveTo(16, -76 + b, 12, -62, 8, -52); c.lineTo(17, -54); c.bezierCurveTo(20, -64, 25, -68, 29, -76 + b); c.fill();
    ell(c, 36, -70.5 + b, 1.3, 1.5, '#1b120c'); ln(c, [[27, -66 + b], [40, -73 + b], [44, -60 + b]], '#caa24b', 1.2);
    c.fillStyle = '#a5482f'; c.beginPath(); c.moveTo(-12, -56); c.lineTo(5, -54); c.lineTo(7, -40); c.lineTo(-12, -40); c.closePath(); c.fill();
  }
};
function folk(c, x, y, s, who, o = {}) { c.save(); c.translate(x, y); FOLK[who](c, s, { t: 0, ...o }); c.restore(); }
