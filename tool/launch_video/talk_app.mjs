// T1b: no person on screen. The phone plays Rhea's live take (take-voice) while chips lift off each key word (RUNBOOK-talk.md R7.2 + R8).
//
//   node tool/launch_video/talk_app.mjs                      all frames -> build/launch_video/talk/app/frames, then video.mp4
//   ONLY=1.5,3.5,tD,tL+0.3,end node tool/launch_video/talk_app.mjs   stills + sheet -> build/launch_video/talk/app/stills
// Writes talk/app/events.json.

import { createRequire } from 'module';
import { spawnSync } from 'child_process';
import fs from 'fs';
import path from 'path';
import { pathToFileURL } from 'url';

const require = createRequire(import.meta.url);
const { chromium } = require(process.env.APPDATA + '/npm/node_modules/playwright');

const B = 'build/launch_video';
const TB = `${B}/talk`;
const OUT = `${TB}/app`;
const FPS = 30, W = 1080, H = 1920;
const SAFE = { x0: 60, x1: 1020, y0: 460, y1: 1460 };
const abs = (p) => pathToFileURL(path.resolve(p)).href;
const clamp = (x) => Math.max(0, Math.min(1, x));
const BEATS = JSON.parse(fs.readFileSync(`${B}/beats.json`, 'utf8'));
const TAKE_J = JSON.parse(fs.readFileSync(`${TB}/take-voice/take.json`, 'utf8'));
const P = BEATS['checked-off'].period;
const MK = TAKE_J.marks, AP = TAKE_J.appear;
const OFF = 30;                                 // R9: the reel starts at take frame 30
const CAM = 1.32;
const LISTEN = MK.listening - OFF, SETTLED = MK.settled - OFF;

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
const easeOut = bezier(0.23, 1, 0.32, 1);
const easeIO = bezier(0.65, 0, 0.35, 1);
const uu = (t, a, d) => clamp((t - a) / d);
const lerp = (a, b, p) => a + (b - a) * p;

// ---- the phone (copied from loops.mjs)
const SCREEN_W = 1236, SCREEN_H = 2628;
const FR = { l: -27.4, t: -28.3, w: 809.3, h: 1683 };
const K = 600 / FR.w;
const PH_L = 540 - K * (FR.l + FR.w / 2), PH_T = 960 - K * (FR.t + FR.h / 2);
const toCanvas = (u, v) => ({ x: PH_L + K * (14 + (u * 722) / SCREEN_W), y: PH_T + K * (84 + (v * 1535) / SCREEN_H) });
const boxToCanvas = ([x, y, w, h]) => { const a = toCanvas(x, y), b = toCanvas(x + w, y + h); return { cx: (a.x + b.x) / 2, cy: (a.y + b.y) / 2, w: b.x - a.x, h: b.y - a.y }; };
const TAKE = `${TB}/take-voice`;
const takeFrame = (n) => abs(`${TAKE}/f${String(n).padStart(5, '0')}.jpg`);
const KIND = { money: '#3CA06B', task: '#7C7CE8', date: '#181B1E', neutral: '#E8EAEC' };
const CSS = 3;
const cssBox = ([x, y, w, h]) => boxToCanvas([x * CSS, y * CSS, w * CSS, h * CSS]);


// ---- the chips: spawn over the word's box (R8's appear frames), float at the R3 spots, snap to the settled targets
const CHIPS = [
  { text: 'Pay Meralco', kind: 'task', key: 'Pay Meralco', appear: 104, at: [300, 640], rot: -6, to: cssBox([80, 564, 87, 21]) },
  { text: 'bukas', kind: 'date', key: 'bukas', appear: AP.bukas.appear, at: [770, 600], rot: 5, to: cssBox([80, 587, 57.3, 17]) },
  { text: 'Text Mama', kind: 'task', key: 'Text Mama', appear: AP['Text Mama'].appear, at: [250, 900], rot: 4, to: cssBox([80, 632, 77.1, 21]) },
  { text: 'mamaya', kind: 'date', key: 'mamaya', appear: AP.mamaya.appear, at: [830, 870], rot: -5, to: cssBox([80, 655, 34.5, 17]) },
  { text: 'Lunch', kind: 'neutral', key: 'Lunch', appear: AP.Lunch.appear, at: [400, 1190], rot: -3, to: cssBox([80, 734, 43.6, 21]) },
  { text: '₱250', kind: 'money', key: '250', appear: AP['250'].appear, at: [800, 1270], rot: 6, to: cssBox([338, 743.5, 40, 21]), hold: true },
];
CHIPS.forEach((c) => { c.from = cssBox(AP[c.key].box); });
const NC = CHIPS.length;
const tSet = SETTLED / FPS;
const blockY = (tf) => (tf >= 209 ? 404 : tf >= 146 ? 526 : 594);   // the transcript block's top (css), from take.json transcript_block_y
const FLOAT_P = 2.4;
const fl = (i, t) => 5 * Math.sin((2 * Math.PI * t) / FLOAT_P + i);

// ---- the page
const html = `<!DOCTYPE html><html><head><meta charset="utf-8">
<link href="https://fonts.googleapis.com/css2?family=DM+Sans:opsz,wght@9..40,400;9..40,600&family=Outfit:wght@600&family=Roboto:wght@400;700&family=Material+Icons+Round&display=block" rel="stylesheet">
<style>
*{margin:0;box-sizing:border-box}
html,body{width:${W}px;height:${H}px;overflow:hidden;background:#FFFFFF;font-family:"DM Sans",Roboto,sans-serif}
.i{font-family:"Material Icons Round";font-weight:normal;font-style:normal;line-height:1;display:inline-block;white-space:nowrap;font-feature-settings:'liga'}
#intro{position:absolute;left:0;top:0;width:${W}px;height:${H}px;transform-origin:540px 960px}
#logo{position:absolute;left:0;top:0;font:600 200px/1 Outfit,sans-serif;letter-spacing:-.02em;color:#1A242E;white-space:nowrap;opacity:0}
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
<div class="sb" id="sb"><span>6:09</span><span class="r"><span class="i">signal_cellular_alt</span><span class="i">battery_full</span></span></div>
</div></div></div><div id="chips"></div></div></div>
<div id="logo">typed<span>.</span></div>
<script>
const $ = (id) => document.getElementById(id);
const peso = (t) => t.replace(/₱/g, '<span style="font-family:Roboto">₱</span>');
const cv = document.createElement('canvas'); cv.width = cv.height = 1;
const cx = cv.getContext('2d', { willReadFrequently: true });
const hex = (d) => '#' + [d[0], d[1], d[2]].map((v) => v.toString(16).padStart(2, '0')).join('');
const cache = {};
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
  $('stage').style.transform = 'translate(' + st.cam.fx + 'px,' + st.cam.fy + 'px) scale(' + st.cam.s + ') translate(' + (-st.cam.fx) + 'px,' + (-st.cam.fy) + 'px)';
  const l = document.querySelector('.lay'), img = l.querySelector('img');
  await load(img, st.src);
  const [top, bot, fg] = colours(img);
  l.style.background = 'linear-gradient(transparent 0 70px,' + bot + ' 70px)';
  const sb = $('sb'); sb.style.background = top; sb.style.color = fg;
  st.chips.forEach((c, i) => {
    const el = $('c' + i);
    el.style.opacity = c.o;
    el.style.transform = 'translate(' + (c.x - c.w / 2) + 'px,' + (c.y - c.h / 2) + 'px) rotate(' + c.r + 'deg) scale(' + c.s + ')';
  });
  return st.chips.map((c, i) => { const r = $('c' + i).getBoundingClientRect(); return [r.left, r.top, r.width, r.height]; });
};
</script></body></html>`;

// ---- simulation
const SPRING = { snap: { z: 0.8, k: 380 } };
function stepSpring(st, key, target, sp) {
  const c = 2 * sp.z * Math.sqrt(sp.k), dt = 1 / 600;
  for (let n = 0; n < 20; n++) { const a = sp.k * (target - st[key].p) - c * st[key].v; st[key].v += a * dt; st[key].p += st[key].v * dt; }
}
// the timeline's length depends on the last landing, so simulate a generous number of frames, then cut
const NSIM = 30 * 20;
function simulate(w) {
  const out = CHIPS.map(() => []), ev = [];
  CHIPS.forEach((c, i) => {
    const to = { x: c.to.cx, y: c.to.cy, r: 0, s: c.to.w / (w[i] - 56) };
    const s0 = c.from.w / (w[i] - 56);
    const spawnF = Math.ceil(((c.appear - OFF) / FPS + 0.05) * FPS - 1e-9), snapF = Math.ceil((tSet + i * 0.08) * FPS - 1e-9);
    const S = { x: { p: c.from.cx, v: 0 }, y: { p: c.from.cy, v: 0 }, r: { p: 0, v: 0 }, s: { p: s0, v: 0 } };
    let arrF = null;
    for (let f = 0; f < NSIM; f++) {
      const t = f / FPS;
      let o = 1;
      if (f < spawnF) o = 0;
      else if (f < snapF) {
        if (c.hold) { /* stays over its word until its snap */ }
        else {
          stepSpring(S, 'x', c.at[0], SPRING.snap); stepSpring(S, 'y', c.at[1] + fl(i + 1, t), SPRING.snap);
          stepSpring(S, 'r', c.rot, SPRING.snap); stepSpring(S, 's', 1, SPRING.snap);
        }
      } else {
        stepSpring(S, 'x', to.x, SPRING.snap); stepSpring(S, 'y', to.y, SPRING.snap);
        stepSpring(S, 'r', to.r, SPRING.snap); stepSpring(S, 's', to.s, SPRING.snap);
        if (arrF == null && Math.hypot(S.x.p - to.x, S.y.p - to.y) <= 2) arrF = f;
        o = arrF == null ? 1 : 1 - easeOut((t - arrF / FPS - 0.12) / 0.15);
      }
      out[i].push({ x: S.x.p, y: S.y.p, r: S.r.p, s: S.s.p, o: clamp(o) });
    }
    if (arrF == null) throw new Error(`chip ${i + 1} never lands`);
    ev.push({ chip: i + 1, text: c.text, appear: c.appear, spawn: +(spawnF / FPS).toFixed(4), snap: +(snapF / FPS).toFixed(4), land: +(arrF / FPS).toFixed(4), spawnSafeFrom: +(spawnF / FPS + 0.5).toFixed(4) });
  });
  return { traj: out, ev };
}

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
const browser = await chromium.launch({ args: ['--allow-file-access-from-files'] });
const page = await browser.newPage({ viewport: { width: W, height: H } });
fs.writeFileSync(`${OUT}/page.html`, html);
await page.goto(abs(`${OUT}/page.html`), { waitUntil: 'networkidle' });
await page.evaluate(() => document.fonts.ready);
const initArgs = [CHIPS.map(({ text, kind }) => ({ text, kind })), KIND];
await page.evaluate((a) => window.init(...a), initArgs);
await page.evaluate(() => document.fonts.ready);
await page.waitForTimeout(500);
const logoInk = await page.evaluate(() => window.initLogo());
await page.evaluate(() => document.fonts.ready);
const sizes = await page.evaluate((a) => window.init(...a), initArgs);
const wh = sizes.map((s) => s[0]), hh = sizes.map((s) => s[1]);
// camera focus: centre of the union of every appear box and every settled target (R8); no nudging at 1.32
const boxes = [...CHIPS.map((c) => c.from), ...CHIPS.map((c) => c.to)];
const U = boxes.reduce((u, c) => ({ x0: Math.min(u.x0, c.cx - c.w / 2), x1: Math.max(u.x1, c.cx + c.w / 2), y0: Math.min(u.y0, c.cy - c.h / 2), y1: Math.max(u.y1, c.cy + c.h / 2) }), { x0: 1e9, x1: -1e9, y0: 1e9, y1: -1e9 });
const F = { x: (U.x0 + U.x1) / 2, y: (U.y0 + U.y1) / 2 };
// R9 float rows, in canvas space after the camera (y 560 / 680 / 800), converted to stage coordinates
const ROWS = (process.env.ROWY ? process.env.ROWY.split(',').map(Number) : [560, 680, 800]);
const ROWSET = [[0, 1, ROWS[0]], [2, 3, ROWS[1]], [4, null, ROWS[2]]];
const GAP = 28, ROT = [-3, 3, -3, 3, -3];
const stageOf = (cx, cy) => ({ x: F.x + (cx - F.x) / CAM, y: F.y + (cy - F.y) / CAM });
const canvasW = (i) => wh[i] * CAM;
for (const [a, b, y] of ROWSET) {
  const tot = canvasW(a) + (b == null ? 0 : GAP + canvasW(b)), x0 = 540 - tot / 2;
  const pa = stageOf(x0 + canvasW(a) / 2, y); CHIPS[a].at = [pa.x, pa.y]; CHIPS[a].rot = ROT[a];
  if (b != null) { const pb = stageOf(x0 + canvasW(a) + GAP + canvasW(b) / 2, y); CHIPS[b].at = [pb.x, pb.y]; CHIPS[b].rot = ROT[b]; }
}
const { traj, ev } = simulate(wh);

const lastLand = Math.max(...ev.map((e) => e.land));
const tD = lastLand + 2 * P, tL = tD + 0.35 * P, END = tL + 2.1 * P, N = Math.round(END * FPS);
const tListen = LISTEN / FPS;
const camS = (t) => {
  if (t < tListen) return 1;
  if (t < tSet) return lerp(1, CAM, easeIO(uu(t, tListen, 0.6)));
  return lerp(CAM, 1, easeIO(uu(t, tSet, 2 * P)));
};
const introAt = (t) => { const e = easeIO(uu(t, tD, 0.7 * P)); return { o: 1 - e, s: 1 - 0.06 * e }; };
const logoAt = (() => {
  const arr = []; let sp = null;
  for (let f = 0; f < N; f++) {
    const t = f / FPS;
    if (t < tL) { arr.push({ o: 0, s: 1.06 }); continue; }
    if (!sp) sp = { s: { p: 1.06, v: 0 } }; else stepSpring(sp, 's', 1, SPRING.snap);
    arr.push({ o: easeOut(uu(t, tL, 0.2)), s: sp.s.p });
  }
  return arr;
})();

const safeChips = [0, 1, 2, 3, 4];             // chip 6 never floats (R8): exempt
const maxEx = (F) => {
  let m = 0;
  for (const i of safeChips) for (let f = Math.ceil(ev[i].spawnSafeFrom * FPS); f <= Math.floor(tD * FPS); f++) if (traj[i][f].o > 0.01) m = Math.max(m, excess(boxOf(traj[i][f], wh[i], hh[i], camS(f / FPS), F, introAt(f / FPS).s)));
  return m;
};
const exFinal = maxEx(F), nudged = false, F0 = F;
// R9: floating chips never cover the transcript block or the cards (margin 16 px), through the camera
let minGap = 1e9, gapAt = null;
{
  const f0 = Math.ceil((tListen + 0.6) * FPS), f1 = Math.floor(tSet * FPS);
  for (let f = f0; f <= f1; f++) {
    const tf = f + OFF, S = camS(f / FPS);
    const top = blockY(tf) - 40, a = boxToCanvas([20 * CSS, top * CSS, 372 * CSS, (788 - top) * CSS]);   // 40 css px above the block: the "Got it" header and the sheet edge
    const area = [a.cx - a.w / 2, a.cy - a.h / 2, a.w, a.h];
    const ar = [F.x + S * (area[0] - F.x), F.y + S * (area[1] - F.y), area[2] * S, area[3] * S];
    for (const i of safeChips) {
      if (traj[i][f].o < 0.01 || f < Math.ceil(ev[i].spawn * FPS) + 20) continue;     // floating, i.e. past the spring from the word
      const b = boxOf(traj[i][f], wh[i], hh[i], S, F, 1);
      const gap = Math.max(ar[0] - (b[0] + b[2]), b[0] - (ar[0] + ar[2]), ar[1] - (b[1] + b[3]), b[1] - (ar[1] + ar[3]));
      if (gap < minGap) { minGap = gap; gapAt = { chip: i + 1, t: +(f / FPS).toFixed(3) }; }
    }
  }
}

const stateAt = (f) => ({
  cam: { s: camS(f / FPS), fx: F.x, fy: F.y }, logo: logoAt[f], intro: introAt(f / FPS),
  src: takeFrame(Math.min(f, SETTLED) + OFF),
  chips: CHIPS.map((_, i) => ({ ...traj[i][f], w: wh[i], h: hh[i] })),
});

// ---- events + assertions
const r4 = (v) => +v.toFixed(4);
const asserts = {}, fails = [];
const assert = (name, ok, info) => { if (!ok) fails.push(name); asserts[name] = { ok, ...info }; };
assert('chips (1-5) inside safe area, spawn+0.5s .. tD', exFinal === 0, { maxExcursion: +exFinal.toFixed(2), F, chip6: 'exempt (holds over its word until its snap)' });
assert('floating chips clear of transcript + cards by >= 16 px', minGap >= 16, { minGapPx: +minGap.toFixed(1), at: gapAt, rows: ROWS });
{
  const st = stateAt(N - 1);
  assert('last frame logo alone on white', st.intro.o === 0 && st.logo.o === 1 && Math.abs(st.logo.s - 1) < 0.002 && st.chips.every((c) => c.o === 0), { introO: st.intro.o, logoO: st.logo.o, logoS: r4(st.logo.s) });
}
const events = { startTakeFrame: OFF, camScale: CAM, frames: N, fps: FPS, b: P, listening: tListen, settled: tSet, tD: r4(tD), tL: r4(tL), end: r4(END), lastLand,
  camera: { hold1: [0, tListen], pushTo132: [tListen, r4(tListen + 0.6)], hold132: [r4(tListen + 0.6), tSet], back: [tSet, r4(tSet + 2 * P)], F },
  chips: ev.map((e, i) => ({ ...e, from: { cx: +CHIPS[i].from.cx.toFixed(1), cy: +CHIPS[i].from.cy.toFixed(1), w: +CHIPS[i].from.w.toFixed(1) }, floatSpot: CHIPS[i].at, to: { cx: +CHIPS[i].to.cx.toFixed(1), cy: +CHIPS[i].to.cy.toFixed(1), w: +CHIPS[i].to.w.toFixed(1) }, startScale: +(CHIPS[i].from.w / (wh[i] - 56)).toFixed(3), landScale: +(CHIPS[i].to.w / (wh[i] - 56)).toFixed(3) })),
  asserts, logoInk };
fs.writeFileSync(`${OUT}/events.json`, JSON.stringify(events, null, 1));
if (fails.length) { console.log(JSON.stringify(events, null, 1)); throw new Error('assertions failed: ' + fails.join('; ')); }

const vars = { tD, tL, end: END - 1 / FPS, listening: tListen, settled: tSet };
const ONLY = process.env.ONLY ? process.env.ONLY.split(',').map((e) => Function(...Object.keys(vars), `return (${e})`)(...Object.values(vars))) : null;
const dir = ONLY ? `${OUT}/stills` : `${OUT}/frames`;
fs.rmSync(dir, { recursive: true, force: true });
fs.mkdirSync(dir, { recursive: true });
const list = ONLY ? ONLY.map((s) => Math.min(N - 1, Math.round(s * FPS))) : [...Array(N).keys()];
let pageDiff = 0;
for (let k = 0; k < list.length; k++) {
  const f = list[k], st = stateAt(f);
  const r = await page.evaluate((x) => window.render(x), st);
  r.forEach((b, i) => { if (st.chips[i].o < 0.01) return; const a = boxOf(traj[i][f], wh[i], hh[i], camS(f / FPS), F, introAt(f / FPS).s); const d = Math.max(...b.map((v, j) => Math.abs(v - a[j]))); if (d > pageDiff) pageDiff = d; });
  const name = ONLY ? `t${(f / FPS).toFixed(2)}.jpg` : `${String(f).padStart(5, '0')}.jpg`;
  await page.screenshot({ path: `${dir}/${name}`, type: 'jpeg', quality: 92 });
  if (!ONLY && f % 60 === 0) process.stdout.write(`${f}/${N} `);
}
await browser.close();
assert('page boxes match analytic within 1 px', pageDiff <= 1, { maxDiffPx: +pageDiff.toFixed(2) });
events.asserts = asserts;
fs.writeFileSync(`${OUT}/events.json`, JSON.stringify(events, null, 1));
console.log(JSON.stringify({ frames: N, tD: r4(tD), tL: r4(tL), end: r4(END), chips: events.chips.map((c) => [c.text, c.spawn, c.snap, c.land]), asserts: Object.fromEntries(Object.entries(asserts).map(([k, v]) => [k, v.ok])), pageDiff: +pageDiff.toFixed(2), F, nudged }, null, 1));
if (fails.length || !asserts['page boxes match analytic within 1 px'].ok) process.exit(1);

if (ONLY) {
  const py = `import sys\nfrom PIL import Image, ImageDraw\nd=sys.argv[1];fs=sys.argv[2:]\nW,H=270,480\nsh=Image.new('RGB',(W*len(fs),H),'white')\nfor i,f in enumerate(fs):\n    im=Image.open(f).convert('RGB').resize((W,H),Image.LANCZOS)\n    ImageDraw.Draw(im).rectangle([15,115,255,365],outline=(255,0,0),width=1)\n    sh.paste(im,(i*W,0))\nsh.save(d+'/sheet.jpg',quality=90)\n`;
  const r = spawnSync('python', ['-c', py, dir, ...list.map((f) => `${dir}/t${(f / FPS).toFixed(2)}.jpg`)], { stdio: 'inherit' });
  if (r.status !== 0) process.exit(1);
} else {
  const enc = spawnSync('ffmpeg', ['-hide_banner', '-loglevel', 'error', '-y', '-framerate', String(FPS), '-i', `${OUT}/frames/%05d.jpg`,
    '-c:v', 'libx264', '-preset', 'slow', '-crf', '17', '-pix_fmt', 'yuv420p', '-r', String(FPS), '-an', '-movflags', '+faststart', `${OUT}/video.mp4`], { stdio: 'inherit' });
  if (enc.status !== 0) process.exit(1);
  console.log(`${OUT}/video.mp4`);
}
