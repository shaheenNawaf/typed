// Loop L4 "type anything", new typing sheet (RUNBOOK-type.md, Revision 4): four typed lines from the real app; when a line's
// result settles, the app's own card lifts off the phone. No chips, no badges. From loop_type.mjs.
//
//   node tool/launch_video/loop_sheet.mjs                all frames -> build/launch_video/loops/L4b/frames, then a silent video.mp4
//   ONLY=0,1.2,3 node tool/launch_video/loop_sheet.mjs   those seconds only -> build/launch_video/loops/L4b/stills + sheet.jpg, sheet360.jpg
//
// Also writes L4b/events.json.

import { createRequire } from 'module';
import { spawnSync } from 'child_process';
import fs from 'fs';
import path from 'path';
import { pathToFileURL } from 'url';

const require = createRequire(import.meta.url);
const { chromium } = require(process.env.APPDATA + '/npm/node_modules/playwright');

const L = 'L4b';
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

// ---- the takes (R4.1). Each line's first character lands on its beat (takes 2-4 are hard cuts); the take plays at 1x.
const TAKES = [1, 2, 3, 4].map((i) => ({ dir: `${LB}/take-sheet-${i}`, j: JSON.parse(fs.readFileSync(`${LB}/take-sheet-${i}/take.json`, 'utf8')) }));
const START_B = [1.5, 4, 6.75, 9.25];
const START = START_B.map(beatF);
const LASTF = TAKES.map((t) => (t.j.marks.arrow_down ?? t.j.frames) - 1);        // take 4: never into the save
const takeAt = (f) => {
  const i = Math.max(0, START.findLastIndex((s) => f >= s));
  return { i, n: Math.max(0, Math.min(LASTF[i], TAKES[i].j.marks.first_char + f - START[i])) };
};
const takeFrame = (dir, n) => abs(`${dir}/f${String(n).padStart(5, '0')}.jpg`);
const SETTLE = TAKES.map((t, i) => START[i] + t.j.marks.settled - t.j.marks.first_char);   // film frames
const CSS = 3;
const cssBox = ([x, y, w, h]) => boxToCanvas([x * CSS, y * CSS, w * CSS, h * CSS]);
const PX = cssBox([0, 0, 1, 1]).w;                    // stage px per css px

// ---- camera: one still aim. css x 206 (the sheet's middle) at canvas x 540; the phone's outer bottom edge at canvas y BOTTOM.
// The runbook says 1400, but that puts take 4's header line at y 380, above the 1:1 crop (420), so it sits 60 px lower.
const CAM = 2.0, BOTTOM = 1460;
const Q = { cx: cssBox([206, 0, 0, 0]).cx, cy: PH_T + K * (FR.t + (FR.h * 1904) / 1909) };
const F = { x: (CAM * Q.cx - 540) / (CAM - 1), y: (CAM * Q.cy - BOTTOM) / (CAM - 1) };

// ---- card lifts: a crop of the real card from the take's settled frame, laid over the card, springs from 1 to LIFT
const LIFT = 1.07, RADIUS = 14;
const CARDS = [
  { text: 'Grab', take: 0, key: 'MONEY' },
  { text: 'Dentist', take: 1, key: 'TASK' },
  { text: 'gift idea: film camera', take: 2, key: 'NOTE' },
  { text: 'Call mama', take: 3, key: 'TASK' },
  { text: 'Lunch', take: 3, key: 'MONEY', delay: 0.12 },
].map((c) => {
  const t = TAKES[c.take], css = t.j.boxes.cards[c.key];
  return { ...c, css, box: cssBox(css), src: takeFrame(t.dir, t.j.marks.settled),
    from: SETTLE[c.take] + Math.ceil((c.delay ?? 0) * FPS - 1e-9), to: START[c.take + 1] ?? N };   // up until the cut; take 4's leave with the phone
});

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
.card{position:absolute;left:0;top:0;overflow:hidden;display:none;transform-origin:50% 50%}
.card img{position:absolute;display:block}
</style></head><body>
<div id="intro"><div id="stage"><div id="pw"><div class="phone"><div class="scr">
<div class="lay"><img></div>
<div class="sb" id="sb"><span>12:40</span><span class="r"><span class="i">signal_cellular_alt</span><span class="i">battery_full</span></span></div>
</div></div></div><div id="chips"></div></div></div>
<div id="logo">typed<span>.</span></div>
<script>
const $ = (id) => document.getElementById(id);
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
window.init = async (cards) => {
  for (const c of cards) {
    const el = document.createElement('div'), img = document.createElement('img');
    el.className = 'card';
    el.style.cssText = 'left:' + (c.box.cx - c.box.w / 2) + 'px;top:' + (c.box.cy - c.box.h / 2) + 'px;width:' + c.box.w + 'px;height:' + c.box.h + 'px;border-radius:' + c.radius + 'px';
    img.src = c.src;
    img.style.cssText = 'left:' + (-c.css[0] * c.px) + 'px;top:' + (-c.css[1] * c.px) + 'px;width:' + (412 * c.px) + 'px;height:' + (876 * c.px) + 'px';
    el.appendChild(img); $('chips').appendChild(el);
    await img.decode();
  }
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
  return [...document.querySelectorAll('.card')].map((el, i) => {
    const c = st.cards[i];
    el.style.display = c.on ? 'block' : 'none';
    el.style.transform = 'scale(' + c.s + ')';
    el.style.boxShadow = '0 ' + 10 * c.k + 'px ' + 26 * c.k + 'px rgba(0,0,0,' + 0.6 * c.k + '), 0 0 0 ' + c.k + 'px rgba(255,255,255,' + 0.07 * c.k + ')';
    const r = el.getBoundingClientRect();
    return [r.left, r.top, r.width, r.height];
  });
};
</script></body></html>`;

// ---- simulation (Node; the page only draws)
const SPRING = { snap: { z: 0.8, k: 380 } };
function stepSpring(st, key, target, sp) {            // st[key] = {p, v}
  const c = 2 * sp.z * Math.sqrt(sp.k), dt = 1 / 600;
  for (let n = 0; n < 20; n++) { const a = sp.k * (target - st[key].p) - c * st[key].v; st[key].v += a * dt; st[key].p += st[key].v * dt; }
}
const traj = CARDS.map((c) => {
  const S = { s: { p: 1, v: 0 } };
  return [...Array(N).keys()].map((f) => {
    if (f > c.from && f < c.to) stepSpring(S, 's', LIFT, SPRING.snap);
    return { on: f >= c.from && f < c.to, s: S.s.p, k: clamp((S.s.p - 1) / (LIFT - 1)) };
  });
});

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
// a stage box (centre + size), scaled about its centre by s, on the canvas: [x, y, w, h]
function onCanvas(b, f, s = 1) {
  const S = camS(f / FPS), si = introAt(f / FPS).s;
  const cx = 540 + si * (F.x + S * (b.cx - F.x) - 540), cy = 960 + si * (F.y + S * (b.cy - F.y) - 960);
  const w = b.w * s * S * si, h = b.h * s * S * si;
  return [cx - w / 2, cy - h / 2, w, h];
}
const hit = (a, b) => a[0] < b[0] + b[2] && b[0] < a[0] + a[2] && a[1] < b[1] + b[3] && b[1] < a[1] + a[3];

// ---- run
fs.mkdirSync(OUT, { recursive: true });
const ONLY = process.env.ONLY ? process.env.ONLY.split(',').map(Number) : null;
const browser = await chromium.launch({ args: ['--allow-file-access-from-files'] });
const page = await browser.newPage({ viewport: { width: W, height: H } });
fs.writeFileSync(`${OUT}/page.html`, html);
await page.goto(abs(`${OUT}/page.html`), { waitUntil: 'networkidle' });
await page.evaluate(() => document.fonts.ready);
await page.evaluate(() => window.initLogo());
await page.evaluate((c) => window.init(c), CARDS.map((c) => ({ box: c.box, css: c.css, src: c.src, px: PX, radius: RADIUS * PX })));
await page.evaluate(() => document.fonts.ready);

const stateAt = (f) => {
  const { i, n } = takeAt(f);
  return { cam: { s: camS(f / FPS), fx: F.x, fy: F.y }, logo: logoAt[f], intro: introAt(f / FPS), src: takeFrame(TAKES[i].dir, n), cards: traj.map((t) => t[f]) };
};

// ---- asserts and reports
const r4 = (v) => +v.toFixed(4), r1 = (b) => b.map((v) => +v.toFixed(1));
const LOGO = { outStart: r4(0.5 * P), outEnd: r4(1.0 * P), phoneIn: [r4(0.7 * P), r4(1.5 * P)], phoneOut: [r4(13.5 * P), r4(14.2 * P)], inStart: r4(13.85 * P) };
if (N !== 274) throw new Error('expected 274 frames, got ' + N);
for (const f of [0, N - 1]) {   // frames 0 and 273 show only the logo
  if (introAt(f / FPS).o !== 0) throw new Error(`frame ${f}: intro opacity ${introAt(f / FPS).o}`);
  if (logoAt[f].o !== 1) throw new Error(`frame ${f}: logo opacity ${logoAt[f].o}`);
  if (Math.abs(logoAt[f].s - 1) > 0.002) throw new Error(`frame ${f}: logo scale ${logoAt[f].s}`);
}
// every settled take: header, words, cards, bottom row inside the canvas and the 1:1 crop (lifted cards too), from settled to cut / pull-back
const END = [START[1], START[2], START[3], Math.floor(13.3 * P * FPS)];
const inside = { minX: 1e9, maxX: -1e9, minY: 1e9, maxY: -1e9 };
TAKES.forEach((t, i) => {
  const b = t.j.boxes;
  const parts = { header: b.header, words: b.words, bottomRow: b.bottom_row, bottomRowInk: b.bottom_row_ink, ...b.section_labels, ...b.cards };
  for (let f = SETTLE[i]; f < END[i]; f++) {
    const boxes = Object.entries(parts).map(([k, v]) => [k, onCanvas(cssBox(v), f)]);
    const lifted = CARDS.map((c, j) => [c, j]).filter(([c, j]) => c.take === i && traj[j][f].on).map(([c, j]) => [c.text, onCanvas(c.box, f, traj[j][f].s), c.key]);
    for (const [k, x] of [...boxes, ...lifted]) {
      inside.minX = Math.min(inside.minX, x[0]); inside.maxX = Math.max(inside.maxX, x[0] + x[2]); inside.minY = Math.min(inside.minY, x[1]); inside.maxY = Math.max(inside.maxY, x[1] + x[3]);
      if (x[0] < 0 || x[0] + x[2] > W || x[1] < 420 || x[1] + x[3] > 1500) throw new Error(`take ${i + 1} frame ${f}: ${k} outside: ${r1(x)}`);
    }
    for (const [name, x, key] of lifted) for (const [k, y] of boxes) if (k !== key && hit(x, y)) throw new Error(`take ${i + 1} frame ${f}: lifted ${name} covers ${k}`);
    for (let a = 0; a < lifted.length; a++) for (let c = a + 1; c < lifted.length; c++) if (hit(lifted[a][1], lifted[c][1])) throw new Error(`frame ${f}: lifted cards overlap`);
  }
});
const cuts = START.slice(1).map((f) => r4(f / FPS));
const settles = SETTLE.map((f) => r4(f / FPS));
const lifts = CARDS.map((c) => ({ text: c.text, at: r4(c.from / FPS), box: r1(onCanvas(c.box, c.from, LIFT)) }));
fs.writeFileSync(`${OUT}/events.json`, JSON.stringify({ loop: L, length: r4(LEN), frames: N, logo: LOGO, cuts, settles, lifts }, null, 1));

const dir = ONLY ? `${OUT}/stills` : `${OUT}/frames`;
fs.rmSync(dir, { recursive: true, force: true });
fs.mkdirSync(dir, { recursive: true });
const list = ONLY ? ONLY.map((s) => Math.min(N - 1, Math.round(s * FPS))) : [...Array(N).keys()];
let pageDiff = 0;
for (let k = 0; k < list.length; k++) {
  const f = list[k], st = stateAt(f);
  const r = await page.evaluate((x) => window.render(x), st);
  r.forEach((b, i) => { if (!st.cards[i].on) return; const a = onCanvas(CARDS[i].box, f, st.cards[i].s); pageDiff = Math.max(pageDiff, ...b.map((v, j) => Math.abs(v - a[j]))); });
  const name = ONLY ? `t${(f / FPS).toFixed(2)}.jpg` : `${String(f).padStart(5, '0')}.jpg`;
  await page.screenshot({ path: `${dir}/${name}`, type: 'jpeg', quality: 92 });
  if (!ONLY && f % 60 === 0) process.stdout.write(`${f}/${N} `);
}
await browser.close();
if (pageDiff > 1) throw new Error('page boxes differ from analytic by ' + pageDiff.toFixed(2));

const hold = SETTLE.map((f, i) => r4(((START[i + 1] ?? 13.3 * P * FPS) - f) / FPS));
console.log(JSON.stringify({ frames: N, CAM, F: { x: r4(F.x), y: r4(F.y) }, bottomEdge: BOTTOM, takeStartFrames: START, cuts, settles, holdFromSettleToCutOrPullBack: hold, lifts, inside: Object.fromEntries(Object.entries(inside).map(([k, v]) => [k, +v.toFixed(1)])), pxPerCss: r4(PX * CAM), pageVsAnalyticBoxDiffPx: +pageDiff.toFixed(2), logoEndScale: logoAt[N - 1].s }, null, 1));

if (ONLY) {
  const py = `import sys\nfrom PIL import Image, ImageDraw\nd=sys.argv[1];fs=sys.argv[2:]\nfor name,W,H,C in (('sheet.jpg',540,960,5),('sheet360.jpg',360,640,5)):\n    sh=Image.new('RGB',((W+10)*C,(H+10)*((len(fs)+C-1)//C)),(200,0,0))\n    for i,f in enumerate(fs):\n        im=Image.open(f).convert('RGB').resize((W,H),Image.LANCZOS)\n        ImageDraw.Draw(im).text((6,6),f.split('/')[-1],fill=(255,0,0))\n        sh.paste(im,((i%C)*(W+10),(i//C)*(H+10)))\n    sh.save(d+'/'+name,quality=92)\n`;
  const r = spawnSync('python', ['-c', py, dir, ...list.map((f) => `${dir}/t${(f / FPS).toFixed(2)}.jpg`)], { stdio: 'inherit' });
  if (r.status !== 0) process.exit(1);
} else {
  const enc = spawnSync('ffmpeg', ['-hide_banner', '-loglevel', 'error', '-y', '-framerate', String(FPS), '-i', `${OUT}/frames/%05d.jpg`,
    '-c:v', 'libx264', '-preset', 'slow', '-crf', '17', '-pix_fmt', 'yuv420p', '-r', String(FPS), '-an', '-movflags', '+faststart', `${OUT}/video.mp4`], { stdio: 'inherit' });
  if (enc.status !== 0) process.exit(1);
  console.log(`${OUT}/video.mp4`);
}
