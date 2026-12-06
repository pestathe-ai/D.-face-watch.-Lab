// D. Face Studio - motore di disegno dei quadranti.
// Costruisce un quadrante analogico da una configurazione (componenti scelti dall'utente)
// e produce: l'anteprima, i livelli PNG e il watchface.xml (Watch Face Format v1).
// Tutte le misure sono in uno spazio di 466 px (lo schermo del OnePlus Watch 3).
(function () {
  'use strict';
  const S = 466, C = S / 2, rad = d => d * Math.PI / 180;
  const FONT = 'Inter, Roboto, "Noto Sans", sans-serif';
  const SERIF = '"Noto Serif", Georgia, "Times New Roman", serif';
  // geometria di base (prima dello zoom che porta la ghiera al bordo)
  const BZ_O = 211, BZ_I = 180, DIAL_R = 179;

  // ---------- configurazione predefinita ----------
  const DEFAULT = {
    dial: { color: 'white', finish: 'guilloche' },
    bezel: { type: 'date', color: 'navy' },
    metal: 'steel',
    track: 'fine',
    indices: { style: 'baton', color: 'blued' },
    hands: { style: 'leaf', color: 'blued' },
    seconds: { style: 'moon', color: 'blued' },
    subs: { style: 'fan', color: 'blue' },
    slots: { top: 'moon', left: 'batt', right: 'day', bottom: 'steps' },
  };
  function merge(a, b) {
    const o = JSON.parse(JSON.stringify(a));
    for (const k in (b || {})) o[k] = (b[k] && typeof b[k] === 'object' && !Array.isArray(b[k])) ? merge(o[k] || {}, b[k]) : b[k];
    return o;
  }

  // ---------- palette ----------
  const DIALS = {
    white: { g: ['#ffffff', '#f2f3f6', '#dde1e8'], ink: '#0a1d45', light: true },
    silver: { g: ['#f6f7f9', '#d8dce3', '#aeb5c0'], ink: '#161c28', light: true },
    champagne: { g: ['#fbf1da', '#e6d2a2', '#c4a568'], ink: '#3a2a10', light: true },
    salmon: { g: ['#fbe0d2', '#ebb6a0', '#cc8e75'], ink: '#3d1a0f', light: true },
    blue: { g: ['#3a68c4', '#183c88', '#0a1d48'], ink: '#ffffff', light: false },
    black: { g: ['#45484e', '#1b1d21', '#060708'], ink: '#ffffff', light: false },
    green: { g: ['#3b7a5b', '#1c4a35', '#0a2418'], ink: '#ffffff', light: false },
    burgundy: { g: ['#9b3446', '#621a29', '#2e0811'], ink: '#ffffff', light: false },
  };
  const BEZELS = {
    navy: ['#2f5bb0', '#16326b', '#0a1d45'], black: ['#3c3f45', '#16181b', '#050506'],
    green: ['#2f6b4f', '#17402d', '#082015'], burgundy: ['#8a2a3a', '#5c1624', '#2e0811'],
    blue: ['#3f7ee0', '#1d4fb0', '#0d2a6a'],
  };
  const METALS = {
    steel: { bands: ['#ffffff', '#7b8595', '#eef1f5', '#545d6d', '#fdfdfe', '#68717f', '#e7eaef', '#788292'],
      lin: ['#ffffff', '#d5dae2', '#7f8999', '#f3f5f8', '#9aa3b2', '#565f6f'], dome: ['#ffffff', '#bcc3ce', '#5f6878'] },
    gold: { bands: ['#fffbe8', '#a67a25', '#f8e3a2', '#7a5615', '#fff6d6', '#9b7020', '#f3d98e', '#a07a2c'],
      lin: ['#fffbe8', '#f1d58a', '#a8802c', '#fbeab5', '#c9a04a', '#6f4f12'], dome: ['#fffbe8', '#e8c46d', '#8a6418'] },
    rose: { bands: ['#fff1ec', '#a5664f', '#f6d2c4', '#7a4232', '#fff4f0', '#97604c', '#f1c8b8', '#a56d58'],
      lin: ['#fff4f0', '#efc3b2', '#a56a54', '#f9ddd2', '#c98e78', '#6e3d2e'], dome: ['#fff4f0', '#e3a891', '#8a4e3b'] },
  };
  const ACCENTS = { red: '#c62f3a', orange: '#ff7a1a', yellow: '#f2c230', green: '#3fae6a' };

  // ---------- stato del disegno ----------
  let x = null, cfg = DEFAULT, Z = 1, INK = '#0a1d45', SHADOW_MODE = false;

  function makeCanvas(px, scale) {
    const cv = document.createElement('canvas'); cv.width = cv.height = px;
    const ctx = cv.getContext('2d'); ctx.imageSmoothingQuality = 'high';
    const k = px / S * (scale || 1);
    // le ombre del canvas non seguono la scala: le adeguo alla risoluzione
    for (const prop of ['shadowBlur', 'shadowOffsetX', 'shadowOffsetY']) {
      const d = Object.getOwnPropertyDescriptor(CanvasRenderingContext2D.prototype, prop);
      Object.defineProperty(ctx, prop, { configurable: true, set(v) { d.set.call(ctx, v * k); }, get() { return d.get.call(ctx) / k; } });
    }
    ctx.__k = k;
    return { cv, ctx };
  }

  // ---------- primitive ----------
  function disc(cx, cy, r, f) { x.beginPath(); x.arc(cx, cy, r, 0, 2 * Math.PI); x.fillStyle = f; x.fill(); }
  function ring(cx, cy, r, w, s) { x.beginPath(); x.arc(cx, cy, r, 0, 2 * Math.PI); x.lineWidth = w; x.strokeStyle = s; x.stroke(); }
  function rr(a, b, w, h, r) { x.beginPath(); x.roundRect(a, b, w, h, r); }
  function sh(blur, ox, oy, a) { x.shadowColor = `rgba(0,10,30,${a})`; x.shadowBlur = blur; x.shadowOffsetX = ox; x.shadowOffsetY = oy; }
  function nosh() { x.shadowColor = 'transparent'; x.shadowBlur = 0; x.shadowOffsetX = 0; x.shadowOffsetY = 0; }
  function rng(seed) { let s = seed; return () => (s = (s * 16807) % 2147483647) / 2147483647; }
  function metal() { return METALS[cfg.metal] || METALS.steel; }
  function metalConic(cx, cy, a0) {
    const g = x.createConicGradient(rad(a0), cx, cy), b = metal().bands;
    b.forEach((c, i) => g.addColorStop(i / b.length, c)); g.addColorStop(1, b[0]); return g;
  }
  function metalLin(x0, y0, x1, y1) {
    const g = x.createLinearGradient(x0, y0, x1, y1), l = metal().lin;
    [0, .28, .48, .62, .82, 1].forEach((p, i) => g.addColorStop(p, l[i])); return g;
  }
  function dome(cx, cy, r) {
    disc(cx, cy, r, metalLin(cx - r, cy - r, cx + r, cy + r));
    const m = metal().dome, d = x.createRadialGradient(cx - r * .35, cy - r * .35, .3, cx, cy, r * .7);
    d.addColorStop(0, m[0]); d.addColorStop(.5, m[1]); d.addColorStop(1, m[2]);
    disc(cx, cy, r * .62, d);
  }
  function goldMetal(cx, cy, r) {
    const g = x.createRadialGradient(cx - r * .38, cy - r * .42, r * .05, cx, cy, r);
    g.addColorStop(0, '#fffbe8'); g.addColorStop(.18, '#f8e3a2'); g.addColorStop(.5, '#d9ad4f'); g.addColorStop(.8, '#a67a25'); g.addColorStop(1, '#6f4f12');
    return g;
  }
  function star4(px, py, a, b) {
    x.beginPath();
    for (let k = 0; k < 8; k++) { const q = k % 2 ? b : a, an = k * Math.PI / 4 - Math.PI / 2; x.lineTo(px + q * Math.cos(an), py + q * Math.sin(an)); }
    x.closePath();
  }
  // riempimento "materiale" per lancette e indici: azzurrato, metallo, nero, luminescente
  function material(kind, x0, y0, x1, y1, side) {
    if (kind === 'metal') return metalLin(x0, y0, x1, y1);
    const g = x.createLinearGradient(0, y0, 0, y1);
    if (kind === 'black') { [['#5a5f68', 0], ['#202328', .15], ['#0a0b0d', .6], ['#2b2e33', 1]].forEach(([c, p]) => g.addColorStop(p, c)); return g; }
    if (kind === 'lume') { g.addColorStop(0, '#ffffff'); g.addColorStop(1, '#ece9dc'); return g; }
    if (side > 0) { [['#3d6fd6', 0], ['#0f2f7a', .3], ['#1c4cb0', .62], ['#09205a', 1]].forEach(([c, p]) => g.addColorStop(p, c)); return g; }
    [['#cfe0ff', 0], ['#6f9df2', .12], ['#2a5fd0', .45], ['#5d8ce8', .7], ['#1a46a8', 1]].forEach(([c, p]) => g.addColorStop(p, c)); return g;
  }
  function materialFlat(kind) {
    return kind === 'metal' ? metal().lin[2] : kind === 'black' ? '#111214' : kind === 'lume' ? '#f4f2ea' : '#16326b';
  }

  // ---------- slot: posizioni e scale dei contatori ----------
  // posizione del centro per ogni slot, in spazio base
  function slotGeom(slot, type) {
    const fan = cfg.subs.style === 'fan' && (slot === 'left' || slot === 'right') && type !== 'date';
    if (slot === 'top') return type === 'moon' ? { kind: 'moon', cx: C, cy: C - 68 } : { kind: 'round', cx: C, cy: C - 84, r: 44 };
    if (slot === 'bottom') return { kind: 'round', cx: C, cy: C + 84, r: 46 };
    const sgn = slot === 'left' ? -1 : 1;
    if (fan) return { kind: 'fan', cx: C + sgn * 90, cy: C, r: 60, a0: slot === 'left' ? 318 : 42, a1: slot === 'left' ? 222 : 138 };
    return { kind: 'round', cx: C + sgn * 84, cy: C, r: 44 };
  }
  // scala e valore per ogni tipo di dato
  const DAYS = ['L', 'M', 'M', 'G', 'V', 'S', 'D'];
  function dataSpec(type) {
    switch (type) {
      case 'batt': return { title: 'BATTERIA', n: 10, labels: { 0: '0', 5: '50', 10: '100' }, red: 2, norm: '[BATTERY_PERCENT] / 100', prev: .78, roundSpan: 300 };
      case 'steps': return { title: 'PASSI', sub: '×1000', n: 50, labels: { 0: '0', 10: '2', 20: '4', 30: '6', 40: '8' }, norm: '([STEP_COUNT] % 10000) / 10000', prev: .624, roundSpan: 360, fanN: 10, fanLabels: { 0: '0', 5: '5', 10: '10' } };
      case 'day': return { title: 'GIORNO', n: 7, labels: Object.fromEntries(DAYS.map((d, i) => [i, d])), weekend: true, norm: '(([DAY_OF_WEEK] + 5) % 7) / 7', normFan: '(([DAY_OF_WEEK] + 5) % 7) / 6', prev: 5 / 7, prevFan: 5 / 6, roundSpan: 360 };
      case 'date': return { title: 'DATA', n: 31, labels: { 0: '1', 5: '6', 10: '11', 15: '16', 20: '21', 25: '26' }, norm: '([DAY] - 1) / 31', prev: 4 / 31, roundSpan: 360 };
      default: return null;
    }
  }
  function activeSlots() {
    const out = [];
    for (const slot of ['top', 'left', 'right', 'bottom']) {
      const t = cfg.slots[slot];
      if (!t || t === 'none') continue;
      if (t === 'moon' && slot !== 'top') continue;
      out.push({ slot, type: t, g: slotGeom(slot, t) });
    }
    return out;
  }
  function occupiedHours() {
    const occ = new Set();
    for (const s of activeSlots()) occ.add({ top: 0, right: 3, bottom: 6, left: 9 }[s.slot]);
    return occ;
  }

  // ---------- ghiera ----------
  function bezel() {
    const t = cfg.bezel.type;
    if (t === 'none') return;
    if (cfg.bezel.color === 'metal') disc(C, C, BZ_O, metalConic(C, C, -128));
    else {
      const c = BEZELS[cfg.bezel.color] || BEZELS.navy;
      const g = x.createRadialGradient(C, C - 50, 100, C, C, BZ_O);
      g.addColorStop(0, c[0]); g.addColorStop(.75, c[1]); g.addColorStop(1, c[2]);
      disc(C, C, BZ_O, g);
    }
    const gl = x.createLinearGradient(C - 210, C - 210, C + 210, C + 210);
    gl.addColorStop(0, 'rgba(255,255,255,.26)'); gl.addColorStop(.35, 'rgba(255,255,255,.02)'); gl.addColorStop(.7, 'rgba(0,0,0,.05)'); gl.addColorStop(1, 'rgba(0,0,0,.38)');
    disc(C, C, BZ_O, gl);
    const metalBezel = cfg.bezel.color === 'metal';
    const ink = metalBezel ? '#1a1f2a' : '#ffffff';
    const mid = (BZ_O + BZ_I) / 2 + 1;
    x.save(); x.translate(C, C); x.textAlign = 'center'; x.textBaseline = 'middle';
    const label = (txt, ang, size) => {
      x.save(); x.rotate(rad(ang)); x.translate(0, -mid);
      if (ang > 95 && ang < 265) x.rotate(Math.PI);
      x.font = `800 ${size}px ${FONT}`;
      x.fillStyle = metalBezel ? 'rgba(255,255,255,.6)' : 'rgba(0,6,25,.6)'; x.fillText(txt, .7, 1.1);
      const ng = x.createLinearGradient(0, -8, 0, 8);
      ng.addColorStop(0, metalBezel ? '#2a3040' : '#ffffff'); ng.addColorStop(1, metalBezel ? '#0c0f16' : '#d3dae8');
      x.fillStyle = ng; x.fillText(txt, 0, 0); x.restore();
    };
    const tick = (ang, w, h) => { x.save(); x.rotate(rad(ang)); x.fillStyle = ink; rr(-w / 2, -mid - h / 2, w, h, 1); x.fill(); x.restore(); };
    const tri = () => { x.save(); x.beginPath(); x.moveTo(0, -BZ_I - 4); x.lineTo(-10, -BZ_O + 5); x.lineTo(10, -BZ_O + 5); x.closePath(); x.fillStyle = goldMetal(0, -mid, 12); x.fill(); x.restore(); };
    if (t === 'date') {
      for (let d = 1; d <= 31; d++) { const a = (d - 1) * 360 / 31; if (d === 1 || d % 5 === 0) label(String(d), a, 15); else tick(a, 2, 10); }
    } else if (t === 'h24') {
      for (let h = 0; h < 24; h++) { const a = h * 15; if (h === 0) tri(); else if (h % 2 === 0) label(String(h).padStart(2, '0'), a, 15); else tick(a, 2, 12); }
    } else if (t === 'minutes') {
      for (let m = 0; m < 60; m++) {
        const a = m * 6;
        if (m === 0) tri(); else if (m % 10 === 0) label(String(m), a, 16);
        else if (m < 15) tick(a, m % 5 ? 1.6 : 2.6, m % 5 ? 9 : 14);
        else if (m % 5 === 0) tick(a, 2.6, 14);
      }
    }
    x.restore();
    ring(C, C, BZ_I, 2.2, metalLin(C - 180, C - 180, C + 180, C + 180));
    ring(C, C, BZ_I + 1.3, .6, 'rgba(255,255,255,.8)');
  }

  // ---------- quadrante ----------
  function dialBase() {
    const D = DIALS[cfg.dial.color] || DIALS.white;
    x.save(); x.beginPath(); x.arc(C, C, DIAL_R, 0, 2 * Math.PI); x.clip();
    const g = x.createRadialGradient(C - 30, C - 50, 20, C, C, DIAL_R);
    g.addColorStop(0, D.g[0]); g.addColorStop(.75, D.g[1]); g.addColorStop(1, D.g[2]);
    x.fillStyle = g; x.fillRect(0, 0, S, S);
    const f = cfg.dial.finish;
    if (f === 'sunray') {
      const sun = x.createConicGradient(rad(-35), C, C);
      for (let i = 0; i <= 8; i++) sun.addColorStop(i / 8, i % 2 ? 'rgba(255,255,255,.42)' : 'rgba(0,10,30,.16)');
      x.fillStyle = sun; x.fillRect(0, 0, S, S);
      x.save(); x.translate(C, C);
      for (let i = 0; i < 720; i++) { x.rotate(rad(.5)); x.fillStyle = i % 3 ? 'rgba(255,255,255,.07)' : 'rgba(0,10,30,.05)'; x.fillRect(-.25, 6, .5, DIAL_R); }
      x.restore();
    } else {
      const sheen = x.createConicGradient(rad(-40), C, C);
      for (let i = 0; i <= 6; i++) sheen.addColorStop(i / 6, i % 2 ? 'rgba(255,255,255,.4)' : 'rgba(120,130,150,.10)');
      x.fillStyle = sheen; x.fillRect(0, 0, S, S);
    }
    if (f === 'grain' || f === 'opaline' || f === 'guilloche') {
      const rn = rng(11), n = f === 'grain' ? 26000 : 14000;
      for (let i = 0; i < n; i++) { x.fillStyle = rn() > .5 ? 'rgba(255,255,255,.3)' : 'rgba(30,40,60,.06)'; x.fillRect(rn() * S, rn() * S, .8, .8); }
    }
    if (f === 'guilloche') {
      x.lineWidth = .75; x.strokeStyle = D.light ? 'rgba(70,85,120,.12)' : 'rgba(255,255,255,.09)';
      for (let k = 14; k < 138; k += 3.2) {
        x.beginPath();
        for (let t = 0; t <= 360; t += 2) { const a = rad(t), r2 = k + 1.6 * Math.sin(a * 18 + k * .12); x.lineTo(C + r2 * Math.cos(a), C + r2 * Math.sin(a)); }
        x.stroke();
      }
      ring(C, C, 140, 1.1, D.light ? 'rgba(22,50,107,.4)' : 'rgba(255,255,255,.3)');
      ring(C, C, 143.5, .7, D.light ? 'rgba(22,50,107,.25)' : 'rgba(255,255,255,.2)');
    }
    const ed = x.createRadialGradient(C, C, DIAL_R - 20, C, C, DIAL_R); ed.addColorStop(0, 'rgba(0,0,0,0)'); ed.addColorStop(1, 'rgba(10,20,40,.25)');
    x.fillStyle = ed; x.fillRect(0, 0, S, S);
    x.restore();
  }
  function track() {
    const t = cfg.track; if (t === 'none') return;
    x.save(); x.translate(C, C); x.fillStyle = INK;
    if (t === 'railway') {
      ring(0, 0, DIAL_R - 4, 1, INK); ring(0, 0, DIAL_R - 12, 1, INK);
      for (let i = 0; i < 60; i++) { x.save(); x.rotate(rad(i * 6)); if (i % 5) x.fillRect(-.6, -DIAL_R + 4, 1.2, 8); else x.fillRect(-1.4, -DIAL_R + 3, 2.8, 14); x.restore(); }
    } else {
      ring(0, 0, DIAL_R - 3, 1, INK);
      for (let i = 0; i < 300; i++) {
        x.save(); x.rotate(rad(i * 1.2));
        if (i % 25 === 0) x.fillRect(-1.5, -DIAL_R + 3, 3, 14); else if (i % 5 === 0) x.fillRect(-.9, -DIAL_R + 3, 1.8, 10); else x.fillRect(-.5, -DIAL_R + 3, 1, 6);
        x.restore();
      }
    }
    x.restore();
  }

  // ---------- indici ----------
  function indexBaton(angle, kind) {
    x.save(); x.translate(C, C); x.rotate(rad(angle));
    const w = 12, top = -DIAL_R + 21, h = 36;
    const half = (s) => { x.beginPath(); x.moveTo(0, top); x.lineTo(s * w / 2, top); x.lineTo(s * (w / 2 - 1.6), top + h); x.lineTo(0, top + h); x.closePath(); };
    const shape = () => { x.beginPath(); x.moveTo(-w / 2, top); x.lineTo(w / 2, top); x.lineTo(w / 2 - 1.6, top + h); x.lineTo(-w / 2 + 1.6, top + h); x.closePath(); };
    sh(4, 2, 3, .5); shape(); x.fillStyle = materialFlat(kind); x.fill(); nosh();
    if (kind === 'lume') {
      shape(); x.fillStyle = metalLin(-w / 2, top, w / 2, top + h); x.fill();
      x.fillStyle = material('lume', 0, top, 0, top + h); rr(-w / 2 + 2.4, top + 2.4, w - 4.8, h - 4.8, 1.5); x.fill();
    } else if (kind === 'metal') {
      half(-1); x.fillStyle = metalLin(-w / 2, top, 0, top + h); x.fill();
      half(1); x.fillStyle = metalLin(w / 2, top + h, 0, top); x.fill();
    } else {
      half(-1); x.fillStyle = material(kind, 0, top, 0, top + h, -1); x.fill();
      half(1); x.fillStyle = material(kind, 0, top, 0, top + h, 1); x.fill();
    }
    if (kind !== 'lume') { x.fillStyle = 'rgba(240,245,255,.8)'; x.fillRect(-.4, top + 1, .8, h - 2); }
    shape(); x.lineWidth = 1; x.strokeStyle = metalLin(-w / 2, top, w / 2, top + h); x.stroke();
    x.restore();
  }
  function indexDot(angle, kind) {
    const r0 = DIAL_R - 34, px = C + r0 * Math.sin(rad(angle)), py = C - r0 * Math.cos(rad(angle));
    sh(4, 2, 3, .5); disc(px, py, 8, metalLin(px - 8, py - 8, px + 8, py + 8)); nosh();
    disc(px, py, 5.8, kind === 'metal' ? metalLin(px + 6, py + 6, px - 6, py - 6) : kind === 'lume' ? '#f7f5ec' : x.createRadialGradient(px - 2, py - 2, .5, px, py, 6));
    if (kind !== 'metal' && kind !== 'lume') {
      const g = x.createRadialGradient(px - 2, py - 2, .5, px, py, 6);
      if (kind === 'black') { g.addColorStop(0, '#6a6f78'); g.addColorStop(1, '#0a0b0d'); } else { g.addColorStop(0, '#a9c6ff'); g.addColorStop(.5, '#2a5fd0'); g.addColorStop(1, '#0c2560'); }
      disc(px, py, 5.8, g);
    }
  }
  function numeral(txt, angle, serif, kind) {
    const r0 = DIAL_R - 40, px = C + r0 * Math.sin(rad(angle)), py = C - r0 * Math.cos(rad(angle));
    x.save(); x.textAlign = 'center'; x.textBaseline = 'middle';
    x.font = serif ? `600 30px ${SERIF}` : `800 32px ${FONT}`;
    sh(3, 1.5, 2.5, .45);
    x.fillStyle = kind === 'metal' ? metalLin(px, py - 16, px, py + 16) : kind === 'black' ? '#111214' : kind === 'lume' ? '#f4f2ea' : material('blued', 0, py - 16, 0, py + 16, -1);
    x.fillText(txt, px, py); nosh();
    x.lineWidth = .8; x.strokeStyle = kind === 'lume' ? metalLin(px - 15, py - 15, px + 15, py + 15) : 'rgba(255,255,255,.35)';
    x.strokeText(txt, px, py);
    x.restore();
  }
  function pilotTriangle(kind) {
    const top = -DIAL_R + 20, h = 30, w = 26;
    x.save(); x.translate(C, C);
    const tri = () => { x.beginPath(); x.moveTo(-w / 2, top); x.lineTo(w / 2, top); x.lineTo(0, top + h); x.closePath(); };
    sh(4, 2, 3, .5); tri(); x.fillStyle = materialFlat(kind === 'lume' ? 'black' : kind); x.fill(); nosh();
    tri(); x.fillStyle = kind === 'lume' ? '#f4f2ea' : kind === 'metal' ? metalLin(-w / 2, top, w / 2, top + h) : material(kind, 0, top, 0, top + h, -1); x.fill();
    tri(); x.lineWidth = 1; x.strokeStyle = metalLin(-w / 2, top, w / 2, top + h); x.stroke();
    disc(-8, top - 6 + 2, 2.6, INK); disc(8, top - 6 + 2, 2.6, INK);
    x.restore();
  }
  const ROMAN = ['XII', 'I', 'II', 'III', 'IIII', 'V', 'VI', 'VII', 'VIII', 'IX', 'X', 'XI'];
  // indici sagomati: arrow (freccia), trapezio, doppia barra, diamante
  function indexShape(angle, kind, shape) {
    x.save(); x.translate(C, C); x.rotate(rad(angle));
    const top = -DIAL_R + 21;
    const path = () => {
      x.beginPath();
      if (shape === 'arrowhead') { x.moveTo(0, top + 30); x.lineTo(-8, top); x.lineTo(8, top); }
      else if (shape === 'trapeze') { x.moveTo(-7.5, top); x.lineTo(7.5, top); x.lineTo(4, top + 34); x.lineTo(-4, top + 34); }
      else if (shape === 'diamond') { x.moveTo(0, top); x.lineTo(6, top + 16); x.lineTo(0, top + 32); x.lineTo(-6, top + 16); }
      else { x.rect(-7, top, 5, 34); x.rect(2, top, 5, 34); }
      x.closePath();
    };
    sh(4, 2, 3, .5); path(); x.fillStyle = materialFlat(kind); x.fill(); nosh();
    path(); x.fillStyle = kind === 'metal' ? metalLin(-8, top, 8, top + 34) : kind === 'lume' ? '#f4f2ea' : material(kind, 0, top, 0, top + 34, -1); x.fill();
    if (kind !== 'lume') { x.save(); path(); x.clip(); x.fillStyle = 'rgba(0,0,0,.25)'; x.fillRect(0, top, 10, 40); x.restore(); }
    path(); x.lineWidth = 1; x.strokeStyle = metalLin(-8, top, 8, top + 34); x.stroke();
    x.restore();
  }
  function indices() {
    const st = cfg.indices.style, kind = cfg.indices.color; if (st === 'none') return;
    const occ = occupiedHours();
    for (let h = 0; h < 12; h++) {
      if (occ.has(h)) continue;
      const a = h * 30;
      if (st === 'baton') indexBaton(a, kind);
      else if (st === 'dots') { if (h === 0) { indexBaton(-4, kind); indexBaton(4, kind); } else indexDot(a, kind); }
      else if (st === 'arabic') numeral(String(h === 0 ? 12 : h), a, false, kind);
      else if (st === 'roman') numeral(ROMAN[h], a, true, kind);
      else if (['arrowhead', 'trapeze', 'diamond', 'double'].includes(st)) indexShape(a, kind, st);
      else if (st === 'pilot') { if (h === 0) pilotTriangle(kind); else numeral(String(h), a, false, kind); }
    }
  }

  // ---------- contatori ----------
  function embossText(t, px, py, size, col, dark) {
    x.font = `800 ${size}px ${FONT}`;
    x.fillStyle = dark ? 'rgba(255,255,255,.55)' : 'rgba(0,6,25,.7)'; x.fillText(t, px + .6, py + 1);
    if (col) { x.fillStyle = col; x.fillText(t, px, py); return; }
    const g = x.createLinearGradient(0, py - size / 2, 0, py + size / 2);
    if (dark) { g.addColorStop(0, '#2a3346'); g.addColorStop(1, '#070b14'); } else { g.addColorStop(0, '#ffffff'); g.addColorStop(1, '#c6d2e8'); }
    x.fillStyle = g; x.fillText(t, px, py);
  }
  function subFill(cx, cy, r) {
    const col = cfg.subs.color;
    let stops, light = false;
    if (col === 'black') stops = ['#4a4d53', '#1b1d21', '#050607'];
    else if (col === 'silver') { stops = ['#ffffff', '#d3d8df', '#9aa2ae']; light = true; }
    else if (col === 'match') { const D = DIALS[cfg.dial.color] || DIALS.white; stops = D.g; light = D.light; }
    else stops = ['#3463bd', '#173a85', '#0a1d48'];
    const g = x.createRadialGradient(cx - r * .2, cy - r * .3, 2, cx, cy, r);
    g.addColorStop(0, stops[0]); g.addColorStop(.6, stops[1]); g.addColorStop(1, stops[2]);
    x.fillStyle = g; x.fill();
    const sun = x.createConicGradient(rad(-30), cx, cy);
    for (let i = 0; i <= 8; i++) sun.addColorStop(i / 8, i % 2 ? 'rgba(200,215,255,.28)' : 'rgba(0,8,30,.22)');
    x.fillStyle = sun; x.fill();
    return light;
  }
  function grooves(cx, cy, r0, r1) {
    for (let k = r0; k < r1; k += 1.8) ring(cx, cy, k, .55, (Math.round(k / 1.8)) % 2 ? 'rgba(255,255,255,.10)' : 'rgba(0,0,0,.14)');
  }
  function roundCounter(g, spec) {
    const { cx, cy, r } = g;
    sh(7, 2, 4, .45); disc(cx, cy, r + 6, metalConic(cx, cy, -130)); nosh();
    ring(cx, cy, r + 5.6, .7, 'rgba(255,255,255,.95)');
    ring(cx, cy, r + 2.2, 2.4, metalLin(cx + r, cy + r, cx - r, cy - r));
    ring(cx, cy, r + .6, .8, 'rgba(5,12,30,.8)');
    x.beginPath(); x.arc(cx, cy, r, 0, 2 * Math.PI); const light = subFill(cx, cy, r);
    grooves(cx, cy, 4, r - 13);
    const top = x.createLinearGradient(cx, cy - r, cx, cy + r);
    top.addColorStop(0, 'rgba(0,0,0,.5)'); top.addColorStop(.2, 'rgba(0,0,0,0)'); top.addColorStop(.9, 'rgba(255,255,255,0)'); top.addColorStop(1, 'rgba(255,255,255,.18)');
    disc(cx, cy, r, top);
    const ink = light ? '#0a1430' : '#ffffff';
    x.save(); x.translate(cx, cy); x.textAlign = 'center'; x.textBaseline = 'middle';
    const span = spec.roundSpan, a0 = span === 360 ? 0 : -span / 2, n = spec.n;
    const steps = span === 360 ? n : n;
    for (let i = 0; i <= steps; i++) {
      if (span === 360 && i === n) break;
      const a = a0 + span * i / n, major = spec.labels[i] != null;
      x.save(); x.rotate(rad(a)); x.fillStyle = ink;
      if (major) x.fillRect(-1.1, -r + 2, 2.2, 8); else x.fillRect(-.55, -r + 3, 1.1, 5);
      x.restore();
    }
    if (spec.red) { x.beginPath(); x.arc(0, 0, r - 5, rad(a0 - 90), rad(a0 + span * spec.red / n - 90)); x.lineWidth = 3; x.strokeStyle = '#ff4d5a'; x.stroke(); }
    const size = n === 31 ? 10 : n === 7 ? 11 : 12.5;
    for (const k in spec.labels) {
      const i = +k, a = rad(a0 + span * i / n), lab = spec.labels[k];
      const col = spec.weekend && i >= 5 ? '#ff5a66' : null;
      const lr = n === 7 ? r - 17 : r - 20;
      embossText(lab, Math.sin(a) * lr, -Math.cos(a) * lr, size, col, light);
    }
    x.letterSpacing = '1.2px';
    if (n !== 7) embossText(spec.title, 0, -11, 7.5, null, light);
    if (spec.sub) embossText(spec.sub, 0, 9, 7, light ? '#3a4560' : 'rgba(255,255,255,.8)', light);
    x.letterSpacing = '0px';
    x.restore();
  }
  function fanCounter(g, spec, type) {
    const r = g.r, a0 = g.a0, a1 = g.a1;
    const n = spec.fanN || spec.n - (type === 'day' ? 1 : 0), labels = spec.fanLabels || spec.labels;
    x.save(); x.translate(g.cx, g.cy);
    x.beginPath(); x.arc(0, 0, r, rad(Math.min(a0, a1) - 90), rad(Math.max(a0, a1) - 90)); x.lineWidth = 1.8; x.strokeStyle = INK; x.stroke();
    if (spec.red) { const af = a0 + (a1 - a0) * spec.red / n; x.beginPath(); x.arc(0, 0, r - 4.5, rad(Math.min(a0, af) - 90), rad(Math.max(a0, af) - 90)); x.lineWidth = 3.5; x.strokeStyle = '#c62f3a'; x.stroke(); }
    x.textAlign = 'center'; x.textBaseline = 'middle';
    for (let i = 0; i <= n; i++) {
      const a = a0 + (a1 - a0) * i / n, major = labels[i] != null;
      x.save(); x.rotate(rad(a)); x.fillStyle = INK; x.fillRect(major ? -1.1 : -.7, -r + 1, major ? 2.2 : 1.4, major ? 9 : 5); x.restore();
      if (major) {
        x.fillStyle = spec.weekend && i >= 5 ? '#c62f3a' : INK; x.font = `800 ${type === 'day' ? 13.5 : 12.5}px ${FONT}`;
        x.fillText(labels[i], Math.sin(rad(a)) * (r + 12), -Math.cos(rad(a)) * (r + 12));
      }
    }
    dome(0, 0, 5.5);
    x.restore();
  }
  function moonAperture(g) {
    const { cx, cy } = g, W = 58;
    x.beginPath(); x.moveTo(cx - W, cy); x.arc(cx, cy, W, Math.PI, 0);
    x.arc(cx + W / 2, cy, W / 2, 0, Math.PI, true); x.arc(cx - W / 2, cy, W / 2, 0, Math.PI, true); x.closePath();
  }
  function moonFrame(g) {
    const { cx, cy } = g, W = 58;
    x.save(); x.globalCompositeOperation = 'destination-out'; x.fillStyle = '#000'; moonAperture(g); x.fill(); x.restore();
    x.save(); moonAperture(g); x.clip();
    const ins = x.createLinearGradient(cx, cy - W, cx, cy); ins.addColorStop(0, 'rgba(0,0,0,.55)'); ins.addColorStop(.28, 'rgba(0,0,0,0)');
    x.fillStyle = ins; x.fillRect(cx - W, cy - W, 2 * W, W);
    x.restore();
    sh(4, 1, 2.5, .4); moonAperture(g); x.lineWidth = 3.6; x.strokeStyle = metalConic(cx, cy, -150); x.stroke(); nosh();
    moonAperture(g); x.lineWidth = 3.6; x.strokeStyle = metalConic(cx, cy, -150); x.stroke();
    moonAperture(g); x.lineWidth = .7; x.strokeStyle = 'rgba(255,255,255,.95)'; x.stroke();
    x.beginPath(); x.arc(cx, cy, W + 3.4, Math.PI, 0); x.lineWidth = 1.2; x.strokeStyle = goldMetal(cx, cy - W, W * 2); x.stroke();
    x.save(); x.translate(cx, cy - W - 12); x.fillStyle = goldMetal(0, 0, 6); star4(0, 0, 5.5, 1.4); x.fill(); x.restore();
  }
  function moonDisc(g) {
    const dcx = g.cx, dcy = g.cy + 8, R = 72;
    const sky = x.createRadialGradient(dcx, dcy - 30, 5, dcx, dcy, R);
    sky.addColorStop(0, '#244f9e'); sky.addColorStop(.55, '#122c66'); sky.addColorStop(1, '#071636');
    disc(dcx, dcy, R, sky);
    const rn = rng(5);
    for (let i = 0; i < 1400; i++) {
      const a = rn() * 2 * Math.PI, r = Math.sqrt(rn()) * R, px = dcx + r * Math.cos(a), py = dcy + r * Math.sin(a);
      const v = rn(); x.fillStyle = v > .85 ? `rgba(255,255,255,${.5 + rn() * .5})` : v > .5 ? `rgba(160,195,255,${.25 + rn() * .35})` : `rgba(255,225,160,${.15 + rn() * .3})`;
      x.beginPath(); x.arc(px, py, .3 + rn() * .3, 0, 2 * Math.PI); x.fill();
    }
    for (let i = 0; i < 16; i++) {
      const a = rn() * 2 * Math.PI, r = 10 + rn() * 58, px = dcx + r * Math.cos(a), py = dcy + r * Math.sin(a), s = 1.6 + rn() * 2.4;
      x.save(); x.shadowColor = 'rgba(255,230,160,.9)'; x.shadowBlur = 3; x.fillStyle = goldMetal(px, py, s); star4(px, py, s, s * .28); x.fill(); x.restore();
    }
    [-Math.PI / 2, Math.PI / 2].forEach(a => {
      const mx = dcx + 36 * Math.cos(a), my = dcy + 36 * Math.sin(a), mr = 19;
      x.save(); x.shadowColor = 'rgba(255,215,120,.55)'; x.shadowBlur = 6; disc(mx, my, mr, goldMetal(mx, my, mr)); x.restore();
      [[-6, -5, 4], [6, 3, 3.2], [-3, 8, 2.4], [8, -7, 2], [1, -1, 1.6], [-9, 3, 1.4]].forEach(([a2, b, r2]) => {
        const kx = mx + a2, ky = my + b, cg = x.createRadialGradient(kx - r2 * .3, ky - r2 * .3, 0, kx, ky, r2);
        cg.addColorStop(0, 'rgba(110,72,18,.42)'); cg.addColorStop(.65, 'rgba(120,80,20,.18)'); cg.addColorStop(.85, 'rgba(255,240,200,.28)'); cg.addColorStop(1, 'rgba(255,240,200,0)');
        disc(kx, ky, r2, cg);
      });
      x.beginPath(); x.arc(mx, my, mr - .4, 0, 2 * Math.PI); x.lineWidth = .8; x.strokeStyle = 'rgba(110,75,15,.6)'; x.stroke();
      const spec = x.createRadialGradient(mx - 7, my - 8, 0, mx - 7, my - 8, 8); spec.addColorStop(0, 'rgba(255,255,255,.75)'); spec.addColorStop(1, 'rgba(255,255,255,0)');
      disc(mx - 7, my - 8, 8, spec);
    });
  }
  function counters() {
    for (const s of activeSlots()) {
      if (s.g.kind === 'moon') continue;
      const spec = dataSpec(s.type); if (!spec) continue;
      if (s.g.kind === 'fan') fanCounter(s.g, spec, s.type); else roundCounter(s.g, spec);
    }
    for (const s of activeSlots()) if (s.g.kind === 'moon') moonFrame(s.g);
  }

  // ---------- lancette ----------
  function handPath(style, len, w) {
    x.beginPath();
    if (style === 'sword') { x.moveTo(-w * .55, 20); x.lineTo(-w * .7, -len * .78); x.lineTo(0, -len); x.lineTo(w * .7, -len * .78); x.lineTo(w * .55, 20); }
    else if (style === 'baton') { x.moveTo(-w * .45, 20); x.lineTo(-w * .45, -len + w * .45); x.arc(0, -len + w * .45, w * .45, Math.PI, 0); x.lineTo(w * .45, 20); }
    else if (style === 'dauphine') { x.moveTo(0, 22); x.lineTo(-w * .75, 0); x.lineTo(0, -len); x.lineTo(w * .75, 0); }
    else if (style === 'breguet') {
      // asta sottile, anello vuoto ("pomme") e punta
      const cy = -len * .74, R = w * 1.05, r = w * .55, t = w * .22;
      x.moveTo(-t * 1.6, 20); x.lineTo(-t, cy + R - 1); x.lineTo(t, cy + R - 1); x.lineTo(t * 1.6, 20); x.closePath();
      x.moveTo(R, cy); x.arc(0, cy, R, 0, 2 * Math.PI, false); x.moveTo(r, cy); x.arc(0, cy, r, 0, 2 * Math.PI, true);
      x.moveTo(-t * 1.4, cy - R + 1); x.lineTo(0, -len); x.lineTo(t * 1.4, cy - R + 1);
    }
    else if (style === 'syringe') {
      // asta larga che finisce in un ago sottile
      x.moveTo(-w * .42, 20); x.lineTo(-w * .42, -len * .66); x.lineTo(-w * .14, -len * .7); x.lineTo(-w * .1, -len); x.lineTo(w * .1, -len); x.lineTo(w * .14, -len * .7); x.lineTo(w * .42, -len * .66); x.lineTo(w * .42, 20);
    }
    else if (style === 'alpha') {
      // affusolata, più larga a un terzo e appuntita
      x.moveTo(-w * .2, 20); x.lineTo(-w * .62, -len * .3); x.lineTo(0, -len); x.lineTo(w * .62, -len * .3); x.lineTo(w * .2, 20);
    }
    else if (style === 'arrow') {
      // asta con punta a freccia
      const hb = -len * .8;
      x.moveTo(-w * .3, 20); x.lineTo(-w * .3, hb); x.lineTo(-w * .95, hb + w * .2); x.lineTo(0, -len); x.lineTo(w * .95, hb + w * .2); x.lineTo(w * .3, hb); x.lineTo(w * .3, 20);
    }
    else if (style === 'cathedral') {
      // spada con finestra a goccia e punta lavorata
      x.moveTo(-w * .3, 20); x.lineTo(-w * .3, -len * .45);
      x.bezierCurveTo(-w * 1.2, -len * .52, -w * 1.1, -len * .7, -w * .25, -len * .78);
      x.lineTo(0, -len); x.lineTo(w * .25, -len * .78);
      x.bezierCurveTo(w * 1.1, -len * .7, w * 1.2, -len * .52, w * .3, -len * .45);
      x.lineTo(w * .3, 20); x.closePath();
      x.moveTo(0, -len * .5); x.bezierCurveTo(w * .55, -len * .55, w * .5, -len * .66, 0, -len * .72);
      x.bezierCurveTo(-w * .5, -len * .66, -w * .55, -len * .55, 0, -len * .5);
    }
    else { x.moveTo(0, 18); x.quadraticCurveTo(-w * 1.1, -len * .25, -w * .2, -len * .92); x.lineTo(0, -len); x.lineTo(w * .2, -len * .92); x.quadraticCurveTo(w * 1.1, -len * .25, 0, 18); }
    x.closePath();
  }
  function lumePath(style, len, w) {
    x.beginPath();
    if (style === 'sword') { x.moveTo(-w * .28, -26); x.lineTo(-w * .38, -len * .76); x.lineTo(0, -len * .9); x.lineTo(w * .38, -len * .76); x.lineTo(w * .28, -26); }
    else if (style === 'baton') { x.rect(-w * .2, -len + w * 1.2, w * .4, len - w * 1.2 - 26); }
    else if (['dauphine', 'breguet', 'syringe', 'arrow', 'cathedral'].includes(style)) { return false; }
    else if (style === 'alpha') { x.moveTo(-w * .12, -30); x.lineTo(-w * .32, -len * .32); x.lineTo(0, -len * .82); x.lineTo(w * .32, -len * .32); x.lineTo(w * .12, -30); }
    else { x.moveTo(0, -30); x.quadraticCurveTo(-w * .5, -len * .35, -w * .1, -len * .8); x.lineTo(0, -len * .84); x.lineTo(w * .1, -len * .8); x.quadraticCurveTo(w * .5, -len * .35, 0, -30); }
    x.closePath(); return true;
  }
  function mainHand(len, w) {
    const style = cfg.hands.style, kind = cfg.hands.color;
    x.save(); x.translate(C, C);
    if (SHADOW_MODE) { handPath(style, len, w); x.fillStyle = '#000'; x.fill('evenodd'); x.restore(); return; }
    handPath(style, len, w); x.fillStyle = materialFlat(kind); x.fill('evenodd');
    x.save(); handPath(style, len, w); x.clip('evenodd');
    if (kind === 'metal') {
      x.fillStyle = metalLin(-w, -len, 0, 0); x.fillRect(-w, -len, w, len + 30);
      x.fillStyle = metalLin(w, 0, 0, -len); x.fillRect(0, -len, w, len + 30);
    } else {
      x.fillStyle = material(kind, 0, -len, 0, 20, -1); x.fillRect(-w, -len, w, len + 30);
      x.fillStyle = material(kind, 0, -len, 0, 20, 1); x.fillRect(0, -len, w, len + 30);
    }
    x.restore();
    handPath(style, len, w); x.lineWidth = 1; x.strokeStyle = metalLin(-w, -len, w, 0); x.stroke();
    if (kind !== 'lume' && lumePath(style, len, w)) { x.fillStyle = '#fdfdf9'; x.fill(); }
    x.restore();
  }
  function secondsHand() {
    const st = cfg.seconds.style, kind = cfg.seconds.color, len = 172;
    x.save(); x.translate(C, C);
    const col = SHADOW_MODE ? '#000' : kind === 'metal' ? metalLin(-2, 0, 2, 0) : kind === 'blued' ? '#16326b' : kind === 'black' ? '#111214' : (ACCENTS[kind] || '#c62f3a');
    x.fillStyle = col;
    x.beginPath(); x.moveTo(-1.8, st === 'plain' ? 40 : 34); x.lineTo(-.75, -len); x.lineTo(.75, -len); x.lineTo(1.8, st === 'plain' ? 40 : 34); x.closePath(); x.fill();
    if (st === 'moon') { x.beginPath(); x.arc(0, 44, 10, rad(32.5), rad(147.5), true); x.arc(0, 50.5, 8.5, rad(187.6), rad(352.4), false); x.closePath(); x.fill(); disc(0, -140, 4.6, col); }
    else if (st === 'lollipop') { disc(0, -140, 5.2, col); disc(0, 44, 7, col); }
    else { rr(-3, 26, 6, 22, 3); x.fill(); }
    if (SHADOW_MODE) { disc(0, 0, 8.5, '#000'); x.restore(); return; }
    if (st === 'moon') disc(0, -140, 2.8, '#fdfdf9');
    if (st === 'lollipop') { disc(0, -140, 3.2, '#fdfdf9'); disc(0, 44, 4, '#fdfdf9'); }
    dome(0, 0, 8.5);
    x.restore();
  }
  function smallHand(g, len) {
    x.save(); x.translate(g.cx, g.cy);
    x.shadowColor = 'rgba(0,8,30,.6)'; x.shadowBlur = 3;
    const navy = g.kind === 'fan';
    x.beginPath(); x.moveTo(-2.6, 9); x.lineTo(-1.1, -len + 5); x.lineTo(0, -len); x.lineTo(1.1, -len + 5); x.lineTo(2.6, 9); x.closePath();
    x.fillStyle = navy ? INK : metalLin(-2.6, 0, 2.6, 0); x.fill();
    if (!navy) { x.beginPath(); x.arc(0, 11, 3.6, 0, 2 * Math.PI); x.fill(); }
    nosh();
    if (!navy) { x.fillStyle = 'rgba(255,255,255,.9)'; x.fillRect(-.35, -len + 6, .7, len - 6); }
    dome(0, 0, 5.5);
    x.restore();
  }
  function dateHand() {
    x.save(); x.translate(C, C);
    x.shadowColor = 'rgba(0,12,35,.45)'; x.shadowBlur = 4;
    x.fillStyle = metalLin(-1.2, 0, 1.2, 0);
    x.fillRect(-.9, -BZ_I - 2, 1.8, BZ_I + 2);
    x.beginPath(); x.arc(0, -BZ_I - 4, 5.5, 0, 2 * Math.PI); x.arc(0, -BZ_I - 6.2, 4.4, 0, 2 * Math.PI, true); x.fill('evenodd');
    nosh(); x.restore();
  }
  function shadowOnly(fn) {
    x.save(); x.translate(-2000, 0);
    x.shadowColor = 'rgba(0,12,35,.42)'; x.shadowOffsetX = 2000; x.shadowOffsetY = 0; x.shadowBlur = 8;
    SHADOW_MODE = true; try { fn(); } finally { SHADOW_MODE = false; }
    x.restore();
  }
  function glass() {
    const R = cfg.bezel.type === 'none' ? DIAL_R : BZ_O;
    x.save(); x.beginPath(); x.arc(C, C, R, 0, 2 * Math.PI); x.clip();
    x.beginPath(); x.ellipse(C - 40, C - 120, 220, 104, rad(-28), Math.PI * 1.05, Math.PI * 1.95);
    x.ellipse(C - 40, C - 92, 208, 76, rad(-28), Math.PI * 1.95, Math.PI * 1.05, true); x.closePath();
    const rf = x.createLinearGradient(C - 200, C - 200, C + 60, C); rf.addColorStop(0, 'rgba(255,255,255,.2)'); rf.addColorStop(1, 'rgba(255,255,255,0)');
    x.fillStyle = rf; x.fill(); x.restore();
  }

  // ---------- livelli ----------
  const HOUR = { len: 106, w: 10 }, MIN = { len: 156, w: 8 };
  // ogni livello: come disegnarlo, dove ruota, con quale espressione, cosa fa a schermo sempre acceso
  function layerList() {
    const L = [];
    const moon = activeSlots().find(s => s.g.kind === 'moon');
    if (moon) L.push({ name: 'disc', draw: () => moonDisc(moon.g), pivot: [moon.g.cx, moon.g.cy + 8], moon: true });
    L.push({ name: 'bg', draw: () => { bezel(); dialBase(); track(); indices(); counters(); }, ambient: 'dim' });
    for (const s of activeSlots()) {
      if (s.g.kind === 'moon') continue;
      const spec = dataSpec(s.type); if (!spec) continue;
      const name = 's_' + s.slot;
      if (s.g.kind === 'fan') {
        const norm = s.type === 'day' ? spec.normFan : spec.norm, prev = s.type === 'day' ? spec.prevFan : spec.prev;
        L.push({ name, draw: () => smallHand(s.g, s.g.r), pivot: [s.g.cx, s.g.cy], a0: s.g.a0, span: s.g.a1 - s.g.a0, norm, prev });
      } else {
        const span = spec.roundSpan, a0 = span === 360 ? 0 : -span / 2;
        L.push({ name, draw: () => smallHand(s.g, s.g.r - 4), pivot: [s.g.cx, s.g.cy], a0, span, norm: spec.norm, prev: spec.prev });
      }
    }
    if (cfg.bezel.type === 'date') L.push({ name: 'date_h', draw: dateHand, pivot: [C, C], a0: 0, span: 360, norm: '([DAY] - 1) / 31', prev: 4 / 31 });
    return L;
  }
  const HANDS = [
    { name: 'hour', draw: () => mainHand(HOUR.len, HOUR.w) },
    { name: 'minute', draw: () => { mainHand(MIN.len, MIN.w); dome(C, C, 7.5); } },
    { name: 'second', draw: secondsHand },
    { name: 'hour_sh', draw: () => shadowOnly(() => mainHand(HOUR.len, HOUR.w)) },
    { name: 'minute_sh', draw: () => shadowOnly(() => { mainHand(MIN.len, MIN.w); disc(C, C, 7.5, '#000'); }) },
    { name: 'second_sh', draw: () => shadowOnly(secondsHand) },
  ];

  function setup(config) {
    cfg = merge(DEFAULT, config);
    Z = cfg.bezel.type === 'none' ? 232 / DIAL_R : 232 / BZ_O;
    const D = DIALS[cfg.dial.color] || DIALS.white; INK = D.ink === '#ffffff' ? '#f4f6fb' : D.ink;
  }
  // disegna un livello su un canvas di px pixel
  function renderLayer(drawFn, px) {
    const { cv, ctx } = makeCanvas(px, Z);
    x = ctx;
    x.save(); x.scale(px / S, px / S); x.translate(C, C); x.scale(Z, Z); x.translate(-C, -C);
    drawFn();
    x.restore();
    return cv;
  }
  function toScreen(p) { return [C + (p[0] - C) * Z, C + (p[1] - C) * Z]; }

  // super-campionamento: disegna in grande e riduce a metà più volte
  function renderSS(drawFn, px, ss) {
    let cv = renderLayer(drawFn, px * ss);
    while (cv.width > px) {
      const n = Math.max(px, Math.round(cv.width / 2)), c2 = document.createElement('canvas');
      c2.width = c2.height = n; const g = c2.getContext('2d'); g.imageSmoothingQuality = 'high';
      g.drawImage(cv, 0, 0, n, n); cv = c2;
    }
    return cv;
  }

  // ---------- anteprima ----------
  const PREVIEW = { h: 10, m: 9, s: 36, moon: 13 };
  function previewAngles(l) {
    if (l.moon) return (PREVIEW.moon / 28 - .5) * 360;
    if (l.span != null) return l.a0 + l.span * l.prev;
    return 0;
  }
  function renderPreview(config, target, opts) {
    setup(config);
    const px = target.width, ss = (opts && opts.ss) || 1;
    const out = target.getContext('2d'); out.clearRect(0, 0, px, px);
    out.fillStyle = '#000'; out.beginPath(); out.arc(px / 2, px / 2, px / 2, 0, 2 * Math.PI); out.fill();
    const blit = (cv, angle, pivot, dx, dy) => {
      out.save();
      const k = px / S, p = toScreen(pivot || [C, C]);
      out.translate((p[0] + (dx || 0)) * k, (p[1] + (dy || 0)) * k); out.rotate(rad(angle || 0)); out.translate(-p[0] * k, -p[1] * k);
      out.drawImage(cv, 0, 0); out.restore();
    };
    for (const l of layerList()) blit(renderSS(l.draw, px, ss), previewAngles(l), l.pivot);
    const h = (PREVIEW.h % 12) * 30 + PREVIEW.m * .5, m = PREVIEW.m * 6 + PREVIEW.s * .1, s = PREVIEW.s * 6;
    const hs = Object.fromEntries(HANDS.map(hd => [hd.name, hd]));
    blit(renderSS(hs.hour_sh.draw, px, ss), h, null, 3, 5); blit(renderSS(hs.hour.draw, px, ss), h);
    blit(renderSS(hs.minute_sh.draw, px, ss), m, null, 5, 8); blit(renderSS(hs.minute.draw, px, ss), m);
    if (cfg.seconds.style !== 'none') { blit(renderSS(hs.second_sh.draw, px, ss), s, null, 6, 11); blit(renderSS(hs.second.draw, px, ss), s); }
    blit(renderSS(glass, px, ss), 0);
  }

  // ---------- esportazione per l'orologio ----------
  function crop(cv, pivot) {
    const n = cv.width, data = cv.getContext('2d').getImageData(0, 0, n, n).data;
    let l = n, t = n, r = -1, b = -1;
    for (let yy = 0; yy < n; yy++) for (let xx = 0; xx < n; xx++) if (data[(yy * n + xx) * 4 + 3] > 2) { if (xx < l) l = xx; if (xx > r) r = xx; if (yy < t) t = yy; if (yy > b) b = yy; }
    if (r < 0) { l = t = 0; r = b = 0; }
    r += 1; b += 1;
    if (!pivot) return { x: 0, y: 0, w: n, h: n, cv };
    const px = Math.round(pivot[0]), py = Math.round(pivot[1]);
    const half = Math.max(px - l, r - px, 1); l = px - half; r = px + half;
    t = Math.min(t, py - 1); b = Math.max(b, py + 1);
    const w = r - l, h = b - t, c2 = document.createElement('canvas'); c2.width = w; c2.height = h;
    c2.getContext('2d').drawImage(cv, -l, -t);
    return { x: l, y: t, w, h, pivotX: +((px - l) / w).toFixed(4), pivotY: +((py - t) / h).toFixed(4), cv: c2 };
  }
  function geo(g, dx, dy) {
    let s = `x="${g.x + (dx || 0)}" y="${g.y + (dy || 0)}" width="${g.w}" height="${g.h}"`;
    if (g.pivotX != null) s += ` pivotX="${g.pivotX}" pivotY="${g.pivotY}"`;
    return s;
  }
  function fmt(v) { return (Math.round(v * 1000) / 1000).toString(); }
  const HIDE = '<Variant mode="AMBIENT" target="alpha" value="0"/>';
  function buildXml(parts, title) {
    const lines = [];
    lines.push('<?xml version="1.0" encoding="utf-8"?>');
    lines.push(`<!-- ${title || 'D. Face Studio'} - creato con D. Face Studio -->`);
    lines.push('<WatchFace width="466" height="466" clipShape="CIRCLE">');
    lines.push('  <Metadata key="CLOCK_TYPE" value="ANALOG"/>');
    lines.push('  <Scene backgroundColor="#ff000000">');
    for (const p of parts.layers) {
      const g = p.geo, t = p.expr ? `\n      <Transform target="angle" value="${p.expr}"/>` : '';
      const amb = p.ambient === 'dim' ? '<Variant mode="AMBIENT" target="alpha" value="55"/>' : HIDE;
      lines.push(`    <PartImage ${geo(g)} name="${p.name}">${t}\n      ${amb}\n      <Image resource="${p.name}"/>\n    </PartImage>`);
    }
    const hand = (tag, n, dx, dy, extra) => {
      const g = parts.hands[n]; if (!g) return '';
      const inner = (extra || '').trim();
      return `      <${tag} resource="${n}" ${geo(g, dx, dy)}${inner ? `>\n        ${inner}\n      </${tag}>` : '/>'}`;
    };
    const sec = parts.hands.second ? 1 : 0;
    const sw = '<Sweep frequency="15"/>';
    lines.push('    <AnalogClock x="0" y="0" width="466" height="466" pivotX="0.5" pivotY="0.5">');
    lines.push(hand('HourHand', 'hour_sh', 3, 5, HIDE));
    lines.push(hand('MinuteHand', 'minute_sh', 5, 8, HIDE));
    if (sec) lines.push(hand('SecondHand', 'second_sh', 6, 11, HIDE + '\n        ' + sw));
    lines.push('    </AnalogClock>');
    lines.push('    <AnalogClock x="0" y="0" width="466" height="466" pivotX="0.5" pivotY="0.5">');
    lines.push(hand('HourHand', 'hour'));
    lines.push(hand('MinuteHand', 'minute'));
    if (sec) lines.push(hand('SecondHand', 'second', 0, 0, HIDE + '\n        ' + sw));
    lines.push('    </AnalogClock>');
    const gl = parts.glass;
    lines.push(`    <PartImage ${geo(gl)} name="glass">\n      ${HIDE}\n      <Image resource="glass"/>\n    </PartImage>`);
    lines.push('  </Scene>');
    lines.push('</WatchFace>');
    return lines.filter(Boolean).join('\n') + '\n';
  }
  // produce tutti i file del quadrante: { xml, files: {nome: dataURL png}, slots: [...] }
  function exportFace(config, opts) {
    setup(config);
    const ss = (opts && opts.ss) || 3, files = {}, parts = { layers: [], hands: {} };
    for (const l of layerList()) {
      const cv = renderSS(l.draw, S, ss);
      const g = crop(cv, l.pivot ? toScreen(l.pivot) : null);
      files[l.name] = g.cv.toDataURL('image/png');
      let expr = null;
      if (l.moon) expr = '([MOON_PHASE_POSITION] / 28 - 0.5) * 360';
      else if (l.span != null) expr = `${fmt(l.a0)} + ${fmt(l.span)} * (${l.norm})`;
      parts.layers.push({ name: l.name, geo: g, expr, ambient: l.ambient });
    }
    for (const hd of HANDS) {
      if (hd.name.startsWith('second') && cfg.seconds.style === 'none') continue;
      const g = crop(renderSS(hd.draw, S, ss), [C, C]);
      files[hd.name] = g.cv.toDataURL('image/png');
      parts.hands[hd.name] = g;
    }
    const gl = renderSS(glass, S, ss); files.glass = gl.toDataURL('image/png'); parts.glass = { x: 0, y: 0, w: S, h: S };
    const pv = document.createElement('canvas'); pv.width = pv.height = S; renderPreview(config, pv, { ss: 2 });
    files.preview = pv.toDataURL('image/png');
    setup(config);
    return { xml: buildXml(parts, opts && opts.title), files };
  }

  window.DFace = { DEFAULT, renderPreview, exportFace, merge };
})();
