// The "loops" set: three square-able product-motion loops (RUNBOOK-loops.md, Role 2).
//
//   node tool/launch_video/loops.mjs <L1|L2|L3>            all frames -> build/launch_video/loops/<L>/frames/%05d.jpg, then a silent video.mp4
//   ONLY=0,1.5,3 node tool/launch_video/loops.mjs <L>      those seconds only -> build/launch_video/loops/<L>/stills/
//
// Also writes <L>/events.json and <L>/chips.jsonl (every frame, boxes after the camera transform).
// Phase 2: the screens are frames of the real takes (build/launch_video/loops/take-*), the landing boxes are measured on them.

import { createRequire } from 'module';
import { spawnSync } from 'child_process';
import fs from 'fs';
import path from 'path';
import { pathToFileURL } from 'url';

const require = createRequire(import.meta.url);
const { chromium } = require(process.env.APPDATA + '/npm/node_modules/playwright');

const L = process.argv[2];
if (!['L1', 'L2', 'L3'].includes(L)) throw new Error('loop must be L1, L2 or L3');

const B = 'build/launch_video';
const LB = `${B}/loops`;
const OUT = `${LB}/${L}`;
const FPS = 30, W = 1080, H = 1920;
const SAFE = { x0: 60, x1: 1020, y0: 460, y1: 1460 };
const abs = (p) => pathToFileURL(path.resolve(p)).href;
const clamp = (x) => Math.max(0, Math.min(1, x));
const BEATS = JSON.parse(fs.readFileSync(`${B}/beats.json`, 'utf8'));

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

// ---- the loop definitions
const TAKE = { say: `${LB}/take-say`, money: `${LB}/take-money`, raw: `${LB}/take-note-raw`, rich: `${LB}/take-note-rich` };
const takeFrame = (dir, n) => abs(`${dir}/f${String(n).padStart(5, '0')}.jpg`);
const KIND = { money: '#3CA06B', task: '#7C7CE8', date: '#181B1E', neutral: '#E8EAEC' };
const CSS = 3;                                                  // the takes are 412x876 css px at dpr 3 (1236x2628)
const cssBox = ([x, y, w, h]) => boxToCanvas([x * CSS, y * CSS, w * CSS, h * CSS]);
const crossAt = (t, t0, d) => easeOut(clamp((t - t0) / d));
const row = (css, rowBox) => { const c = cssBox(css), r = cssBox(rowBox); return { ...c, cy: r.cy }; }; // ink box, vertically centred on its semantics row

const DEF = {
  L1: {
    bed: 'checked-off', beats: 16, stagger: 0.07, snapB: 3.5, scatterB: 11,
    cam: [[4.5, 1], [8, 1.1], [10, 1.1], [12.5, 1]],
    chips: [
      { text: 'Grab', kind: 'neutral', at: [300, 640], rot: -6, to: cssBox([80, 666, 35.5, 21]) },
      { text: '₱180', kind: 'money', at: [770, 600], rot: 5, to: cssBox([342, 675.5, 36, 21]) },
      { text: 'lunch', kind: 'neutral', at: [250, 900], rot: 4, to: cssBox([80, 734, 43.6, 21]) },
      { text: '₱250', kind: 'money', at: [830, 870], rot: -5, to: cssBox([338, 743.5, 40, 21]) },
      { text: 'Call Ate Joy', kind: 'task', at: [400, 1190], rot: -3, to: cssBox([80, 564, 84.3, 21]) },
      { text: 'bukas', kind: 'date', at: [800, 1270], rot: 6, to: cssBox([80, 587, 57.3, 17]) },
    ],
    // scatter: clean Home (take-say marks.home_clean = frame 0); the first landing crossfades 0.2 s to the settled cards (frame 170); beat 11 crossfades back.
    screen: (t, b, ev) => {
      const a = t >= 11 * b ? 1 - crossAt(t, 11 * b, 0.2) : crossAt(t, ev.firstLand, 0.2);
      return [{ src: takeFrame(TAKE.say, 0), a: 1 }, { src: takeFrame(TAKE.say, 170), a }];
    },
  },
  L2: {
    bed: 'checked-off', beats: 16, stagger: 0.09, snapB: 3.5, scatterB: 11,
    cam: [[4.5, 1], [8, 1.1], [10, 1.1], [12.5, 1]],
    chips: [
      { text: '₱180 Grab', kind: 'money', at: [300, 640], rot: -5, to: cssBox([74, 367.7, 252.7 / 3, 13]) },
      { text: '₱250 Lunch', kind: 'money', at: [790, 700], rot: 4, to: cssBox([74 + 252.7 / 3, 367.7, 252.7 / 3, 13]) },
      { text: '₱140 Kape', kind: 'money', at: [330, 1230], rot: -4, to: cssBox([76, 254, 89.3, 14.3]) },
    ],
    focus: cssBox([20, 237, 372, 64]),
    // home_before (frame 0) until the first landing, 0.25 s crossfade to frame 300, hold, crossfade back at beat 11
    screen: (t, b, ev) => [{ src: takeFrame(TAKE.money, 0), a: 1 },
      { src: takeFrame(TAKE.money, 300), a: t >= 11 * b ? 1 - crossAt(t, 11 * b, 0.25) : crossAt(t, ev.firstLand, 0.25) }],
  },
  L3: {
    bed: 'checked-off', beats: 16, stagger: 0.08, snapB: 3.5, scatterB: 11,
    cam: [[4.5, 1], [8, 1.1], [10, 1.1], [12.5, 1]],
    chips: [
      { text: '# Groceries', kind: 'neutral', at: [320, 600], rot: -5, to: row([20.3, 195.7, 96, 17.3], [20, 190, 372, 29]) },
      { text: '- pandesal', kind: 'neutral', at: [800, 700], rot: 5, to: row([51, 278.3, 61.3, 14], [50, 271, 342, 24]) },
      { text: '# Bayarin', kind: 'neutral', at: [270, 1100], rot: 3, to: row([21, 362.7, 70.7, 21.7], [20, 357, 372, 29]) },
      { text: '[x] load ni Mama', kind: 'task', at: [760, 1250], rot: -4, to: row([50, 421.3, 92.3, 11], [50, 414, 342, 24]) },
    ],
    // raw -> rich at the first landing; rich -> raw at the first scatter's fade-in start (first leave - 0.12 s)
    screen: (t, b, ev) => {
      const rich = crossAt(t, ev.firstLand, 0.25) * (1 - crossAt(t, ev.firstLeave - 0.12, 0.25));
      return [{ src: takeFrame(TAKE.raw, 30), a: 1 }, { src: takeFrame(TAKE.rich, 30), a: rich }];
    },
  },
}[L];

const P = BEATS[DEF.bed].period;
const LEN = P * DEF.beats, N = Math.round(LEN * FPS), LOOPF = N / FPS;          // LOOPF: the float period is a third of the frame loop, so the seam is exact
const FLOAT_P = LOOPF / 3;
const NC = DEF.chips.length;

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
<div class="lay"><img></div><div class="lay"><img></div>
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
  const ls = document.querySelectorAll('.lay');
  let best = null;
  for (let j = 0; j < 2; j++) {
    const s = st.screens[j];
    if (!s || s.a <= 0.0001) { ls[j].style.display = 'none'; continue; }
    const img = ls[j].querySelector('img');
    await load(img, s.src);
    const [top, bot, fg] = colours(img);
    ls[j].style.display = 'block'; ls[j].style.opacity = j === 0 ? 1 : s.a;
    ls[j].style.background = 'linear-gradient(transparent 0 70px,' + bot + ' 70px)';
    if (!best || s.a >= best.a) best = { a: s.a, top, fg };
  }
  const sb = $('sb'); sb.style.background = best.top; sb.style.color = best.fg;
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
const SPRING = { snap: { z: 0.8, k: 380 }, back: { z: 0.9, k: 800 } };
function stepSpring(st, key, target, sp) {            // st[key] = {p, v}
  const c = 2 * sp.z * Math.sqrt(sp.k), dt = 1 / 600;
  for (let n = 0; n < 20; n++) { const a = sp.k * (target - st[key].p) - c * st[key].v; st[key].v += a * dt; st[key].p += st[key].v * dt; }
}
function simulate(w, h) {
  const fl = (i, t) => 6 * Math.sin((2 * Math.PI * t) / FLOAT_P + i);
  const stagger = DEF.stagger, snapT = DEF.snapB * P, scT = DEF.scatterB * P;
  const out = DEF.chips.map(() => []);
  const ev = { snaps: [], scatter: [] };
  DEF.chips.forEach((c, i) => {
    const wi = w[i], to = { x: c.to.cx, y: c.to.cy, r: 0, s: c.to.w / (wi - 56) };   // the chip's text becomes as wide as the text it lands on
    c.to.sh = c.to.h / 40;
    const snapF = Math.ceil((snapT + i * stagger) * FPS - 1e-9);
    const fadeF = Math.ceil((scT + (NC - 1 - i) * 0.05) * FPS - 1e-9);
    const springF = Math.ceil((scT + (NC - 1 - i) * 0.05 + 0.12) * FPS - 1e-9);
    const S = { x: { p: c.at[0], v: 0 }, y: { p: c.at[1] + fl(i + 1, 0), v: 0 }, r: { p: c.rot, v: 0 }, s: { p: 1, v: 0 } };
    let arrF = null, land = null;
    for (let pass = 0; pass < 2; pass++) {
      arrF = null;
      for (let f = 0; f < N; f++) {
        const t = f / FPS;
        let o = 1, phase;
        if (f < snapF) phase = 'home'; else if (f < fadeF) phase = 'snap'; else if (f < springF) phase = 'fadein'; else phase = 'home';
        if (phase === 'home') {
          stepSpring(S, 'x', c.at[0], SPRING.back); stepSpring(S, 'y', c.at[1] + fl(i + 1, t), SPRING.back);
          stepSpring(S, 'r', c.rot, SPRING.back); stepSpring(S, 's', 1, SPRING.back);
        } else if (phase === 'snap') {
          stepSpring(S, 'x', to.x, SPRING.snap); stepSpring(S, 'y', to.y, SPRING.snap);
          stepSpring(S, 'r', to.r, SPRING.snap); stepSpring(S, 's', to.s, SPRING.snap);
          if (arrF == null && Math.hypot(S.x.p - to.x, S.y.p - to.y) <= 2) arrF = f;
          o = arrF == null ? 1 : 1 - easeOut((t - arrF / FPS) / 0.15);
        } else {
          for (const k of ['x', 'y', 'r', 's']) S[k].v = 0;
          S.x.p = to.x; S.y.p = to.y; S.r.p = to.r; S.s.p = to.s;
          o = easeOut((t - fadeF / FPS) / 0.12);
        }
        if (pass === 1) out[i].push({ x: S.x.p, y: S.y.p, r: S.r.p, s: S.s.p, o: clamp(o) });
      }
    }
    if (arrF == null) throw new Error(`chip ${i + 1} never lands`);
    ev.snaps.push({ chip: i + 1, text: c.text, land: +(arrF / FPS).toFixed(4) });
    ev.scatter.push({ chip: i + 1, leave: +(springF / FPS).toFixed(4) });
  });
  return { traj: out, ev };
}

// ---- camera
function camS(t) {
  const k = DEF.cam.map(([b, s]) => [b * P, s]);
  if (t <= k[0][0]) return k[0][1];
  for (let j = 1; j < k.length; j++) if (t <= k[j][0]) return k[j - 1][1] + (k[j][1] - k[j - 1][1]) * easeIO((t - k[j - 1][0]) / (k[j][0] - k[j - 1][0]));
  return k.at(-1)[1];
}
// intro/outro curves (R2.1): logo at both ends, phone + chips between
const uu = (t, a, d) => clamp((t - a) / d);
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
const initArgs = [DEF.chips.map(({ text, kind }) => ({ text, kind })), KIND];
await page.evaluate(([c, k]) => window.init(c, k), initArgs);
await page.evaluate(() => document.fonts.ready);   // the Roboto peso glyph loads only once a chip uses it
await page.waitForTimeout(500);
const logoInk = await page.evaluate(() => window.initLogo());
await page.evaluate(() => document.fonts.ready);
const sizes = await page.evaluate(([c, k]) => window.init(c, k), initArgs);
const wh = sizes.map((s) => s[0]), hh = sizes.map((s) => s[1]);
const { traj, ev } = simulate(wh, hh);

// F: the centre of the union of the landing boxes (L2: the money line node); nudged toward the safe area only if the spec's F cannot keep the chips inside.
const U = DEF.chips.reduce((u, c) => ({ x0: Math.min(u.x0, c.to.cx - c.to.w / 2), x1: Math.max(u.x1, c.to.cx + c.to.w / 2), y0: Math.min(u.y0, c.to.cy - c.to.h / 2), y1: Math.max(u.y1, c.to.cy + c.to.h / 2) }), { x0: 1e9, x1: -1e9, y0: 1e9, y1: -1e9 });
const F0 = DEF.focus ? { x: DEF.focus.cx, y: DEF.focus.cy } : { x: (U.x0 + U.x1) / 2, y: (U.y0 + U.y1) / 2 };
const maxEx = (F) => { let m = 0; for (let f = 0; f < N; f++) { const S = camS(f / FPS); for (let i = 0; i < NC; i++) m = Math.max(m, excess(boxOf(traj[i][f], wh[i], hh[i], S, F, introAt(f / FPS).s))); } return m; };
let F = F0, exSpec = maxEx(F0), nudged = false;
if (exSpec > 0) {
  let best = null;
  for (let r = 10; r <= 400 && !best; r += 10) for (let a = 0; a < 72; a++) {
    const c = { x: F0.x + r * Math.cos((a * Math.PI) / 36), y: F0.y + r * Math.sin((a * Math.PI) / 36) };
    if (maxEx(c) === 0) { best = c; break; }
  }
  if (!best) throw new Error('no F keeps the chips inside the safe area');
  F = best; nudged = true;
}
const exFinal = maxEx(F);

const firstLand = Math.min(...ev.snaps.map((x) => x.land));
const firstLeave = Math.min(...ev.scatter.map((x) => x.leave));
const cam = (f) => ({ s: camS(f / FPS), fx: F.x, fy: F.y });
const stateAt = (f) => ({
  cam: cam(f), logo: logoAt[f], intro: introAt(f / FPS),
  screens: DEF.screen(f / FPS, P, { firstLand, firstLeave }),
  chips: DEF.chips.map((_, i) => ({ ...traj[i][f], w: wh[i], h: hh[i] })),
});

const r4 = (v) => +v.toFixed(4);
const LOGO = { outStart: r4(0.5 * P), outEnd: r4(1.0 * P), phoneIn: [r4(0.7 * P), r4(1.5 * P)], phoneOut: [r4(13.5 * P), r4(14.2 * P)], inStart: r4(13.85 * P) };
// asserts: frame 0 and N-1 show only the logo
for (const f of [0, N - 1]) {
  if (introAt(f / FPS).o !== 0) throw new Error(`frame ${f}: intro opacity ${introAt(f / FPS).o}`);
  if (logoAt[f].o !== 1) throw new Error(`frame ${f}: logo opacity ${logoAt[f].o}`);
  if (Math.abs(logoAt[f].s - 1) > 0.002) throw new Error(`frame ${f}: logo scale ${logoAt[f].s}`);
}
if (N !== 274) throw new Error('expected 274 frames, got ' + N);
const boxLines = [];
let pageDiff = 0;
for (let f = 0; f < N; f++) {
  const S = camS(f / FPS);
  boxLines.push(JSON.stringify({ f, boxes: DEF.chips.map((_, i) => boxOf(traj[i][f], wh[i], hh[i], S, F, introAt(f / FPS).s).map((v) => +v.toFixed(1))) }));
}
fs.writeFileSync(`${OUT}/chips.jsonl`, boxLines.join('\n') + '\n');
fs.writeFileSync(`${OUT}/events.json`, JSON.stringify({ loop: L, length: +LEN.toFixed(4), frames: N, firstLand, firstLeave, logo: LOGO, snaps: ev.snaps, scatter: ev.scatter }, null, 1));

const dir = ONLY ? `${OUT}/stills` : `${OUT}/frames`;
fs.rmSync(dir, { recursive: true, force: true });
fs.mkdirSync(dir, { recursive: true });
const list = ONLY ? ONLY.map((s) => Math.min(N - 1, Math.round(s * FPS))) : [...Array(N).keys()];
for (let k = 0; k < list.length; k++) {
  const f = list[k], st = stateAt(f);
  const r = await page.evaluate((x) => window.render(x), st);
  const S = camS(f / FPS);
  r.forEach((b, i) => { const a = boxOf(traj[i][f], wh[i], hh[i], S, F, introAt(f / FPS).s); const d = Math.max(...b.map((v, j) => Math.abs(v - a[j]))); if (d > pageDiff) { pageDiff = d; if (process.env.DBG) console.log(f, i, b, a); } });
  const name = ONLY ? `t${(f / FPS).toFixed(2)}.jpg` : `${String(f).padStart(5, '0')}.jpg`;
  await page.screenshot({ path: `${dir}/${name}`, type: 'jpeg', quality: 92 });
  if (!ONLY && f % 60 === 0) process.stdout.write(`${f}/${N} `);
}
await browser.close();

console.log(JSON.stringify({ scaleByWidthVsHeight: DEF.chips.map((c, i) => [+(c.to.w / (wh[i] - 56)).toFixed(3), +c.to.sh.toFixed(3)]), loop: L, logoInk, logo: LOGO, firstLand, firstLeave, logoEndScale: logoAt[N - 1].s, period: P, beats: DEF.beats, length: LEN, frames: N, floatPeriod: FLOAT_P, F, Fspec: F0, nudged, maxExcursionAtSpecF: +exSpec.toFixed(2), maxExcursion: exFinal, pageVsAnalyticBoxDiffPx: +pageDiff.toFixed(2), snaps: ev.snaps, scatter: ev.scatter }, null, 1));

if (ONLY) {
  const py = `import sys\nfrom PIL import Image, ImageDraw\nd=sys.argv[1];fs=sys.argv[2:]\nW,H=270,480\nsh=Image.new('RGB',(W*len(fs),H),'white')\nfor i,f in enumerate(fs):\n    im=Image.open(f).convert('RGB').resize((W,H),Image.LANCZOS)\n    ImageDraw.Draw(im).rectangle([0,105,W-1,375],outline=(255,0,0),width=2)\n    sh.paste(im,(i*W,0))\nsh.save(d+'/sheet.jpg',quality=90)\n`;
  const r = spawnSync('python', ['-c', py, dir, ...list.map((f) => `${dir}/t${(f / FPS).toFixed(2)}.jpg`)], { stdio: 'inherit' });
  if (r.status !== 0) process.exit(1);
}
if (!ONLY) {
  const enc = spawnSync('ffmpeg', ['-hide_banner', '-loglevel', 'error', '-y', '-framerate', String(FPS), '-i', `${OUT}/frames/%05d.jpg`,
    '-c:v', 'libx264', '-preset', 'slow', '-crf', '17', '-pix_fmt', 'yuv420p', '-r', String(FPS), '-an', '-movflags', '+faststart', `${OUT}/video.mp4`], { stdio: 'inherit' });
  if (enc.status !== 0) process.exit(1);
  console.log(`${OUT}/video.mp4`);
}
