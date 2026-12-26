// The "Talk it" reel (RUNBOOK-talk.md, T3): a person says a memo, the words animate into the app.
//
//   node tool/launch_video/talk.mjs                  all frames -> build/launch_video/talk/frames/%05d.jpg, then a silent video.mp4
//   ONLY=0.5,2.0,... node tool/launch_video/talk.mjs  those seconds only -> build/launch_video/talk/stills/ + sheet.jpg
//   CLIP=<mp4>                                       the talking clip (default: the F2c placeholder)
// Also writes talk/events.json.

import { createRequire } from 'module';
import { spawnSync } from 'child_process';
import fs from 'fs';
import path from 'path';
import { pathToFileURL } from 'url';

const require = createRequire(import.meta.url);
const { chromium } = require(process.env.APPDATA + '/npm/node_modules/playwright');

const B = 'build/launch_video';
const TB = `${B}/talk`;
const CLIP = process.env.CLIP || 'docs/launch-video/flow/shots/F2c-clean-720p.mp4';
const FPS = 30, W = 1080, H = 1920, CFPS = 24, CW = 720, CH = 1280;
const SAFE = { x0: 60, x1: 1020, y0: 460, y1: 1460 };
const abs = (p) => pathToFileURL(path.resolve(p)).href;
const clamp = (x) => Math.max(0, Math.min(1, x));
const BEATS = JSON.parse(fs.readFileSync(`${B}/beats.json`, 'utf8'));
const WORDS = JSON.parse(fs.readFileSync(`${TB}/words.json`, 'utf8'));
const FACE = JSON.parse(fs.readFileSync(`${TB}/face.json`, 'utf8'));
const P = BEATS['checked-off'].period;        // the beat b

// ---- the clip's frames at 24 fps
const clipDir = `${TB}/clip`;
fs.rmSync(clipDir, { recursive: true, force: true });
fs.mkdirSync(clipDir, { recursive: true });
{
  const r = spawnSync('ffmpeg', ['-hide_banner', '-loglevel', 'error', '-y', '-i', CLIP, '-vf', `fps=${CFPS}`, '-q:v', '2', `${clipDir}/%05d.jpg`], { stdio: 'inherit' });
  if (r.status !== 0) throw new Error('ffmpeg clip extract failed');
}
const CLIPN = fs.readdirSync(clipDir).filter((f) => f.endsWith('.jpg')).length;
const clipFrame = (t) => abs(`${clipDir}/${String(Math.min(CLIPN, Math.floor(t * CFPS + 1e-6) + 1)).padStart(5, '0')}.jpg`);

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

// ---- timing, from words.json
const lastEnd = WORDS.at(-1).end;
const tA = +(lastEnd + 0.30).toFixed(4);
const tL = tA + 7.85 * P;
const END = tL + 2.1 * P;
const N = Math.round(END * FPS);
const tD = tA + 7.5 * P;                    // Act D starts
const tSnap = tA + 3 * P;
const tRel = tA + 1.6 * P;                  // chips 1-4 leave the tray once the bubble is (almost) a circle                   // the first chip leaves its float spot for the card

// ---- the phone (copied from loops.mjs)
const SCREEN_W = 1236, SCREEN_H = 2628;
const FR = { l: -27.4, t: -28.3, w: 809.3, h: 1683 };
const K = 600 / FR.w;
const PH_L = 540 - K * (FR.l + FR.w / 2), PH_T = 960 - K * (FR.t + FR.h / 2);
const toCanvas = (u, v) => ({ x: PH_L + K * (14 + (u * 722) / SCREEN_W), y: PH_T + K * (84 + (v * 1535) / SCREEN_H) });
const boxToCanvas = ([x, y, w, h]) => { const a = toCanvas(x, y), b = toCanvas(x + w, y + h); return { cx: (a.x + b.x) / 2, cy: (a.y + b.y) / 2, w: b.x - a.x, h: b.y - a.y }; };
const TAKE = `${TB}/take-talk`;
const takeFrame = (n) => abs(`${TAKE}/f${String(n).padStart(5, '0')}.jpg`);
const KIND = { money: '#3CA06B', task: '#7C7CE8', date: '#181B1E', neutral: '#E8EAEC' };
const CSS = 3;
const cssBox = ([x, y, w, h]) => boxToCanvas([x * CSS, y * CSS, w * CSS, h * CSS]);
const HOME = 0, SETTLED = 182;

// ---- the chips (word indices into words.json)
const CHIPS = [
  { text: 'Pay Meralco', kind: 'task', words: [3, 4], at: [300, 640], rot: -6, to: cssBox([80, 564, 87, 21]), target: 'Meralco task title' },
  { text: 'bukas', kind: 'date', words: [5], at: [790, 600], rot: 5, to: cssBox([80, 587, 57.3, 17]), target: '"Tomorrow"' },
  { text: 'Text Mama', kind: 'task', words: [7, 8], at: [260, 900], rot: 4, to: cssBox([80, 632, 77.1, 21]), target: 'Mama task title' },
  { text: 'mamaya', kind: 'date', words: [9], at: [830, 870], rot: -5, to: cssBox([80, 655, 34.5, 17]), target: '"Today"' },
  { text: 'Lunch', kind: 'neutral', words: [10], at: [380, 1200], rot: -3, to: cssBox([80, 734, 43.6, 21]), target: 'lunch card title' },
  { text: '₱250', kind: 'money', words: [11], at: [800, 1270], rot: 6, to: cssBox([338, 743.5, 40, 21]), target: 'lunch card amount' },
];
const NC = CHIPS.length;
// caption blocks: plain words (number) and chips ({c})
const BLOCKS = [[0, 1, 2, { c: 0 }, { c: 1 }], [6, { c: 2 }, { c: 3 }], [{ c: 4 }, { c: 5 }]];
const blockStart = BLOCKS.map((b) => { const f = b[0]; return WORDS[typeof f === 'number' ? f : CHIPS[f.c].words[0]].start; });
const popT = CHIPS.map((c) => WORDS[c.words[0]].start);
const leaveT = CHIPS.map((_, i) => (i < 2 ? blockStart[1] : i < 4 ? blockStart[2] : tA));
const TRAY = { rows: [[0, 1, 170], [2, 3, 270]], gap: 24, amp: 4 };
const plainIdx = [0, 1, 2, 6];            // words drawn as text

// ---- the page
const html = `<!DOCTYPE html><html><head><meta charset="utf-8">
<link href="https://fonts.googleapis.com/css2?family=DM+Sans:opsz,wght@9..40,400;9..40,600&family=Outfit:wght@600;700&family=Roboto:wght@400;700&family=Material+Icons+Round&display=block" rel="stylesheet">
<style>
*{margin:0;box-sizing:border-box}
html,body{width:${W}px;height:${H}px;overflow:hidden;background:#FFFFFF;font-family:"DM Sans",Roboto,sans-serif}
.i{font-family:"Material Icons Round";font-weight:normal;font-style:normal;line-height:1;display:inline-block;white-space:nowrap;font-feature-settings:'liga'}
#intro{position:absolute;left:0;top:0;width:${W}px;height:${H}px;transform-origin:540px 960px}
.stage{position:absolute;left:0;top:0;width:${W}px;height:${H}px;transform-origin:0 0}
#logo{position:absolute;left:0;top:0;font:600 200px/1 Outfit,sans-serif;letter-spacing:-.02em;color:#1A242E;white-space:nowrap;opacity:0}
#logo span{color:#CC4D3C}
#pw{position:absolute;left:0;top:0;width:${W}px;height:${H}px;filter:drop-shadow(0 40px 45px rgba(26,36,46,.14))}
.phone{position:absolute;left:${PH_L}px;top:${PH_T}px;width:750px;height:1666px;border-radius:84px;background:transparent;padding:14px;transform-origin:0 0;transform:scale(${K})}
.phone::after{content:"";position:absolute;left:${FR.l}px;top:${FR.t}px;width:${FR.w}px;height:${FR.h}px;background:url(${abs('docs/store-screenshots/device/s23_frame.png')}) 0 0/100% 100% no-repeat;z-index:10;pointer-events:none}
.scr{width:722px;height:1598px;border-radius:66px;overflow:hidden;position:relative;background:#000}
.lay{position:absolute;left:0;top:0;width:722px;height:1598px;overflow:hidden}
.lay img{position:absolute;left:0;top:70px;width:722px;height:1535px}
.sb{position:absolute;left:0;right:0;top:0;height:70px;display:flex;justify-content:space-between;align-items:center;padding:8px 56px 0;font:600 26px "DM Sans",sans-serif;z-index:8}
.sb .r{display:flex;gap:10px;align-items:center}.sb .r .i{font-size:30px}
#bub{position:absolute;overflow:hidden;background:#000}
#bub img{position:absolute;max-width:none}
.chip{position:absolute;left:0;top:0;height:76px;padding:0 28px;border-radius:999px;background:#232629;box-shadow:0 14px 34px rgba(0,0,0,.20);
  font:600 40px/76px "DM Sans",sans-serif;white-space:nowrap;transform-origin:50% 50%;will-change:transform;opacity:0}
.chip.date{background:#E8B451}
#scrim{position:absolute;left:0;top:1300px;width:${W}px;height:620px;background:linear-gradient(to bottom,rgba(0,0,0,0),rgba(0,0,0,.35))}
#caps{position:absolute;left:0;top:0;width:${W}px;height:${H}px;pointer-events:none}
.cap{position:absolute;left:540px;top:1560px;transform:translate(-50%,-50%);max-width:920px;width:max-content;text-align:center;text-wrap:balance;
  font:700 72px/104px Outfit,sans-serif;color:#fff;text-shadow:0 4px 18px rgba(0,0,0,.45);opacity:0}
.w{display:inline-block;opacity:0;transform-origin:50% 60%}
.ph{display:inline-block;vertical-align:middle;height:76px;margin:0 4px;visibility:hidden}
</style></head><body>
<div id="intro">
  <div class="stage" id="stp"><div id="pw"><div class="phone"><div class="scr">
    <div class="lay"><img></div><div class="lay"><img></div>
    <div class="sb" id="sb"><span>6:09</span><span class="r"><span class="i">signal_cellular_alt</span><span class="i">battery_full</span></span></div>
  </div></div></div></div>
  <div id="bub"><img id="bimg"></div>
  <div class="stage" id="stc"></div>
</div>
<div id="scrim"></div>
<div id="caps"></div>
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
// build chips + caption blocks; return chip sizes, caption-spot centres and block rects
window.init = (chips, kinds, blocks, words) => {
  const host = $('stc'); host.innerHTML = '';
  chips.forEach((c, i) => {
    const el = document.createElement('div');
    el.className = 'chip' + (c.kind === 'date' ? ' date' : ''); el.id = 'c' + i;
    el.style.color = kinds[c.kind]; el.innerHTML = peso(c.text);
    host.appendChild(el);
  });
  const sizes = chips.map((c, i) => { const r = $('c' + i).getBoundingClientRect(); return [r.width, r.height]; });
  const caps = $('caps'); caps.innerHTML = '';
  blocks.forEach((b, k) => {
    const d = document.createElement('div'); d.className = 'cap'; d.id = 'cap' + k;
    b.forEach((it, j) => {
      if (j) d.appendChild(document.createTextNode(' '));
      if (typeof it === 'number') { const s = document.createElement('span'); s.className = 'w'; s.id = 'w' + it; s.textContent = words[it]; d.appendChild(s); }
      else { const s = document.createElement('span'); s.className = 'ph'; s.id = 'p' + it.c; s.style.width = sizes[it.c][0] + 'px'; d.appendChild(s); }
    });
    caps.appendChild(d);
  });
  const spots = chips.map((_, i) => { const r = $('p' + i).getBoundingClientRect(); return [r.left + r.width / 2, r.top + r.height / 2]; });
  const rects = blocks.map((_, k) => { const r = $('cap' + k).getBoundingClientRect(); return [r.left, r.top, r.width, r.height]; });
  return { sizes, spots, rects };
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
  const camT = 'translate(' + st.cam.fx + 'px,' + st.cam.fy + 'px) scale(' + st.cam.s + ') translate(' + (-st.cam.fx) + 'px,' + (-st.cam.fy) + 'px)';
  $('stp').style.transform = camT; $('stc').style.transform = camT;
  // phone
  const pw = $('pw'); pw.style.display = st.phone.o > 0.0001 ? 'block' : 'none'; pw.style.opacity = st.phone.o; pw.style.transform = 'translateY(' + st.phone.dy + 'px)';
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
  if (best) { const sb = $('sb'); sb.style.background = best.top; sb.style.color = best.fg; }
  // bubble / full-frame clip
  const bb = $('bub'), bi = $('bimg'), b = st.bub;
  await load(bi, st.clipSrc);
  bb.style.left = b.x + 'px'; bb.style.top = b.y + 'px'; bb.style.width = b.w + 'px'; bb.style.height = b.h + 'px';
  bb.style.borderRadius = b.r + 'px';
  bb.style.boxShadow = '0 0 0 ' + b.ring + 'px #fff, 0 ' + (40 * b.sh) + 'px ' + (45 * b.sh) + 'px rgba(26,36,46,' + (0.14 * b.sh) + ')';
  bi.style.left = (b.ix - b.x) + 'px'; bi.style.top = (b.iy - b.y) + 'px'; bi.style.width = b.iw + 'px'; bi.style.height = b.ih + 'px';
  // captions
  $('scrim').style.opacity = st.scrim;
  st.caps.forEach((o, k) => { $('cap' + k).style.opacity = o; });
  for (const [i, w] of Object.entries(st.words)) { const e = $('w' + i); e.style.opacity = w.o; e.style.transform = 'scale(' + w.s + ')'; }
  st.chips.forEach((c, i) => {
    const el = $('c' + i);
    el.style.opacity = c.o;
    el.style.transform = 'translate(' + (c.x - c.w / 2) + 'px,' + (c.y - c.h / 2) + 'px) rotate(' + c.r + 'deg) scale(' + c.s + ')';
  });
  return st.chips.map((c, i) => { const r = $('c' + i).getBoundingClientRect(); return [r.left, r.top, r.width, r.height]; });
};
</script></body></html>`;

// ---- simulation (Node; the page only draws)
const SPRING = { pop: { z: 0.8, k: 380 }, snap: { z: 0.8, k: 380 }, back: { z: 0.9, k: 800 } };
function stepSpring(st, key, target, sp) {
  const c = 2 * sp.z * Math.sqrt(sp.k), dt = 1 / 600;
  for (let n = 0; n < 20; n++) { const a = sp.k * (target - st[key].p) - c * st[key].v; st[key].v += a * dt; st[key].p += st[key].v * dt; }
}
const FLOAT_P = 2.4;
const fl = (i, t) => 6 * Math.sin((2 * Math.PI * t) / FLOAT_P + i);
function simulate(w, spots) {
  const tray = [];
  for (const [a, b, y] of TRAY.rows) { const tot = w[a] + w[b] + TRAY.gap, x0 = 540 - tot / 2; tray[a] = [x0 + w[a] / 2, y]; tray[b] = [x0 + w[a] + TRAY.gap + w[b] / 2, y]; }
  const trayB = [];                       // in Act B the rows slide right, clear of the bubble (x >= 520)
  for (const [a, b, y] of TRAY.rows) { const x0 = 520; trayB[a] = [x0 + w[a] / 2, y]; trayB[b] = [x0 + w[a] + TRAY.gap + w[b] / 2, y]; }
  const out = CHIPS.map(() => []), ev = [];
  CHIPS.forEach((c, i) => {
    const to = { x: c.to.cx, y: c.to.cy, r: 0, s: c.to.w / (w[i] - 56) };
    const actB = Math.ceil(tA * FPS - 1e-9), parkEnd = Math.ceil(tRel * FPS - 1e-9), popF = Math.ceil(popT[i] * FPS - 1e-9), leaveF = Math.ceil(leaveT[i] * FPS - 1e-9), snapF = Math.ceil((tSnap + i * 0.08) * FPS - 1e-9);
    const S = { x: { p: spots[i][0], v: 0 }, y: { p: spots[i][1], v: 0 }, r: { p: 0, v: 0 }, s: { p: 0.6, v: 0 } };
    let arrF = null;
    for (let f = 0; f < N; f++) {
      const t = f / FPS;
      let o = 1;
      if (f < popF) o = 0;
      else if (f < leaveF) { stepSpring(S, 's', 1, SPRING.pop); S.x.p = spots[i][0]; S.y.p = spots[i][1]; o = easeOut((t - popF / FPS) / 0.1); }
      else if (tray[i] && f < parkEnd) {  // parked until tA + 1b
        const tf = (k) => TRAY.amp * Math.sin((2 * Math.PI * t) / FLOAT_P + k);
        stepSpring(S, 'x', (f >= actB ? trayB : tray)[i][0], SPRING.back); stepSpring(S, 'y', tray[i][1] + tf(i + 1), SPRING.back);
        stepSpring(S, 'r', 0, SPRING.back); stepSpring(S, 's', 1, SPRING.back);
      } else if (f < snapF) {
        // chips from the tray first drop straight down past the bubble, then move sideways
        stepSpring(S, 'x', tray[i] && f < parkEnd + 7 ? trayB[i][0] : c.at[0], SPRING.back); stepSpring(S, 'y', c.at[1] + fl(i + 1, t), SPRING.back);
        stepSpring(S, 'r', c.rot, SPRING.back); stepSpring(S, 's', 1, SPRING.back);
      } else {
        stepSpring(S, 'x', to.x, SPRING.snap); stepSpring(S, 'y', to.y, SPRING.snap);
        stepSpring(S, 'r', to.r, SPRING.snap); stepSpring(S, 's', to.s, SPRING.snap);
        if (arrF == null && Math.hypot(S.x.p - to.x, S.y.p - to.y) <= 2) arrF = f;
        o = arrF == null ? 1 : 1 - easeOut((t - arrF / FPS - 0.12) / 0.15);
      }
      out[i].push({ x: S.x.p, y: S.y.p, r: S.r.p, s: S.s.p, o: clamp(o) });
    }
    if (arrF == null) throw new Error(`chip ${i + 1} never lands`);
    ev.push({ chip: i + 1, text: c.text, target: c.target, pop: +(popF / FPS).toFixed(4), leave: +(leaveF / FPS).toFixed(4), snap: +(snapF / FPS).toFixed(4), land: +(arrF / FPS).toFixed(4) });
  });
  return { traj: out, ev };
}

// ---- camera / intro / logo / bubble
const camS = (t) => {
  const k = [[tSnap, 1], [tA + 5 * P, 1.08], [tA + 5.5 * P, 1.08], [tA + 7.5 * P, 1]];
  if (t <= k[0][0]) return 1;
  for (let j = 1; j < k.length; j++) if (t <= k[j][0]) return lerp(k[j - 1][1], k[j][1], easeIO((t - k[j - 1][0]) / (k[j][0] - k[j - 1][0])));
  return 1;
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
const BUB = { x: 60, y: 150, d: 300 };                       // centre (210, 300)
const bubAt = (t) => {
  const p = easeIO(uu(t, tA, 2 * P));
  // the crop: a 540 px square of the clip, centred on the face, clamped to the clip.
  const side = 540, sc1 = BUB.d / side;
  const fcx = Math.min(Math.max(FACE.cx * CW, side / 2), CW - side / 2), fcy = Math.min(Math.max(FACE.cy * CH, side / 2), CH - side / 2);
  const ix1 = BUB.x + BUB.d / 2 - fcx * sc1, iy1 = BUB.y + BUB.d / 2 - fcy * sc1;
  const iw = lerp(W, CW * sc1, p), ih = lerp(H, CH * sc1, p);
  return { p, x: lerp(0, BUB.x, p), y: lerp(0, BUB.y, p), w: lerp(W, BUB.d, p), h: lerp(H, BUB.d, p), r: lerp(0, BUB.d / 2, p), ring: 4 * p, sh: p,
    ix: lerp(0, ix1, p), iy: lerp(0, iy1, p), iw, ih, side };
};
function boxOf(c, w, h, S, F, si = 1) {
  const th = (c.r * Math.PI) / 180, cs = Math.abs(Math.cos(th)), sn = Math.abs(Math.sin(th));
  const hw = (w * c.s * cs + h * c.s * sn) / 2, hh = (w * c.s * sn + h * c.s * cs) / 2;
  const k = S * si;
  const cx = 540 + si * (F.x + S * (c.x - F.x) - 540), cy = 960 + si * (F.y + S * (c.y - F.y) - 960);
  return [cx - hw * k, cy - hh * k, 2 * hw * k, 2 * hh * k];
}
const excess = (b) => Math.max(0, SAFE.x0 - b[0], b[0] + b[2] - SAFE.x1, SAFE.y0 - b[1], b[1] + b[3] - SAFE.y1);

// ---- run
fs.mkdirSync(TB, { recursive: true });
const ONLY = process.env.ONLY ? process.env.ONLY.split(',').map(Number) : null;
const browser = await chromium.launch({ args: ['--allow-file-access-from-files'] });
const page = await browser.newPage({ viewport: { width: W, height: H } });
fs.writeFileSync(`${TB}/page.html`, html);
await page.goto(abs(`${TB}/page.html`), { waitUntil: 'networkidle' });
await page.evaluate(() => document.fonts.ready);
const wordText = WORDS.map((x) => x.w);
const initArgs = [CHIPS.map(({ text, kind }) => ({ text, kind })), KIND, BLOCKS, wordText];
await page.evaluate((a) => window.init(...a), initArgs);
await page.evaluate(() => document.fonts.ready);
await page.waitForTimeout(500);
const logoInk = await page.evaluate(() => window.initLogo());
await page.evaluate(() => document.fonts.ready);
const lay = await page.evaluate((a) => window.init(...a), initArgs);
const wh = lay.sizes.map((s) => s[0]), hh = lay.sizes.map((s) => s[1]);
const { traj, ev } = simulate(wh, lay.spots);

// camera focus: centre of the union of the landing boxes
const U = CHIPS.reduce((u, c) => ({ x0: Math.min(u.x0, c.to.cx - c.to.w / 2), x1: Math.max(u.x1, c.to.cx + c.to.w / 2), y0: Math.min(u.y0, c.to.cy - c.to.h / 2), y1: Math.max(u.y1, c.to.cy + c.to.h / 2) }), { x0: 1e9, x1: -1e9, y0: 1e9, y1: -1e9 });
const F0 = { x: (U.x0 + U.x1) / 2, y: (U.y0 + U.y1) / 2 };
const fSafe0 = Math.floor((tRel + 0.45) * FPS), fSafe1 = Math.floor(tD * FPS);
const maxEx = (F) => { let m = 0; for (let f = fSafe0; f <= fSafe1; f++) for (let i = 0; i < NC; i++) if (traj[i][f].o > 0.01) m = Math.max(m, excess(boxOf(traj[i][f], wh[i], hh[i], camS(f / FPS), F, introAt(f / FPS).s))); return m; };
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

const firstLand = Math.min(...ev.map((x) => x.land));
const crossAt = (t, t0, d) => easeOut(clamp((t - t0) / d));
const stateAt = (f) => {
  const t = f / FPS, i0 = Math.min(N - 1, f);
  const bub = bubAt(t);
  const fadeAll = 1 - easeOut(uu(t, tA, 0.2));
  const caps = BLOCKS.map((_, k) => {
    if (t < blockStart[k]) return 0;
    const end = k < 2 ? blockStart[k + 1] : tA;
    return k < 2 ? 1 - clamp((t - end) / 0.12) : fadeAll;
  });
  const words = {};
  for (const i of plainIdx) { const u = easeOut(clamp((t - WORDS[i].start) / 0.15)); words[i] = { o: u, s: 0.85 + 0.15 * u }; }
  return {
    cam: { s: camS(t), fx: F.x, fy: F.y }, logo: logoAt[i0], intro: introAt(t),
    phone: { o: easeOut(uu(t, tA, 0.35)), dy: 220 * (1 - easeOut(uu(t, tA, 2 * P))) },
    screens: [{ src: takeFrame(HOME), a: 1 }, { src: takeFrame(SETTLED), a: t >= tA ? crossAt(t, firstLand, 0.2) : 0 }],
    clipSrc: clipFrame(t), bub, scrim: 1 - clamp(bub.p * 4), caps: caps.map((o) => o * 1), words,
    chips: CHIPS.map((_, i) => ({ ...traj[i][f], w: wh[i], h: hh[i] })),
  };
};

// ---- events + assertions
const r4 = (v) => +v.toFixed(4);
const fails = [];
const assert = (name, ok, info) => { if (!ok) fails.push(name); asserts[name] = { ok, ...info }; };
const asserts = {};
const capW = Math.max(...lay.rects.map((r) => r[2]));
assert('caption width <= 920', capW <= 920 + 0.5, { max: +capW.toFixed(1), blocks: lay.rects.map((r) => r.map((v) => +v.toFixed(1))) });
assert('chips inside safe area tRel+0.45..tD', exFinal === 0, { maxExcursion: +exFinal.toFixed(2), nudged, F, window: [r4(fSafe0 / FPS), r4(fSafe1 / FPS)] });
{
  // parked chips vs the face box (face.json: size = fraction of clip width, square; cover transform = x1.5)
  const fsrc = FACE.size * CW * 0.7;              // the face box: 0.7 of face.json's square (see report), in clip px
  let worst = 1e9, hits = [], fb0 = null;
  for (let i = 0; i < 4; i++) for (let f = Math.ceil(leaveT[i] * FPS) + 8; f <= Math.floor((tA + 2 * P) * FPS); f++) {
    const c = traj[i][f], b = boxOf(c, wh[i], hh[i], 1, F, 1), bu = bubAt(f / FPS), k = bu.iw / CW;
    let fx = bu.ix + (FACE.cx * CW - fsrc / 2) * k, fy = bu.iy + (FACE.cy * CH - fsrc / 2) * k, fw = fsrc * k;
    // only the part of the face inside the bubble is visible
    const x0 = Math.max(fx, bu.x), y0 = Math.max(fy, bu.y), x1 = Math.min(fx + fw, bu.x + bu.w), y1 = Math.min(fy + fw, bu.y + bu.h);
    if (!fb0) fb0 = [fx, fy, fw, fw];
    const gap = Math.max(x0 - (b[0] + b[2]), b[0] - x1, y0 - (b[1] + b[3]), b[1] - y1);
    if (gap < worst) worst = gap;
    if (gap < 0) hits.push([i + 1, +(f / FPS).toFixed(2)]);
  }
  assert('parked chips clear of the face box in Act A', hits.length === 0, { window: 'leave+8f .. tA+2b, bubble-tracked', faceBoxActA: fb0.map((v) => +v.toFixed(1)), minGapPx: +worst.toFixed(1), hits: hits.slice(0, 5) });
}
{
  const f = N - 1, st = stateAt(f);
  assert('last frame logo alone on white', st.intro.o === 0 && st.logo.o === 1 && Math.abs(st.logo.s - 1) < 0.002 && st.chips.every((c) => c.o === 0) && st.scrim === 0 && st.caps.every((o) => o === 0),
    { introO: st.intro.o, logoO: st.logo.o, logoS: r4(st.logo.s) });
}
assert('caption words in chip text only on chip words', plainIdx.length + CHIPS.reduce((n, c) => n + c.words.length, 0) === WORDS.length, {});
const bubRect = (t) => { const b = bubAt(t); return { x: +b.x.toFixed(1), y: +b.y.toFixed(1), w: +b.w.toFixed(1), h: +b.h.toFixed(1), radius: +b.r.toFixed(1) }; };
const events = {
  clip: CLIP, clipFrames: CLIPN, frames: N, fps: FPS, b: P, tA, tL: r4(tL), end: r4(END), tD: r4(tD), tSnap: r4(tSnap), firstLand,
  words: WORDS.map((x, i) => ({ w: x.w, on: x.start, drawn: plainIdx.includes(i) ? 'text' : 'chip' })),
  blocks: BLOCKS.map((b, k) => ({ block: k + 1, start: blockStart[k], rect: lay.rects[k].map((v) => +v.toFixed(1)) })),
  chips: ev.map((e, i) => ({ ...e, captionSpot: lay.spots[i].map((v) => +v.toFixed(1)), floatSpot: CHIPS[i].at, to: { cx: +CHIPS[i].to.cx.toFixed(1), cy: +CHIPS[i].to.cy.toFixed(1), w: +CHIPS[i].to.w.toFixed(1), h: +CHIPS[i].to.h.toFixed(1) }, landScale: +(CHIPS[i].to.w / (wh[i] - 56)).toFixed(3) })),
  bubble: { actA: bubRect(0), actB_start: bubRect(tA), actB_end: bubRect(tA + 2 * P), actC: bubRect(tA + 5 * P), actD: bubRect(tD), cropSidePx: bubAt(tA).side, face: FACE },
  phone: { rise: [tA, r4(tA + 2 * P)] }, camera: { push: [r4(tSnap), r4(tA + 5 * P)], back: [r4(tA + 5.5 * P), r4(tD)], F },
  asserts, logoInk,
};
fs.writeFileSync(`${TB}/events.json`, JSON.stringify(events, null, 1));
if (fails.length) { console.log(JSON.stringify(events, null, 1)); throw new Error('assertions failed: ' + fails.join('; ')); }

const dir = ONLY ? `${TB}/stills` : `${TB}/frames`;
fs.rmSync(dir, { recursive: true, force: true });
fs.mkdirSync(dir, { recursive: true });
const list = ONLY ? ONLY.map((s) => Math.min(N - 1, Math.round(s * FPS))) : [...Array(N).keys()];
let pageDiff = 0;
for (let k = 0; k < list.length; k++) {
  const f = list[k], st = stateAt(f);
  const r = await page.evaluate((x) => window.render(x), st);
  if (f / FPS >= tA + P) r.forEach((b, i) => { const a = boxOf(traj[i][f], wh[i], hh[i], camS(f / FPS), F, introAt(f / FPS).s); const d = Math.max(...b.map((v, j) => Math.abs(v - a[j]))); if (st.chips[i].o > 0.01 && d > pageDiff) pageDiff = d; });
  const name = ONLY ? `t${(f / FPS).toFixed(2)}.jpg` : `${String(f).padStart(5, '0')}.jpg`;
  await page.screenshot({ path: `${dir}/${name}`, type: 'jpeg', quality: 92 });
  if (!ONLY && f % 60 === 0) process.stdout.write(`${f}/${N} `);
}
await browser.close();
console.log(JSON.stringify({ frames: N, tA, tL: r4(tL), end: r4(END), chips: events.chips.map((c) => [c.text, c.pop, c.leave, c.land, c.target]), asserts: Object.fromEntries(Object.entries(asserts).map(([k, v]) => [k, v.ok])), pageVsAnalyticBoxDiffPx: +pageDiff.toFixed(2), bubble: events.bubble }, null, 1));

if (ONLY) {
  const py = `import sys\nfrom PIL import Image, ImageDraw\nd=sys.argv[1];fs=sys.argv[2:]\nW,H=270,480\nsh=Image.new('RGB',(W*len(fs),H),'white')\nfor i,f in enumerate(fs):\n    im=Image.open(f).convert('RGB').resize((W,H),Image.LANCZOS)\n    ImageDraw.Draw(im).rectangle([15,115,255,365],outline=(255,0,0),width=1)\n    sh.paste(im,(i*W,0))\nsh.save(d+'/sheet.jpg',quality=90)\n`;
  const r = spawnSync('python', ['-c', py, dir, ...list.map((f) => `${dir}/t${(f / FPS).toFixed(2)}.jpg`)], { stdio: 'inherit' });
  if (r.status !== 0) process.exit(1);
} else {
  const enc = spawnSync('ffmpeg', ['-hide_banner', '-loglevel', 'error', '-y', '-framerate', String(FPS), '-i', `${TB}/frames/%05d.jpg`,
    '-c:v', 'libx264', '-preset', 'slow', '-crf', '17', '-pix_fmt', 'yuv420p', '-r', String(FPS), '-an', '-movflags', '+faststart', `${TB}/video.mp4`], { stdio: 'inherit' });
  if (enc.status !== 0) process.exit(1);
  console.log(`${TB}/video.mp4`);
}
