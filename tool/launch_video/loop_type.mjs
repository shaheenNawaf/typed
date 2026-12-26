// Loop L4 "type anything" (RUNBOOK-type.md, T2): three typed lines from the real app; the last one's words lift off as chips
// and snap onto the preview. Borrows from loops.mjs (logo, #intro, chips, springs) and talk_app.mjs (a take playing, chips over words).
//
//   node tool/launch_video/loop_type.mjs                all frames -> build/launch_video/loops/L4/frames, then a silent video.mp4
//   ONLY=0,1.5,3 node tool/launch_video/loop_type.mjs   those seconds only -> build/launch_video/loops/L4/stills + sheet.jpg
//
// Also writes L4/events.json and L4/chips.jsonl (every frame, boxes after the camera transform).

import { createRequire } from 'module';
import { spawnSync } from 'child_process';
import fs from 'fs';
import path from 'path';
import { pathToFileURL } from 'url';

const require = createRequire(import.meta.url);
const { chromium } = require(process.env.APPDATA + '/npm/node_modules/playwright');

const L = 'L4';
const B = 'build/launch_video';
const LB = `${B}/loops`;
const OUT = `${LB}/${L}`;
const FPS = 30, W = 1080, H = 1920;
const SAFE = { x0: 60, x1: 1020, y0: 460, y1: 1460 };
const abs = (p) => pathToFileURL(path.resolve(p)).href;
const clamp = (x) => Math.max(0, Math.min(1, x));
const BEATS = JSON.parse(fs.readFileSync(`${B}/beats.json`, 'utf8'));
const P = BEATS['checked-off'].period;
const LEN = P * 16, N = Math.round(LEN * FPS), LOOPF = N / FPS;
const FLOAT_P = LOOPF / 3;
const beatF = (b) => Math.round(b * P * FPS);

// ---- easing
function bezier(x1, y1, x2, y2) {
  const cx = 3 * x1, bx = 3 * (x2 - x1) - cx, ax = 1 - cx - bx, cy = 3 * y1, by = 3 * (y2 - y1) - cy, ay = 1 - cy - by;
  const X = (t) => ((ax * t + bx) * t + cx) * t, Y = (t) => ((ay * t + by) * t + cy) * t;
  return (x) => {
    if (x <= 0) return 0; if (x >= 1) return 1;
    let lo = 0, hi = 1, t = x;
    for (let i = 0; i < 40; i++) { t = (lo + hi) / 2; if (X(t) < x) lo = t; else hi = t; }
    return Y(t);
  };
}
const easeOut = bezier(0.23, 1, 0.32, 1);     // fades
const easeIO = bezier(0.65, 0, 0.35, 1);      // camera and crossfades

// ---- the phone (copied from formats.mjs / docs/store-screenshots/build.py: .ph 750x1666, screen 722x1638 at 14,14,
// status bar 70, image 722x1535 at top 70; the real S23 frame png overlays it).
const SCREEN_W = 1236, SCREEN_H = 2628;
const FR = { l: -27.4, t: -28.3, w: 809.3, h: 1683 };            // the frame png's rect in .ph px
const K = 600 / FR.w;                                           // phone outer width 600
const PH_L = 540 - K * (FR.l + FR.w / 2), PH_T = 960 - K * (FR.t + FR.h / 2);
// image px (u, v of the 1236x2628 screen) -> canvas, through the same fit the screen image uses
const toCanvas = (u, v) => ({ x: PH_L + K * (14 + (u * 722) / SCREEN_W), y: PH_T + K * (84 + (v * 1535) / SCREEN_H) });
const boxToCanvas = ([x, y, w, h]) => { const a = toCanvas(x, y), b = toCanvas(x + w, y + h); return { cx: (a.x + b.x) / 2, cy: (a.y + b.y) / 2, w: b.x - a.x, h: b.y - a.y }; };
const SCR_CENTER = { x: PH_L + K * (14 + 361), y: PH_T + K * (14 + 1598 / 2) };

// ---- the takes (T1). Each cut puts the take's first character on the beat; the take then plays at 1:1.
const TAKES = [1, 2, 3].map((i) => ({ dir: `${LB}/take-type-${i}`, j: JSON.parse(fs.readFileSync(`${LB}/take-type-${i}/take.json`, 'utf8')) }));
const START = [beatF(2), beatF(4), beatF(7)];                                 // film frame of each take's first character
const LASTF = [TAKES[0].j.frames - 1, TAKES[1].j.frames - 1, 152];            // take 3: the save starts at 153
const RATE = [1, 1, 1.25];
const settleAfter = (i) => Math.ceil((TAKES[i].j.marks.settled - TAKES[i].j.marks.first_char) / RATE[i]);   // film frames from first letter to settled
const takeAt = (f) => {
  const i = f >= START[2] ? 2 : f >= START[1] ? 1 : 0;
  const { first_char: first, settled } = TAKES[i].j.marks, d = f - START[i];
  // R2.1: up to its settled frame the take plays at RATE (nearest take frame); from there on at 1x
  const n = d < settleAfter(i) ? first + Math.min(settled - first, Math.round(d * RATE[i])) : settled + d - settleAfter(i);
  return { i, n: Math.max(0, Math.min(LASTF[i], n)) };
};
const takeFrame = (dir, n) => abs(`${dir}/f${String(n).padStart(5, '0')}.jpg`);
const settledAt = (i) => (START[i] + settleAfter(i)) / FPS;
const KIND = { money: '#3CA06B', task: '#7C7CE8', date: '#181B1E', neutral: '#E8EAEC' };
const CSS = 3;
const cssBox = ([x, y, w, h]) => boxToCanvas([x * CSS, y * CSS, w * CSS, h * CSS]);

// ---- camera: one fixed focus for all three takes (R1.1). At full push, css x 206 (the sheet's middle) sits at canvas x 540 and
// the phone's outer bottom edge sits at canvas y 1400: F + CAM * (Q - F) = target. The edge is the frame png's last opaque row, 1904 of 1909.
const CAM = 2.0, FX_AT = 546;                         // 6 px right of centre: else the chips' padding lands 5 px left of the safe area
const Q = { cx: cssBox([206, 0, 0, 0]).cx, cy: PH_T + K * (FR.t + (FR.h * 1904) / 1909) };
const F = { x: (CAM * Q.cx - FX_AT) / (CAM - 1), y: (CAM * Q.cy - 1400) / (CAM - 1) };

// ---- chips: from the typed word's ink box, float above the sheet (canvas spots, FLOAT_S = on-canvas scale), snap to the preview's ink
const INK = TAKES[2].j.ink;
const FLOAT_S = 1.45;
const stageOf = ([x, y]) => [F.x + (x - F.x) / CAM, F.y + (y - F.y) / CAM];
const CHIPS = [
  { text: '\u20b1250', kind: 'money', word: '250', target: '\u20b1250', spot: [270, 732], rot: -4, snapB: 11 },
  { text: 'Call mama', kind: 'task', word: 'call mama', target: 'Call mama', spot: [540, 560], rot: 3, snapB: 10.5 },
  { text: 'tomorrow', kind: 'date', word: 'tomorrow', target: 'Sat, Dec 12', spot: [805, 732], rot: -3, snapB: 10.75 },
].map((c) => ({ ...c, at: stageOf(c.spot), from: cssBox(INK[c.word]), to: cssBox(INK[c.target]) }));
const NC = CHIPS.length;
const HOLD = 3;                                      // frames a chip rests on its word before it lifts

// ---- result badges (R1.1): takes 1 and 2. Out of the selected choice pill (css box from loop.json) when the preview settles; gone at the cut.
const BADGE_S = 1.8;
const BADGES = [
  { text: 'Money', kind: 'money', take: 0, rot: -4, pill: cssBox([76.5, 798, 71.3, 37]) },
  { text: 'Task', kind: 'task', take: 1, rot: 4, pill: cssBox([16, 798, 56.5, 37]) },
  // R2.1: the third line's payoff, after the last chip has gone; it leaves with the phone (no cut)
  { text: 'Task and money', html: `<span style="color:${KIND.task}">Task</span> and <span style="color:${KIND.money}">money</span>`,
    kind: 'neutral', take: 2, atB: 12, rot: -3, pill: cssBox([16, 779, 132.4, 37]) },
].map((b) => ({ ...b, at: stageOf([540, 700]) }));

// ---- the page
const html = `<!DOCTYPE html><html><head><meta charset="utf-8">
<link href="https://fonts.googleapis.com/css2?family=DM+Sans:opsz,wght@9..40,400;9..40,600&family=Outfit:wght@600&family=Roboto:wght@400;700&family=Material+Icons+Round&display=block" rel="stylesheet">
<style>
*{margin:0;box-sizing:border-box}
html,body{width:${W}px;height:${H}px;overflow:hidden;background:#FFFFFF;font-family:"DM Sans",Roboto,sans-serif}
.i{font-family:"Material Icons Round";font-weight:normal;font-style:normal;line-height:1;display:inline-block;white-space:nowrap;font-feature-settings:'liga'}
#intro{position:absolute;left:0;top:0;width:${W}px;height:${H}px;transform-origin:540px 960px}
#logo{position:absolute;left:0;top:0;font:600 200px/1 Outfit,sans-serif;letter-spacing:-.02em;color:#1A242E;white-space:nowrap}
#logo span{color:#CC4D3C}
#stage{position:absolute;left:0;top:0;width:${W}px;height:${H}px;transform-origin:0 0}
#pw{position:absolute;left:0;top:0;width:${W}px;height:${H}px;filter:drop-shadow(0 40px 45px rgba(26,36,46,.14))}
.phone{position:absolute;left:${PH_L}px;top:${PH_T}px;width:750px;height:1666px;border-radius:84px;background:transparent;padding:14px;transform-origin:0 0;transform:scale(${K})}
.phone::after{content:"";position:absolute;left:${FR.l}px;top:${FR.t}px;width:${FR.w}px;height:${FR.h}px;background:url(${abs('docs/store-screenshots/device/s23_frame.png')}) 0 0/100% 100% no-repeat;z-index:10;pointer-events:none}
.scr{width:722px;height:1598px;border-radius:66px;overflow:hidden;position:relative;background:#000}
.lay{position:absolute;left:0;top:0;width:722px;height:1598px;overflow:hidden}
.lay img{position:absolute;left:0;top:70px;width:722px;height:1535px}
.sb{position:absolute;left:0;right:0;top:0;height:70px;display:flex;justify-content:space-between;align-items:center;padding:8px 56px 0;font:600 26px "DM Sans",sans-serif;z-index:8}
.sb .r{display:flex;gap:10px;align-items:center}.sb .r .i{font-size:30px}
.chip{position:absolute;left:0;top:0;height:76px;padding:0 28px;border-radius:999px;background:#232629;box-shadow:0 14px 34px rgba(0,0,0,.20);
  font:600 40px/76px "DM Sans",sans-serif;white-space:nowrap;transform-origin:50% 50%;will-change:transform;opacity:0}
.chip.date{background:#E8B451}
</style></head><body>
<div id="intro"><div id="stage"><div id="pw"><div class="phone"><div class="scr">
<div class="lay"><img></div>
<div class="sb" id="sb"><span>12:40</span><span class="r"><span class="i">signal_cellular_alt</span><span class="i">battery_full</span></span></div>
</div></div></div><div id="chips"></div></div></div>
<div id="logo">typed<span>.</span></div>
<script>
const $ = (id) => document.getElementById(id);
const peso = (t) => t.replace(/₱/g, '<span style="font-family:Roboto">₱</span>');
const cv = document.createElement('canvas'); cv.width = cv.height = 1;
const cx = cv.getContext('2d', { willReadFrequently: true });
const hex = (d) => '#' + [d[0], d[1], d[2]].map((v) => v.toString(16).padStart(2, '0')).join('');
const cache = {};
// the status bar colours: the source's pixel at (6, 6), and at (6, height - 6) -- as formats.mjs does
function colours(img) {
  const k = img.dataset.src;
  if (cache[k]) return cache[k];
  const px = (y) => { cx.clearRect(0, 0, 1, 1); cx.drawImage(img, 6, y, 1, 1, 0, 0, 1, 1); return cx.getImageData(0, 0, 1, 1).data; };
  const a = px(6), b = px(img.naturalHeight - 7);
  return (cache[k] = [hex(a), hex(b), (a[0] + a[1] + a[2]) / 3 > 128 ? '#1A242E' : '#E8EAEC']);
}
async function load(img, src) { if (img.dataset.src === src) return; img.dataset.src = src; img.src = src; await img.decode(); }
window.init = (chips, kinds) => {
  const host = $('chips'); host.innerHTML = '';
  chips.forEach((c, i) => {
    const el = document.createElement('div');
    el.className = 'chip' + (c.kind === 'date' ? ' date' : ''); el.id = 'c' + i;
    el.style.color = kinds[c.kind]; el.innerHTML = peso(c.text);
    host.appendChild(el);
  });
  return chips.map((c, i) => { const e = $('c' + i); return [e.getBoundingClientRect().width, e.getBoundingClientRect().height]; });
};
// centre the logo by its ink: canvas ink box + the DOM line box (line-height 1) -> ink centre at (540, 960)
window.initLogo = async () => {
  await document.fonts.load('600 200px Outfit');
  const el = $('logo'), c2 = document.createElement('canvas').getContext('2d');
  c2.font = '600 200px Outfit'; c2.letterSpacing = '-4px';
  const m = c2.measureText('typed.');
  const base = (200 - (m.fontBoundingBoxAscent + m.fontBoundingBoxDescent)) / 2 + m.fontBoundingBoxAscent;
  const cx = (-m.actualBoundingBoxLeft + m.actualBoundingBoxRight) / 2, cy = base + (m.actualBoundingBoxDescent - m.actualBoundingBoxAscent) / 2;
  el.style.left = (540 - cx) + 'px'; el.style.top = (960 - cy) + 'px'; el.style.transformOrigin = cx + 'px ' + cy + 'px';
  return { cx, cy, w: -m.actualBoundingBoxLeft + m.actualBoundingBoxRight, h: m.actualBoundingBoxAscent + m.actualBoundingBoxDescent };
};
window.render = async (st) => {
  const lg = $('logo'); lg.style.opacity = st.logo.o; lg.style.transform = 'scale(' + st.logo.s + ')';
  const it = $('intro'); it.style.opacity = st.intro.o; it.style.transform = 'scale(' + st.intro.s + ')';
  const stage = $('stage');
  stage.style.transform = 'translate(' + st.cam.fx + 'px,' + st.cam.fy + 'px) scale(' + st.cam.s + ') translate(' + (-st.cam.fx) + 'px,' + (-st.cam.fy) + 'px)';
  const l = document.querySelector('.lay'), img = l.querySelector('img');
  await load(img, st.src);
  const [top, bot, fg] = colours(img);
  l.style.background = 'linear-gradient(transparent 0 70px,' + bot + ' 70px)';
  const sb = $('sb'); sb.style.background = top; sb.style.color = fg;
  const out = [];
  st.chips.forEach((c, i) => {
    const el = $('c' + i);
    el.style.opacity = c.o;
    el.style.transform = 'translate(' + (c.x - c.w / 2) + 'px,' + (c.y - c.h / 2) + 'px) rotate(' + c.r + 'deg) scale(' + c.s + ')';
  });
  st.chips.forEach((c, i) => { const r = $('c' + i).getBoundingClientRect(); out.push([r.left, r.top, r.width, r.height]); });
  return out;
};
</script></body></html>`;

// ---- simulation (Node; the page only draws)
const SPRING = { snap: { z: 0.8, k: 380 }, land: { z: 1, k: 380 } };   // land: the chips' snap, no overshoot
function stepSpring(st, key, target, sp) {            // st[key] = {p, v}
  const c = 2 * sp.z * Math.sqrt(sp.k), dt = 1 / 600;
  for (let n = 0; n < 20; n++) { const a = sp.k * (target - st[key].p) - c * st[key].v; st[key].v += a * dt; st[key].p += st[key].v * dt; }
}
// how far a chip is from its target, canvas px: its centre, and its text's worst edge (adds the size and tilt still to go)
function offBy(S, to, wi) {
  const centre = Math.hypot(S.x.p - to.x, S.y.p - to.y) * CAM;
  return { centre, edge: centre + (wi / 2) * CAM * (Math.abs(S.s.p - to.s) + to.s * Math.abs(S.r.p * Math.PI / 180)) };
}
function simulate(w) {
  const fl = (i, t) => 6 * Math.sin((2 * Math.PI * t) / FLOAT_P + i);
  const out = [], lifts = [], snaps = [], badges = [];
  CHIPS.forEach((c, i) => {
    const wi = w[i] - 56;                              // the chip's text width
    const to = { x: c.to.cx, y: c.to.cy, r: 0, s: c.to.w / wi };
    const spawnF = Math.ceil((settledAt(2) + i * 0.1) * FPS - 1e-9), snapF = Math.ceil(c.snapB * P * FPS - 1e-9);
    const S = { x: { p: c.from.cx, v: 0 }, y: { p: c.from.cy, v: 0 }, r: { p: 0, v: 0 }, s: { p: c.from.w / wi, v: 0 } };
    let arrF = null, floatF = null;                      // floatF: first frame of the final run within 10 px of the float spot
    const after = { centre: 0, edge: 0 };
    out.push([]);
    for (let f = 0; f < N; f++) {
      const t = f / FPS;
      let o = 1;
      if (f < spawnF) o = 0;
      else if (f < spawnF + HOLD) {}                  // sits on its typed word first, so the lift starts visibly there
      else if (f < snapF) {
        stepSpring(S, 'x', c.at[0], SPRING.snap); stepSpring(S, 'y', c.at[1] + fl(i + 1, t), SPRING.snap);
        stepSpring(S, 'r', c.rot, SPRING.snap); stepSpring(S, 's', FLOAT_S / CAM, SPRING.snap);
        if (Math.hypot(S.x.p - c.at[0], S.y.p - c.at[1] - fl(i + 1, t)) * CAM <= 10) floatF ??= f; else floatF = null;
      } else {
        for (const k of ['x', 'y', 'r', 's']) stepSpring(S, k, to[k], SPRING.land);
        const off = offBy(S, to, wi);
        if (arrF == null && off.edge <= 3) arrF = f;
        if (arrF != null) { after.centre = Math.max(after.centre, off.centre); after.edge = Math.max(after.edge, off.edge); }
        o = arrF == null ? 1 : 1 - easeOut((t - arrF / FPS) / 0.08);
      }
      out[i].push({ x: S.x.p, y: S.y.p, r: S.r.p, s: S.s.p, o: clamp(o) });
    }
    if (arrF == null) throw new Error(`chip ${i + 1} never lands`);
    lifts.push({ chip: i + 1, text: c.text, word: c.word, t: +(spawnF / FPS).toFixed(4) });
    snaps.push({ chip: i + 1, text: c.text, target: c.target, start: +(snapF / FPS).toFixed(4), land: +(arrF / FPS).toFixed(4),
      atFloatSpot: floatF == null ? null : +(floatF / FPS).toFixed(4), floatLead: floatF == null ? null : +((snapF - floatF) / FPS).toFixed(4),
      maxAfterLandPx: { centre: +after.centre.toFixed(2), textEdge: +after.edge.toFixed(2) }, gone: +(Math.ceil((arrF / FPS + 0.08) * FPS - 1e-9) / FPS).toFixed(4) });
  });
  BADGES.forEach((b, j) => {                           // w holds the chips' widths first, then the badges'
    const startF = b.atB ? beatF(b.atB) : Math.round(settledAt(b.take) * FPS), cutF = START[b.take + 1] ?? N;
    const S = { x: { p: b.pill.cx, v: 0 }, y: { p: b.pill.cy, v: 0 }, r: { p: 0, v: 0 }, s: { p: b.atB ? b.pill.w / w[NC + j] : b.pill.h / 76, v: 0 } };   // the long third badge starts as wide as its pill, to stay on screen
    out.push([]);
    for (let f = 0; f < N; f++) {
      const on = f >= startF && f < cutF;
      if (f > startF && on) {
        stepSpring(S, 'x', b.at[0], SPRING.snap); stepSpring(S, 'y', b.at[1], SPRING.snap);
        stepSpring(S, 'r', b.rot, SPRING.snap); stepSpring(S, 's', BADGE_S / CAM, SPRING.snap);
      }
      out[NC + j].push({ x: S.x.p, y: S.y.p, r: S.r.p, s: S.s.p, o: on ? easeOut(clamp((f - startF) / FPS / 0.12)) : 0 });
    }
    badges.push({ text: b.text, at: +(startF / FPS).toFixed(4) });
  });
  return { traj: out, lifts, snaps, badges };
}

// ---- camera
const uu = (t, a, d) => clamp((t - a) / d);
const camS = (t) => {
  if (t <= 13.3 * P) return 1 + (CAM - 1) * easeIO(uu(t, 1.2 * P, 1.2 * P));
  return CAM + (1 - CAM) * easeIO(uu(t, 13.3 * P, 0.9 * P));
};
// intro/outro curves (R2.1): logo at both ends, phone + chips between
const introAt = (t) => {
  const b = P;
  if (t < 13.5 * b) { const e = easeOut(uu(t, 0.7 * b, 0.8 * b)); return { o: e, s: 0.94 + 0.06 * e }; }
  const e = easeIO(uu(t, 13.5 * b, 0.7 * b)); return { o: 1 - e, s: 1 - 0.06 * e };
};
const logoPre = (t) => { const e = easeIO(uu(t, 0.5 * P, 0.5 * P)); return { o: 1 - e, s: 1 - 0.04 * e }; };
const logoAt = (() => {                                  // the end scale is a spring (SPRING.snap), stepped once per frame
  const arr = [], t0 = 13.85 * P; let sp = null;
  for (let f = 0; f < N; f++) {
    const t = f / FPS;
    if (t < t0) { arr.push(logoPre(t)); continue; }
    if (!sp) sp = { s: { p: 1.06, v: 0 } }; else stepSpring(sp, 's', 1, SPRING.snap);
    arr.push({ o: easeOut(uu(t, t0, 0.2)), s: sp.s.p });
  }
  return arr;
})();
// box of a chip after its own transform, the camera and the intro wrapper: [x, y, w, h]
function boxOf(c, w, h, S, F, si = 1) {
  const th = (c.r * Math.PI) / 180, cs = Math.abs(Math.cos(th)), sn = Math.abs(Math.sin(th));
  const hw = (w * c.s * cs + h * c.s * sn) / 2, hh = (w * c.s * sn + h * c.s * cs) / 2;
  const k = S * si;
  const cx = 540 + si * (F.x + S * (c.x - F.x) - 540), cy = 960 + si * (F.y + S * (c.y - F.y) - 960);
  return [cx - hw * k, cy - hh * k, 2 * hw * k, 2 * hh * k];
}
const excess = (b) => Math.max(0, SAFE.x0 - b[0], b[0] + b[2] - SAFE.x1, SAFE.y0 - b[1], b[1] + b[3] - SAFE.y1);

// ---- run
fs.mkdirSync(OUT, { recursive: true });
const ONLY = process.env.ONLY ? process.env.ONLY.split(',').map(Number) : null;
const browser = await chromium.launch({ args: ['--allow-file-access-from-files'] });
const page = await browser.newPage({ viewport: { width: W, height: H } });
fs.writeFileSync(`${OUT}/page.html`, html);
await page.goto(abs(`${OUT}/page.html`), { waitUntil: 'networkidle' });
await page.evaluate(() => document.fonts.ready);
const ITEMS = [...CHIPS, ...BADGES];
const initArgs = [ITEMS.map(({ text, html, kind }) => ({ text: html ?? text, kind })), KIND];
await page.evaluate(([c, k]) => window.init(c, k), initArgs);
await page.evaluate(() => document.fonts.ready);   // the Roboto peso glyph loads only once a chip uses it
await page.waitForTimeout(500);
await page.evaluate(() => window.initLogo());
await page.evaluate(() => document.fonts.ready);
const sizes = await page.evaluate(([c, k]) => window.init(c, k), initArgs);
const wh = sizes.map((s) => s[0]), hh = sizes.map((s) => s[1]);
const { traj, lifts, snaps, badges } = simulate(wh);

const stateAt = (f) => {
  const { i, n } = takeAt(f);
  return {
    cam: { s: camS(f / FPS), fx: F.x, fy: F.y }, logo: logoAt[f], intro: introAt(f / FPS),
    src: takeFrame(TAKES[i].dir, n),
    chips: ITEMS.map((_, j) => ({ ...traj[j][f], w: wh[j], h: hh[j] })),
  };
};
const boxAt = (i, f) => boxOf(traj[i][f], wh[i], hh[i], camS(f / FPS), F, introAt(f / FPS).s);

// ---- asserts and reports
const r4 = (v) => +v.toFixed(4);
const LOGO = { outStart: r4(0.5 * P), outEnd: r4(1.0 * P), phoneIn: [r4(0.7 * P), r4(1.5 * P)], phoneOut: [r4(13.5 * P), r4(14.2 * P)], inStart: r4(13.85 * P) };
if (N !== 274) throw new Error('expected 274 frames, got ' + N);
for (const f of [0, N - 1]) {   // frames 0 and 273 show only the logo
  if (introAt(f / FPS).o !== 0) throw new Error(`frame ${f}: intro opacity ${introAt(f / FPS).o}`);
  if (logoAt[f].o !== 1) throw new Error(`frame ${f}: logo opacity ${logoAt[f].o}`);
  if (Math.abs(logoAt[f].s - 1) > 0.002) throw new Error(`frame ${f}: logo scale ${logoAt[f].s}`);
}
let maxEx = 0, floatGap = 1e9;
const boxLines = [];
for (let f = 0; f < N; f++) {
  const bx = ITEMS.map((_, i) => boxAt(i, f)), r1 = bx.map((b) => b.map((v) => +v.toFixed(1)));
  boxLines.push(JSON.stringify({ f, boxes: r1.slice(0, NC), badges: r1.slice(NC) }));
  bx.forEach((b, i) => { if (traj[i][f].o > 0.01) maxEx = Math.max(maxEx, excess(b)); });
  // floating = all three up and settled, before the first snap
  if (f / FPS >= lifts[2].t + 0.3 && f / FPS < Math.min(...snaps.map((x) => x.start))) for (let i = 0; i < NC; i++) for (let j = i + 1; j < NC; j++) {
    const a = bx[i], b = bx[j];
    floatGap = Math.min(floatGap, Math.max(b[0] - a[0] - a[2], a[0] - b[0] - b[2], b[1] - a[1] - a[3], a[1] - b[1] - b[3]));
  }
}
// R3.1: what overlaps each chip from its landing frame - 2 until it has faded; for \u20b1250 nothing may
const landingOverlaps = snaps.map((sn, i) => {
  const with_ = {};
  for (let f = Math.round(sn.land * FPS) - 2; f < N && traj[i][f].o > 0.01; f++) ITEMS.forEach((c, j) => {
    if (j === i || traj[j][f].o <= 0.01) return;
    const a = boxAt(i, f), b = boxAt(j, f);
    const w = Math.min(a[0] + a[2], b[0] + b[2]) - Math.max(a[0], b[0]), h = Math.min(a[1] + a[3], b[1] + b[3]) - Math.max(a[1], b[1]);
    if (w > 0 && h > 0) (with_[c.text] ??= []).push({ f, w: +w.toFixed(1), h: +h.toFixed(1) });
  });
  return { chip: sn.text, overlaps: with_ };
});
if (Object.keys(landingOverlaps[0].overlaps).length) throw new Error('a chip overlaps \u20b1250 as it lands: ' + JSON.stringify(landingOverlaps[0].overlaps));
const lastGone = Math.max(...snaps.map((x) => x.gone));
if (lastGone > badges[2].at) throw new Error('third badge starts before the last chip has gone');
if (snaps.some((x) => x.maxAfterLandPx.textEdge > 3)) throw new Error('a chip leaves the 3 px after landing');
if (maxEx > 0) throw new Error('chips leave the safe area by ' + maxEx.toFixed(2));
if (floatGap < 24) throw new Error('floating chips closer than 24 px, gap ' + floatGap.toFixed(2));
const cuts = [START[1] / FPS, START[2] / FPS].map(r4);
const previews = [settledAt(0), settledAt(1)].map(r4);
fs.writeFileSync(`${OUT}/chips.jsonl`, boxLines.join('\n') + '\n');
fs.writeFileSync(`${OUT}/events.json`, JSON.stringify({ loop: L, length: r4(LEN), frames: N, logo: LOGO, cuts, previews, badges, lifts, snaps }, null, 1));

const dir = ONLY ? `${OUT}/stills` : `${OUT}/frames`;
fs.rmSync(dir, { recursive: true, force: true });
fs.mkdirSync(dir, { recursive: true });
const list = ONLY ? ONLY.map((s) => Math.min(N - 1, Math.round(s * FPS))) : [...Array(N).keys()];
let pageDiff = 0;
for (let k = 0; k < list.length; k++) {
  const f = list[k], st = stateAt(f);
  const r = await page.evaluate((x) => window.render(x), st);
  r.forEach((b, i) => { if (st.chips[i].o < 0.01) return; const a = boxAt(i, f); pageDiff = Math.max(pageDiff, ...b.map((v, j) => Math.abs(v - a[j]))); });
  const name = ONLY ? `t${(f / FPS).toFixed(2)}.jpg` : `${String(f).padStart(5, '0')}.jpg`;
  await page.screenshot({ path: `${dir}/${name}`, type: 'jpeg', quality: 92 });
  if (!ONLY && f % 60 === 0) process.stdout.write(`${f}/${N} `);
}
await browser.close();
if (pageDiff > 1) throw new Error('page boxes differ from analytic by ' + pageDiff.toFixed(2));

// typed text on the canvas at full push: take css px -> canvas px
const pxPerCss = cssBox([0, 0, 1, 1]).w * CAM;
console.log(JSON.stringify({ frames: N, period: P, CAM, F: { x: r4(F.x), y: r4(F.y) }, sheetTopOnCanvas: [686, 705].map((y) => r4(F.y + CAM * (cssBox([0, y, 0, 0]).cy - F.y))), textBoxSideMarginsPx: [16, 396].map((x) => r4(F.x + CAM * (cssBox([x, 0, 0, 0]).cx - F.x))), badges, pxPerCss: r4(pxPerCss), takeStartFrames: START, cuts, previews, lifts, snaps, logo: LOGO, landingOverlaps, lastChipGone: lastGone, pullBackAt: r4(13.3 * P), stillBeforePullBack: r4(13.3 * P - lastGone), take3SettledAt: r4(settledAt(2)), maxExcursion: maxEx, minFloatGapPx: +floatGap.toFixed(1), pageVsAnalyticBoxDiffPx: +pageDiff.toFixed(2), logoEndScale: logoAt[N - 1].s }, null, 1));

if (ONLY) {
  const py = `import sys\nfrom PIL import Image, ImageDraw\nd=sys.argv[1];fs=sys.argv[2:]\nW,H,C=360,640,7\nsh=Image.new('RGB',(W*min(C,len(fs)),H*((len(fs)+C-1)//C)),'white')\nfor i,f in enumerate(fs):\n    im=Image.open(f).convert('RGB').resize((W,H),Image.LANCZOS)\n    g=ImageDraw.Draw(im)\n    g.rectangle([0,140,W-1,500],outline=(255,0,0),width=1)\n    g.text((6,6),f.split('/')[-1],fill=(255,0,0))\n    sh.paste(im,((i%C)*W,(i//C)*H))\nsh.save(d+'/sheet.jpg',quality=90)\n`;
  const r = spawnSync('python', ['-c', py, dir, ...list.map((f) => `${dir}/t${(f / FPS).toFixed(2)}.jpg`)], { stdio: 'inherit' });
  if (r.status !== 0) process.exit(1);
} else {
  const enc = spawnSync('ffmpeg', ['-hide_banner', '-loglevel', 'error', '-y', '-framerate', String(FPS), '-i', `${OUT}/frames/%05d.jpg`,
    '-c:v', 'libx264', '-preset', 'slow', '-crf', '17', '-pix_fmt', 'yuv420p', '-r', String(FPS), '-an', '-movflags', '+faststart', `${OUT}/video.mp4`], { stdio: 'inherit' });
  if (enc.status !== 0) process.exit(1);
  console.log(`${OUT}/video.mp4`);
}
