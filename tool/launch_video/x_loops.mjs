// The X (Twitter) set (RUNBOOK-x.md, X1): L1-L4 at 1080x1080, silent, a small "typed." fixed at the top centre, a loop with no
// blank moment. Copies what it needs from loops.mjs (chips, springs) and loop_sheet.mjs (typing takes, card lifts).
//
//   node tool/launch_video/x_loops.mjs <L1|L2|L3|L4|L5>              all frames -> build/launch_video/loops/x/<L>/frames + the final mp4
//   TALL=1 node tool/launch_video/x_loops.mjs <L>                the 9:16 set (X2) -> x916/<L>/ + ...-916.mp4
//   ONLY=0,0.85,3 node tool/launch_video/x_loops.mjs <L>          those seconds only -> x/<L>/stills/
//
// Also writes x/<L>/events.json.

import { createRequire } from 'module';
import { spawnSync } from 'child_process';
import fs from 'fs';
import path from 'path';
import { pathToFileURL } from 'url';

const require = createRequire(import.meta.url);
const { chromium } = require(process.env.APPDATA + '/npm/node_modules/playwright');

const L = process.argv[2];
// L5 (the on-device one) has its own states and camera: it lives in loop_llm.mjs, which has both cuts
if (L === 'L5') { process.env.X = '1'; await import('./loop_llm.mjs'); process.exit(0); }
if (!['L1', 'L2', 'L3', 'L4'].includes(L)) throw new Error('loop must be L1, L2, L3 or L4');
const ONLY = process.env.ONLY ? process.env.ONLY.split(',').map(Number) : null;

const LB = 'build/launch_video/loops';
const TALL = !!process.env.TALL;                                // X2: the same loops, composed for 1080x1920
const OUT = `${LB}/${TALL ? 'x916' : 'x'}/${L}`;
const FINAL = `docs/launch-video/renders/v3/x/typed-x-${{ L1: 'L1-say-it', L2: 'L2-per-day', L3: 'L3-rich-note', L4: 'L4-type-anything' }[L]}${TALL ? '-916' : ''}.mp4`;
const FPS = 30, W = 1080, H = TALL ? 1920 : 1080;
const CLEAR = TALL ? 298 : 160;                                  // nothing but the wordmark above this
const WORD = TALL ? { size: 84, y: 210 } : { size: 64, y: 92 };
const abs = (p) => pathToFileURL(path.resolve(p)).href;
const clamp = (x) => Math.max(0, Math.min(1, x));
const takeFrame = (dir, n) => abs(`${LB}/${dir}/f${String(n).padStart(5, '0')}.jpg`);
const takeJson = (dir) => JSON.parse(fs.readFileSync(`${LB}/${dir}/take.json`, 'utf8'));

// ---- easing and springs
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
const crossAt = (t, t0, d) => easeOut(clamp((t - t0) / d));
const SPRING = { snap: { z: 0.8, k: 380 }, back: { z: 0.9, k: 800 } };
function stepSpring(st, key, target, sp) {
  const c = 2 * sp.z * Math.sqrt(sp.k), dt = 1 / 600;
  for (let n = 0; n < 20; n++) { const a = sp.k * (target - st[key].p) - c * st[key].v; st[key].v += a * dt; st[key].p += st[key].v * dt; }
}

// ---- the phone, in "stage" px: the 1080x1920 layout of loops.mjs (screen 722x1638, the real S23 frame png over it)
const FR = { l: -27.4, t: -28.3, w: 809.3, h: 1683 };
const K = 600 / FR.w;
const PH_L = 540 - K * (FR.l + FR.w / 2), PH_T = 960 - K * (FR.t + FR.h / 2);
const PX = (K * 722 * 3) / 1236;                                  // stage px per css px (the takes are 412x876 css at dpr 3)
const stageX = (x) => PH_L + K * 14 + x * PX;
const stageY = (y) => PH_T + K * 84 + (y * 3 * K * 1535) / 2628;
const stageBox = ([x, y, w, h]) => ({ cx: stageX(x + w / 2), cy: stageY(y + h / 2), w: w * PX, h: stageY(y + h) - stageY(y) });
// the frame png's outer edges, as css y: opaque rows 6 and 1904 of 1909
const edgeCss = (row) => (PH_T + K * (FR.t + (FR.h * row) / 1909) - stageY(0)) / (stageY(1) - stageY(0));
const PHONE_TOP = edgeCss(6), PHONE_BOTTOM = edgeCss(1904);

// ---- framing per loop (X1.1): k = canvas px per css px; css y `at[0]` sits at canvas y `at[1]`; css x 206 at canvas x 540; the camera
// is still. L1 and L4 show the sheet and end the phone at the top with a rounded cut; L2 and L3 show the phone's real top edge.
const SQUARE = {
  L1: { k: 2.0, at: [783, 1046], cut: 186 },
  L2: { k: 1.8, at: [PHONE_TOP, 172] },
  L3: { k: 1.65, at: [PHONE_TOP, 172] },
  L4: { k: 2.0, at: [PHONE_BOTTOM, 1066], cut: 186 },
}[L];
// 9:16: L1 and L4 end in the cut at the top and show the phone's real bottom edge; L2 and L3 show its top and run off the bottom
const FRAME = !TALL ? SQUARE : SQUARE.cut ? { k: 2.2, at: [PHONE_BOTTOM, 1800], cut: 330 } : { k: 2.2, at: [PHONE_TOP, 330] };
// a chip's resting spot is written for the square; in 9:16 it is the same spot on the app's screen
const place = ([x, y]) => (!TALL ? [x, y] : [540 + ((x - 540) * FRAME.k) / SQUARE.k, FRAME.at[1] + (SQUARE.at[0] + (y - SQUARE.at[1]) / SQUARE.k - FRAME.at[0]) * FRAME.k]);
const S = FRAME.k / PX;
const TX = 540 - S * stageX(206), TY = FRAME.at[1] - S * stageY(FRAME.at[0]);
const toCanvas = (b) => ({ cx: TX + S * b.cx, cy: TY + S * b.cy, w: S * b.w, h: S * b.h });
const cssBox = (c) => toCanvas(stageBox(c));
const xywh = (b, s = 1) => [b.cx - (b.w * s) / 2, b.cy - (b.h * s) / 2, b.w * s, b.h * s];

// ---- the loops
const KIND = { money: '#3CA06B', task: '#7C7CE8', date: '#181B1E', neutral: '#E8EAEC' };
const row = (css, rowBox) => { const c = cssBox(css), r = cssBox(rowBox); return { ...c, cy: r.cy }; };   // ink box, centred on its row

// L1-L3: chips float (frame 0) -> snap -> the result holds -> scatter back. No beat grid: timed for reading.
const SNAP_T = 0.7, SCATTER_T = 4.6, SNAP_LEN = 7.0;
const SNAPS = {
  // resting spots are frame 0, the X thumbnail: empty screen only, never over something people read
  L1: () => ({
    stagger: 0.07,
    chips: [
      { text: 'Grab', kind: 'neutral', at: [515, 306], rot: -6, to: cssBox([80, 666, 35.5, 21]) },
      { text: '\u20b1180', kind: 'money', at: [770, 262], rot: 5, to: cssBox([342, 675.5, 36, 21]) },
      { text: 'lunch', kind: 'neutral', at: [520, 662], rot: 4, to: cssBox([80, 734, 43.6, 21]) },
      { text: '\u20b1250', kind: 'money', at: [856, 540], rot: -5, to: cssBox([338, 743.5, 40, 21]) },
      { text: 'Call Ate Joy', kind: 'task', at: [662, 772], rot: -3, to: cssBox([80, 564, 84.3, 21]) },
      { text: 'bukas', kind: 'date', at: [790, 870], rot: 6, to: cssBox([80, 587, 57.3, 17]) },
    ],
    screen: (t, ev) => [{ src: takeFrame('take-say', 0), a: 1 },
      { src: takeFrame('take-say', 170), a: t >= SCATTER_T ? 1 - crossAt(t, SCATTER_T, 0.2) : crossAt(t, ev.firstLand, 0.2) }],
  }),
  L2: () => ({
    stagger: 0.09,
    // the day card lifts once the result has settled (so the changed figure is noticed), and is back down before the scatter
    lift: { css: [20, 237, 372, 64], radius: 18, src: takeFrame('take-money', 300), up: 1.5, down: 4.1, off: SCATTER_T - 0.05 },
    chips: [
      { text: '\u20b1180 Grab', kind: 'money', at: [420, 326], rot: -5, to: cssBox([74, 367.7, 252.7 / 3, 13]) },
      { text: '\u20b1250 Lunch', kind: 'money', at: [624, 452], rot: 4, to: cssBox([74 + 252.7 / 3, 367.7, 252.7 / 3, 13]) },
      { text: '\u20b1140 Kape', kind: 'money', at: [692, 894], rot: -4, to: cssBox([76, 254, 89.3, 14.3]) },
    ],
    screen: (t, ev) => [{ src: takeFrame('take-money', 0), a: 1 },
      { src: takeFrame('take-money', 300), a: t >= SCATTER_T ? 1 - crossAt(t, SCATTER_T, 0.25) : crossAt(t, ev.firstLand, 0.25) }],
  }),
  L3: () => ({
    stagger: 0.08,
    chips: [
      { text: '# Groceries', kind: 'neutral', at: [750, 350], tall: [560, 735], rot: -5, to: row([20.3, 195.7, 96, 17.3], [20, 190, 372, 29]) },
      { text: '- pandesal', kind: 'neutral', at: [765, 530], rot: 5, to: row([51, 278.3, 61.3, 14], [50, 271, 342, 24]) },
      { text: '# Bayarin', kind: 'neutral', at: [690, 720], rot: 3, to: row([21, 362.7, 70.7, 21.7], [20, 357, 372, 29]) },
      { text: '[x] load ni Mama', kind: 'task', at: [700, 920], rot: -4, to: row([50, 421.3, 92.3, 11], [50, 414, 342, 24]) },
    ],
    screen: (t, ev) => [{ src: takeFrame('take-note-raw', 30), a: 1 },
      { src: takeFrame('take-note-rich', 30), a: crossAt(t, ev.firstLand, 0.25) * (1 - crossAt(t, ev.firstLeave - 0.12, 0.25)) }],
  }),
};

// L4: four typed lines, cut to cut; line 4 cuts straight back to line 1. The film is rotated so frame 0 is line 4's finished result.
const HOLDS = [36, 36, 36, 54];                                   // frames each settled result holds before its cut
const LIFT = 1.07, RADIUS = 14;
function sheetLoop() {
  const takes = [1, 2, 3, 4].map((i) => ({ dir: `take-sheet-${i}`, j: takeJson(`take-sheet-${i}`) }));
  const settle = takes.map((t) => t.j.marks.settled - t.j.marks.first_char);
  const start = [0]; settle.forEach((s, i) => start.push(start[i] + s + HOLDS[i]));
  const N = start[4];
  const offset = start[3] + settle[3] + 24;                       // cycle frame shown at film frame 0: both cards up
  const cards = [
    { take: 0, key: 'MONEY' }, { take: 1, key: 'TASK' }, { take: 2, key: 'NOTE' }, { take: 3, key: 'TASK' }, { take: 3, key: 'MONEY', delay: 4 },
  ].map((c) => {
    const t = takes[c.take], css = t.j.boxes.cards[c.key];
    const from = start[c.take] + settle[c.take] + (c.delay ?? 0), to = start[c.take + 1];
    const sp = { s: { p: 1, v: 0 } };
    const s = [...Array(to - from).keys()].map((n) => { if (n) stepSpring(sp, 's', LIFT, SPRING.snap); return sp.s.p; });
    return { ...c, css, from, to, s, box: stageBox(css), src: takeFrame(t.dir, t.j.marks.settled) };
  });
  const at = (f) => {
    const c = (f + offset) % N, i = start.findLastIndex((s, j) => j < 4 && c >= s);
    const m = takes[i].j.marks;
    return {
      screens: [{ src: takeFrame(takes[i].dir, Math.min(m.first_char + c - start[i], (m.arrow_down ?? takes[i].j.frames) - 1)), a: 1 }],
      cards: cards.map((k) => { const on = c >= k.from && c < k.to, sc = on ? k.s[c - k.from] : 1; return { on, s: sc, k: clamp((sc - 1) / (LIFT - 1)) }; }),
    };
  };
  const film = (cycle) => ((cycle - offset) % N + N) % N;
  return { N, cards, at, film, takes, start, settle, offset };
}

// ---- L1-L3 simulation, in canvas px
function simulate(def, N, w) {
  const floatP = N / FPS / 3, NC = def.chips.length;
  const fl = (i, t) => 6 * Math.sin((2 * Math.PI * t) / floatP + i);
  const out = def.chips.map(() => []), snaps = [], scatter = [];
  def.chips.forEach((c, i) => {
    const to = { x: c.to.cx, y: c.to.cy, r: 0, s: c.to.w / (w[i] - 56) };   // the chip's text becomes as wide as the text it lands on
    const snapF = Math.ceil((SNAP_T + i * def.stagger) * FPS - 1e-9);
    const fadeF = Math.ceil((SCATTER_T + (NC - 1 - i) * 0.05) * FPS - 1e-9);
    const leaveF = Math.ceil((SCATTER_T + (NC - 1 - i) * 0.05 + 0.12) * FPS - 1e-9);
    const s = { x: { p: c.at[0], v: 0 }, y: { p: c.at[1] + fl(i + 1, 0), v: 0 }, r: { p: c.rot, v: 0 }, s: { p: 1, v: 0 } };
    let arrF = null;
    for (let pass = 0; pass < 2; pass++) {                        // the second pass starts where the first ended: a seamless wrap
      arrF = null;
      for (let f = 0; f < N; f++) {
        const t = f / FPS;
        let o = 1;
        if (f < snapF || f >= leaveF) {
          stepSpring(s, 'x', c.at[0], SPRING.back); stepSpring(s, 'y', c.at[1] + fl(i + 1, t), SPRING.back);
          stepSpring(s, 'r', c.rot, SPRING.back); stepSpring(s, 's', 1, SPRING.back);
        } else if (f < fadeF) {
          for (const k of ['x', 'y', 'r', 's']) stepSpring(s, k, to[k], SPRING.snap);
          if (arrF == null && Math.hypot(s.x.p - to.x, s.y.p - to.y) <= 3) arrF = f;
          o = arrF == null ? 1 : 1 - easeOut((t - arrF / FPS) / 0.15);
        } else {                                                  // reappears on the text it landed on, then leaves
          for (const k of ['x', 'y', 'r', 's']) { s[k].p = to[k]; s[k].v = 0; }
          o = easeOut((t - fadeF / FPS) / 0.12);
        }
        if (pass === 1) out[i].push({ x: s.x.p, y: s.y.p, r: s.r.p, s: s.s.p, o: clamp(o) });
      }
    }
    if (arrF == null) throw new Error(`chip ${i + 1} never lands`);
    snaps.push({ chip: i + 1, text: c.text, start: +(snapF / FPS).toFixed(4), land: +(arrF / FPS).toFixed(4), fontAtLanding: +(40 * to.s).toFixed(1) });
    scatter.push({ chip: i + 1, leave: +(leaveF / FPS).toFixed(4) });
  });
  return { traj: out, snaps, scatter };
}

// ---- the page
// 9:16 with a cut: the phone's bottom shows, so its shadow is cast by the clipped phone as a whole (a shadow inside the clip gets hard edges)
const SHADE = TALL && !!FRAME.cut;
const mask = `linear-gradient(to bottom, transparent ${CLEAR}px, #000 ${CLEAR + 8}px)`;   // only the phone's shadow reaches this
// the rounded cut is as wide as the phone's body: opaque columns 6..906 of the 918 px png (the side buttons sit beyond, on the right)
const phoneL = TX + S * (PH_L + K * (FR.l + (FR.w * 6) / 918)), phoneR = TX + S * (PH_L + K * (FR.l + (FR.w * 907) / 918));
const clip = FRAME.cut ? `inset(${FRAME.cut}px ${Math.max(0, W - phoneR)}px 0px ${Math.max(0, phoneL)}px round 44px 44px 0px 0px)` : 'none';
const html = `<!DOCTYPE html><html><head><meta charset="utf-8">
<link href="https://fonts.googleapis.com/css2?family=DM+Sans:opsz,wght@9..40,400;9..40,600&family=Outfit:wght@600&family=Roboto:wght@400;700&family=Material+Icons+Round&display=block" rel="stylesheet">
<style>
*{margin:0;box-sizing:border-box}
html,body{width:${W}px;height:${H}px;overflow:hidden;background:#FFFFFF;font-family:"DM Sans",Roboto,sans-serif}
.i{font-family:"Material Icons Round";font-weight:normal;font-style:normal;line-height:1;display:inline-block;white-space:nowrap;font-feature-settings:'liga'}
#word{position:absolute;left:0;top:0;font:600 ${WORD.size}px/1 Outfit,sans-serif;letter-spacing:-.02em;color:#1A242E;white-space:nowrap}
#word span{color:#CC4D3C}
#fade{position:absolute;left:0;top:0;width:${W}px;height:${H}px;overflow:hidden;-webkit-mask-image:${FRAME.cut ? 'none' : mask};clip-path:${clip}}
#stage{position:absolute;left:0;top:0;width:1080px;height:1920px;transform-origin:0 0;transform:translate(${TX}px,${TY}px) scale(${S})}
#pw{position:absolute;left:0;top:0;width:1080px;height:1920px;${SHADE ? '' : `filter:drop-shadow(0 ${FRAME.cut ? 0 : 24}px 30px rgba(26,36,46,.14))`}}
#shade{position:absolute;left:0;top:0;width:${W}px;height:${H}px;filter:drop-shadow(0 24px 30px rgba(26,36,46,.14))}
.phone{position:absolute;left:${PH_L}px;top:${PH_T}px;width:750px;height:1666px;border-radius:84px;background:transparent;padding:14px;transform-origin:0 0;transform:scale(${K})}
.phone::after{content:"";position:absolute;left:${FR.l}px;top:${FR.t}px;width:${FR.w}px;height:${FR.h}px;background:url(${abs('docs/store-screenshots/device/s23_frame.png')}) 0 0/100% 100% no-repeat;z-index:10;pointer-events:none}
.scr{width:722px;height:1598px;border-radius:66px;overflow:hidden;position:relative;background:#000}
.lay{position:absolute;left:0;top:0;width:722px;height:1598px;overflow:hidden}
.lay img{position:absolute;left:0;top:70px;width:722px;height:1535px}
.sb{position:absolute;left:0;right:0;top:0;height:70px;display:flex;justify-content:space-between;align-items:center;padding:8px 56px 0;font:600 26px "DM Sans",sans-serif;z-index:8}
.sb .r{display:flex;gap:10px;align-items:center}.sb .r .i{font-size:30px}
.card{position:absolute;overflow:hidden;display:none;transform-origin:50% 50%}
.card img{position:absolute;display:block}
.chip{position:absolute;left:0;top:0;height:76px;padding:0 28px;border-radius:999px;background:#232629;box-shadow:0 14px 34px rgba(0,0,0,.20);
  font:600 40px/76px "DM Sans",sans-serif;white-space:nowrap;transform-origin:50% 50%;opacity:0}
.chip.date{background:#E8B451}
</style></head><body>
${SHADE ? '<div id="shade">' : ''}<div id="fade"><div id="stage"><div id="pw"><div class="phone"><div class="scr">
<div class="lay"><img></div><div class="lay"><img></div>
<div class="sb" id="sb"><span>12:40</span><span class="r"><span class="i">signal_cellular_alt</span><span class="i">battery_full</span></span></div>
</div></div></div><div id="cards"></div></div></div>${SHADE ? '</div>' : ''}
<div id="chips"></div>
<div id="word">typed<span>.</span></div>
<script>
const $ = (id) => document.getElementById(id);
const peso = (t) => t.replace(/\u20b1/g, '<span style="font-family:Roboto">\u20b1</span>');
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
window.init = async (chips, kinds, cards) => {
  const host = $('chips'); host.innerHTML = '';
  chips.forEach((c, i) => {
    const el = document.createElement('div');
    el.className = 'chip' + (c.kind === 'date' ? ' date' : ''); el.id = 'c' + i;
    el.style.color = kinds[c.kind]; el.innerHTML = peso(c.text);
    host.appendChild(el);
  });
  $('cards').innerHTML = '';
  for (const c of cards) {
    const el = document.createElement('div'), img = document.createElement('img');
    el.className = 'card';
    el.style.cssText = 'left:' + (c.box.cx - c.box.w / 2) + 'px;top:' + (c.box.cy - c.box.h / 2) + 'px;width:' + c.box.w + 'px;height:' + c.box.h + 'px;border-radius:' + c.radius + 'px';
    img.src = c.src;
    img.style.cssText = 'left:' + (-c.css[0] * c.px) + 'px;top:' + (-c.css[1] * c.px) + 'px;width:' + (412 * c.px) + 'px;height:' + (876 * c.px) + 'px';
    el.appendChild(img); $('cards').appendChild(el);
    await img.decode();
  }
  return chips.map((c, i) => $('c' + i).offsetWidth);
};
// the wordmark's ink centre at (540, ${WORD.y}); returns its ink box
window.initWord = async () => {
  await document.fonts.load('600 ${WORD.size}px Outfit');
  const el = $('word'), c2 = document.createElement('canvas').getContext('2d');
  c2.font = '600 ${WORD.size}px Outfit'; c2.letterSpacing = '${-0.02 * WORD.size}px';
  const m = c2.measureText('typed.');
  const base = (${WORD.size} - (m.fontBoundingBoxAscent + m.fontBoundingBoxDescent)) / 2 + m.fontBoundingBoxAscent;
  const x = (-m.actualBoundingBoxLeft + m.actualBoundingBoxRight) / 2, y = base + (m.actualBoundingBoxDescent - m.actualBoundingBoxAscent) / 2;
  el.style.left = (540 - x) + 'px'; el.style.top = (${WORD.y} - y) + 'px';
  return { top: ${WORD.y} - y + base - m.actualBoundingBoxAscent, bottom: ${WORD.y} - y + base + m.actualBoundingBoxDescent };
};
window.render = async (st) => {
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
  document.querySelectorAll('.card').forEach((el, i) => {
    const c = st.cards[i];
    el.style.display = c.on ? 'block' : 'none';
    el.style.transform = 'scale(' + c.s + ')';
    el.style.boxShadow = '0 ' + 10 * c.k + 'px ' + 26 * c.k + 'px rgba(0,0,0,' + 0.6 * c.k + '), 0 0 0 ' + c.k + 'px rgba(255,255,255,' + 0.07 * c.k + ')';
  });
  st.chips.forEach((c, i) => {
    const el = $('c' + i);
    el.style.opacity = c.o;
    el.style.transform = 'translate(' + (c.x - c.w / 2) + 'px,' + (c.y - 38) + 'px) rotate(' + c.r + 'deg) scale(' + c.s + ')';
  });
};
</script></body></html>`;

// ---- run
fs.mkdirSync(OUT, { recursive: true });
const sheet = L === 'L4' ? sheetLoop() : null;
const def = sheet ? { chips: [] } : SNAPS[L]();
def.chips.forEach((c) => { c.at = TALL && c.tall ? c.tall : place(c.at); });   // tall: only where the mapped spot covered something
const N = sheet ? sheet.N : Math.round(SNAP_LEN * FPS);
const liftCards = sheet ? sheet.cards.map((c) => ({ ...c, radius: RADIUS }))
  : def.lift ? [{ ...def.lift, box: stageBox(def.lift.css) }] : [];
// L2's lift: up, hold, back down (s = scale per frame)
const liftS = (() => {
  if (!def.lift) return null;
  const sp = { s: { p: 1, v: 0 } };
  return [...Array(N).keys()].map((f) => { const t = f / FPS; if (t > def.lift.up) stepSpring(sp, 's', t < def.lift.down ? LIFT : 1, SPRING.snap); return sp.s.p; });
})();
if (liftS && Math.abs(liftS[Math.round(def.lift.off * FPS)] - 1) > 0.002) throw new Error('the lifted card is not back down when it is removed');
const liftAt = (f) => {
  if (!def.lift) return [];
  const t = f / FPS, on = t > def.lift.up && t < def.lift.off, s = on ? liftS[f] : 1;
  return [{ on, s, k: clamp((s - 1) / (LIFT - 1)) }];
};
const browser = await chromium.launch({ args: ['--allow-file-access-from-files'] });
const page = await browser.newPage({ viewport: { width: W, height: H } });
fs.writeFileSync(`${OUT}/page.html`, html);
await page.goto(abs(`${OUT}/page.html`), { waitUntil: 'networkidle' });
await page.evaluate(() => document.fonts.ready);
const init = () => page.evaluate(([c, k, d]) => window.init(c, k, d), [def.chips.map(({ text, kind }) => ({ text, kind })), KIND,
  liftCards.map((c) => ({ box: c.box, css: c.css, src: c.src, px: PX, radius: c.radius * PX }))]);
await init();
await page.evaluate(() => document.fonts.ready);   // the Roboto peso glyph loads only once a chip uses it
await page.waitForTimeout(500);
const word = await page.evaluate(() => window.initWord());
await page.evaluate(() => document.fonts.ready);
const wh = await init();

const sim = sheet ? null : simulate(def, N, wh);
const ev = sim && { firstLand: Math.min(...sim.snaps.map((x) => x.land)), firstLeave: Math.min(...sim.scatter.map((x) => x.leave)) };
const stateAt = (f) => sheet ? { ...sheet.at(f), chips: [] }
  : { screens: def.screen(f / FPS, ev), cards: liftAt(f), chips: def.chips.map((_, i) => ({ ...sim.traj[i][f], w: wh[i] })) };

// ---- the clearance under the wordmark: the highest chip over every frame; cards; the phone (its mask is empty above its first stop)
const chipBox = (c, w) => {
  const th = (c.r * Math.PI) / 180, cs = Math.abs(Math.cos(th)), sn = Math.abs(Math.sin(th));
  const hw = (w * c.s * cs + 76 * c.s * sn) / 2, hh = (w * c.s * sn + 76 * c.s * cs) / 2;
  return [c.x - hw, c.y - hh, 2 * hw, 2 * hh];
};
let chipTop = 1e9, chipEdge = 1e9, cardTop = 1e9;
for (let f = 0; f < N; f++) {
  const st = stateAt(f);
  st.chips.forEach((c) => { if (c.o < 0.01) return; const b = chipBox(c, c.w); chipTop = Math.min(chipTop, b[1]); chipEdge = Math.min(chipEdge, b[0], W - b[0] - b[2], H - b[1] - b[3]); });
  st.cards.forEach((c, i) => { if (c.on) cardTop = Math.min(cardTop, xywh(toCanvas(liftCards[i].box), c.s)[1]); });
}
const phoneFrom = FRAME.cut ?? FRAME.at[1] + (PHONE_TOP - FRAME.at[0]) * FRAME.k;
const highest = Math.min(phoneFrom, chipTop, cardTop);
if (highest < CLEAR - 0.01) throw new Error(`something comes above y ${CLEAR}: ${highest.toFixed(1)}`);
// 9:16: the phone starts below y 320 and no chip or lifted card goes under the player's buttons at y 1600
let lowest = 0;
for (let f = 0; f < N; f++) {
  const st = stateAt(f);
  st.chips.forEach((c) => { if (c.o < 0.01) return; const b = chipBox(c, c.w); lowest = Math.max(lowest, b[1] + b[3]); });
  st.cards.forEach((c, i) => { if (c.on) { const b = xywh(toCanvas(liftCards[i].box), c.s); lowest = Math.max(lowest, b[1] + b[3]); } });
}
if (TALL && (phoneFrom < 320 || lowest > 1600)) throw new Error(`outside the tall safe area: phone from ${phoneFrom}, lowest chip or card ${lowest}`);
// where the chips rest (frame 0), each is wholly on the phone or wholly off it
stateAt(0).chips.forEach((c, i) => {
  const [x, y, w, h] = chipBox(c, c.w), top = FRAME.cut ?? FRAME.at[1] + (PHONE_TOP - FRAME.at[0]) * FRAME.k;
  const on = x >= phoneL + 4 && x + w <= phoneR - 4 && y >= top + 4, off = x + w <= phoneL - 8 || x >= phoneR + 8 || y + h <= top - 8;
  if (!on && !off) throw new Error(`chip ${i + 1} rests on the phone's edge: ${[x, y, w, h].map(Math.round)} vs ${[phoneL, top, phoneR].map(Math.round)}`);
});
if (chipEdge < 20) throw new Error('a chip is within 20 px of the canvas edge: ' + chipEdge.toFixed(1));

const r4 = (v) => +v.toFixed(4), sec = (f) => r4(f / FPS);
const info = {
  loop: `X-${L}`, ...(TALL ? { tall: true, lowestChipOrCard: +lowest.toFixed(1) } : {}), frames: N, length: sec(N), framing: { canvasPxPerCssPx: FRAME.k, roundedCut: FRAME.cut ?? null, phoneBodyX: [+phoneL.toFixed(1), +phoneR.toFixed(1)] },
  wordmarkInk: { top: +word.top.toFixed(1), bottom: +word.bottom.toFixed(1) }, highestOther: +highest.toFixed(1), clearanceBelowWordmarkPx: +(highest - word.bottom).toFixed(1),
  ...(sheet ? {
    lines: sheet.takes.map((t, i) => ({ typed: t.j.typed, cutInAt: sec(sheet.film(sheet.start[i])), settlesAt: sec(sheet.film(sheet.start[i] + sheet.settle[i])), holds: sec(HOLDS[i]) })),
    lifts: sheet.cards.map((c) => ({ key: c.key, take: c.take + 1, at: sec(sheet.film(c.from)) })),
  } : {
    ...(def.lift ? { lift: { up: def.lift.up, down: def.lift.down } } : {}),
    snaps: sim.snaps, scatter: sim.scatter, settledHoldSeconds: r4(SCATTER_T - (Math.max(...sim.snaps.map((x) => x.land)) + 0.15)),
  }),
};
fs.writeFileSync(`${OUT}/events.json`, JSON.stringify(info, null, 1));

const dir = ONLY ? `${OUT}/stills` : `${OUT}/frames`;
fs.rmSync(dir, { recursive: true, force: true });
fs.mkdirSync(dir, { recursive: true });
const list = ONLY ? ONLY.map((s) => Math.min(N - 1, Math.round(s * FPS))) : [...Array(N).keys()];
for (const f of list) {
  await page.evaluate((x) => window.render(x), stateAt(f));
  await page.screenshot({ path: `${dir}/${ONLY ? `t${(f / FPS).toFixed(2)}` : String(f).padStart(5, '0')}.jpg`, type: 'jpeg', quality: 92 });
  if (!ONLY && f % 60 === 0) process.stdout.write(`${f}/${N} `);
}
await browser.close();
console.log(JSON.stringify(info));

if (!ONLY) {
  fs.mkdirSync(path.dirname(FINAL), { recursive: true });
  const enc = spawnSync('ffmpeg', ['-hide_banner', '-loglevel', 'error', '-y', '-framerate', String(FPS), '-i', `${OUT}/frames/%05d.jpg`,
    '-vf', 'scale=in_range=full:out_range=limited,format=yuv420p', '-c:v', 'libx264', '-preset', 'slow', '-crf', '17', '-color_range', 'tv', '-r', String(FPS), '-an', '-movflags', '+faststart', FINAL], { stdio: 'inherit' });
  if (enc.status !== 0) process.exit(1);
  console.log(FINAL);
}
