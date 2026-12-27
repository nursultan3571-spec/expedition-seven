/* Перо: те же функции рисования, но вместо краски белая форма с чернильным контуром. Так линии ложатся и внутри фигурки, а ближняя форма закрывает дальнюю.
   PEN = 1 — рисуем линии, 0 — краску. Тени под ногами на листы не попадают: их кладёт игра. */
let PEN = 0; const PEN_W = 1.0;
(() => {
  const P = CanvasRenderingContext2D.prototype, fill = P.fill, stroke = P.stroke, shade = s => /rgba\(20, ?(20|40), ?(25|40)|rgba\(10, ?10, ?20/.test(s), clear = s => typeof s === 'string' && s.startsWith('rgba');
  const unit = c => { const m = c.getTransform(); return Math.sqrt(Math.abs(m.a * m.d - m.b * m.c)) / UNIT; };
  P.fill = function (...a) {
    if (shade(this.fillStyle)) return; if (!PEN) return fill.apply(this, a); if (clear(this.fillStyle)) return;
    const s = this.fillStyle, k = 1 / unit(this); this.save(); if (this.tiny) { this.fillStyle = '#000'; fill.apply(this, a); this.restore(); return; }
    this.fillStyle = '#fff'; fill.apply(this, a); this.strokeStyle = '#000'; this.lineWidth = PEN_W * k; this.lineJoin = 'round'; stroke.call(this); this.restore();
  };
  P.stroke = function (...a) {
    if (!PEN) return stroke.apply(this, a); if (clear(this.strokeStyle)) return; const k = 1 / unit(this), w = this.lineWidth; this.save(); this.strokeStyle = '#000';
    if (w < 1.3) { this.lineWidth = Math.max(w, .8 * k); stroke.apply(this, a); this.restore(); return; }
    this.lineWidth = w + (w < 2.7 ? .8 : PEN_W) * k; stroke.apply(this, a); this.strokeStyle = '#fff'; this.lineWidth = Math.max(.5, w - (w < 2.7 ? .3 : 0) * k); stroke.apply(this, a); this.restore();
  };
})();
