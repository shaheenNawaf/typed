// L5 "on-device" (RUNBOOK-x.md, L5.2): the real app's voice sheet in airplane mode -- the memo is spoken, the plain draft shows
// "Refining...", then the on-device model's to-do list. The model's answer is the shipped model's real output, replayed (take-llm).
//
//   node tool/launch_video/loop_llm.mjs         9:16, 20 beats -> build/launch_video/loops/L5/
//   X=1 node tool/launch_video/loop_llm.mjs     the square, silent X cut -> build/launch_video/loops/x/L5/ (also: x_loops.mjs L5)
//   TALL=1 node tool/launch_video/loop_llm.mjs  the X story at 9:16 (X2) -> build/launch_video/loops/x916/L5/
//   ONLY=1.7,4.6 ...                            those seconds only -> <work folder>/stills/
//
// Without ONLY it renders all frames and the silent video (the X one straight to its final path), plus events.json.

import { createRequire } from 'module';
import { spawnSync } from 'child_process';
import fs from 'fs';
import path from 'path';
import { pathToFileURL } from 'url';

const require = createRequire(import.meta.url);
const { chromium } = require(process.env.APPDATA + '/npm/node_modules/playwright');

const TALL = !!process.env.TALL;                                   // X2: the X story (timings, loop, fixed wordmark) composed for 9:16
const XV = !!process.env.X || TALL;
const ONLY = process.env.ONLY ? process.env.ONLY.split(',').map(Number) : null;
const B = 'build/launch_video';
const LB = `${B}/loops`;
const OUT = TALL ? `${LB}/x916/L5` : XV ? `${LB}/x/L5` : `${LB}/L5`;
const FINAL = XV ? `docs/launch-video/renders/v3/x/typed-x-L5-on-device${TALL ? '-916' : ''}.mp4` : `${OUT}/video.mp4`;
const FPS = 30, W = 1080, H = XV && !TALL ? 1080 : 1920;
const WORD = TALL ? { size: 84, y: 210 } : XV ? { size: 64, y: 92 } : { size: 200, y: 960 };
const abs = (p) => pathToFileURL(path.resolve(p)).href;
const clamp = (x) => Math.max(0, Math.min(1, x));
const P = JSON.parse(fs.readFileSync(`${B}/beats.json`, 'utf8'))['checked-off'].period;
const b = (n) => Math.round(n * P * FPS);                          // beat -> frame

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
const PH_L = 540 - K * (FR.l + FR.w / 2), PH_T = 960 - K * (FR.t + FR.h / 2);   // the phone's 1080x1920 layout ("stage" px)
// image px (u, v of the 1236x2628 screen) -> canvas, through the same fit the screen image uses
const toCanvas = (u, v) => ({ x: PH_L + K * (14 + (u * 722) / SCREEN_W), y: PH_T + K * (84 + (v * 1535) / SCREEN_H) });
const boxToCanvas = ([x, y, w, h]) => { const a = toCanvas(x, y), b = toCanvas(x + w, y + h); return { cx: (a.x + b.x) / 2, cy: (a.y + b.y) / 2, w: b.x - a.x, h: b.y - a.y }; };
const SCR_CENTER = { x: PH_L + K * (14 + 361), y: PH_T + K * (14 + 1598 / 2) };

// ---- the take and the timeline
const TAKE = `${LB}/take-llm`;
const TJ = JSON.parse(fs.readFileSync(`${TAKE}/take.json`, 'utf8'));
const takeFrame = (n) => abs(`${TAKE}/f${String(n).padStart(5, '0')}.jpg`);
const PX = (K * 722 * 3) / 1236;                                   // stage px per css px
const stageX = (x) => PH_L + K * 14 + x * PX;
const stageY = (y) => PH_T + K * 84 + (y * 3 * K * 1535) / 2628;
const stageBox = ([x, y, w, h]) => ({ cx: stageX(x + w / 2), cy: stageY(y + h / 2), w: w * PX, h: stageY(y + h) - stageY(y) });
const edgeCss = (row) => (PH_T + K * (FR.t + (FR.h * row) / 1909) - stageY(0)) / (stageY(1) - stageY(0));

// The sentence is complete (with "again") from take f278, not f270; f304-309 show two screens at once and are never used.
const SAY0 = 59, SAY1 = 278, LAST_LISTEN = 303, DRAFT0 = 310, DRAFT1 = 344, RES0 = 346, SETTLED = TJ.marks.settled, END_TAKE = TJ.frames - 1;
// film frames: [memo starts, memo ends, cut to draft, the model's result]; X is timed for reading, not to the beat
const T = XV ? { say: 0, full: 90, draft: 126, result: 171, n: 276 } : { say: b(1.5), full: b(7), draft: b(8.5), result: b(11), n: Math.round(20 * P * FPS) };
const N = T.n, LEN = N / FPS;
const OFFSET = XV ? T.result + 45 : 0;                             // X: frame 0 is the finished result; the loop runs round
const cyc = (f) => (f + OFFSET) % N;                               // film frame -> story frame
const film = (c) => (c - OFFSET + N) % N;
const takeAt = (c) => {
  if (c < T.say) return SAY0;
  if (c < T.full) return Math.round(SAY0 + ((c - T.say) / (T.full - T.say)) * (SAY1 - SAY0));
  if (c < T.draft) return Math.min(LAST_LISTEN, SAY1 + c - T.full);
  if (c < T.result) return Math.round(DRAFT0 + ((c - T.draft) / (T.result - 1 - T.draft)) * (DRAFT1 - DRAFT0));
  return Math.min(END_TAKE, RES0 + c - T.result);
};

// ---- framing: k = canvas px per css px, css y `css` at canvas y `y`, css x 206 at canvas x 540. A = the words, B = the draft, C = the result.
const view = (k, css, y) => { const s = k / PX; return { s, tx: 540 - s * stageX(206), ty: y - s * stageY(css) }; };
const BOT = edgeCss(1904);
// TALL: one still framing for all states, the phone's bottom edge at y 1800. 2.23x puts the top cut at css y 235: below the date
// strip, above the per-day card and the result sheet (css y 241), so nothing is sliced
const TALLV = view(2.23, edgeCss(1904), 1800);
const VIEW = TALL ? { A: TALLV, B: TALLV, C: TALLV } : XV ? { A: view(2.0, BOT, 1060), B: view(2.0, BOT, 1060), C: view(2.0, 668, 1080) }
  : { A: view(2.2, 700, 1050), B: view(2.2, 650, 960), C: view(2.2, 470, 1040) };
const WIDE = { s: 1, tx: 0, ty: 0 };
const mix = (p, q, e) => ({ s: p.s + (q.s - p.s) * e, tx: p.tx + (q.tx - p.tx) * e, ty: p.ty + (q.ty - p.ty) * e });
const uu = (t, a, d) => clamp((t - a) / d);
const camAt = (f) => {
  const c = cyc(f), t = f / FPS;
  if (XV) return c < T.result ? VIEW.A : VIEW.C;          // a cut, so the tasks pop in already framed
  if (t >= 17.3 * P) return mix(VIEW.C, WIDE, easeIO(uu(t, 17.3 * P, 0.9 * P)));
  if (f >= T.result) return VIEW.C;                                // a cut too: the sheet never slides under the pill
  if (f >= T.draft) return VIEW.B;                                 // moves with the hard cut
  return mix(WIDE, VIEW.A, easeIO(uu(t, 1.2 * P, 1.2 * P)));
};

// ---- springs
const SPRING = { snap: { z: 0.8, k: 380 } };
function stepSpring(st, key, target, sp) {
  const c = 2 * sp.z * Math.sqrt(sp.k), dt = 1 / 600;
  for (let n = 0; n < 20; n++) { const a = sp.k * (target - st[key].p) - c * st[key].v; st[key].v += a * dt; st[key].p += st[key].v * dt; }
}
// ---- the lifts: crops of the app's own badge and line, sprung up from where they sit
const RADIUS = 8;
const LIFTS = [
  { key: 'onThisPhone', text: 'On this phone', css: TJ.boxes.listening.badge_on_this_phone, to: 1.25, src: takeFrame(LAST_LISTEN), from: T.full, until: T.draft },
  { key: 'shaped', light: true, text: 'Shaped on this device', css: [257, 275.5, 141, 23], to: 1.2, src: takeFrame(END_TAKE), from: XV ? T.result + 20 : b(11.9), until: N },
].map((c) => {
  const sp = { s: { p: 1, v: 0 } };
  const s = [...Array(c.until - c.from).keys()].map((n) => { if (n) stepSpring(sp, 's', c.to, SPRING.snap); return sp.s.p; });
  return { ...c, s, box: stageBox(c.css) };
});

// ---- the airplane pill: on screen to the end.
// 9:16: its centre springs to its next place just BEFORE each cut, so it is already there when the new framing arrives.
// X (L5.3b): it never slides over text -- it changes place on the cut itself, with a small settle. On the result it sits on the
// title row, right of "To-do — Dec 11", its right edge level with the task cards'.
const viewAt = (c) => (c < T.draft ? VIEW.A : c < T.result ? VIEW.B : VIEW.C);
const canvasY = (v, css) => v.ty + v.s * stageY(css);
const SHEET = { listen: 595, draft: 548, result: 241 };            // css y of the sheet's top
const ABOVE = TALL ? 58 : 55;                                      // half the pill (43) + 12 px (TALL: 15, the settle grows it 2 px)
const CARD_R = 392, TITLE_Y = 337.4, X_SIZE = 0.92;                // X: at full size (460 px) it would touch the title
const SPOT = {
  listen: { y: TALL ? canvasY(VIEW.A, SHEET.listen) - ABOVE : canvasY(VIEW.A, 573) },
  draft: { y: canvasY(VIEW.B, SHEET.draft) - ABOVE },
  result: { y: XV ? canvasY(VIEW.C, TITLE_Y) : canvasY(VIEW.C, SHEET.result) - ABOVE },
};
const LEAD = XV ? 0 : 7;
const MOVES = [...(XV ? [{ at: 0, to: 'listen' }] : []), { at: T.draft - LEAD, to: 'draft' }, { at: T.result - LEAD, to: 'result' }];
const PILLPOS = (() => {                                           // per story frame
  if (XV) return [...Array(N).keys()].map((c) => {
    const to = c < T.draft ? 'listen' : c < T.result ? 'draft' : 'result';
    const since = c - (to === 'listen' ? 0 : to === 'draft' ? T.draft : T.result);
    return { y: SPOT[to].y, right: to === 'result', settle: 1 + 0.04 * (1 - easeOut(clamp(since / (0.2 * FPS)))) };
  });
  const st = { y: { p: SPOT.listen.y, v: 0 } };
  let to = 'listen';
  return [...Array(N).keys()].map((c) => {
    to = MOVES.find((m) => m.at === c)?.to ?? to;
    stepSpring(st, 'y', SPOT[to].y, SPRING.snap);
    return { y: st.y.p, right: false, settle: 1 };
  });
})();
const PK = XV && !TALL ? X_SIZE : 1;
const PILL = { scale: PK / VIEW.A.s, from: XV ? 0 : b(1) };         // X: always there; 9:16: pops in once
const back3 = (p) => { const s = 1.70158, q = p - 1; return 1 + (s + 1) * q * q * q + s * q * q; };
const pillAt = (c) => (c < PILL.from ? null : { k: XV ? 1 : clamp((c - PILL.from) / (0.3 * FPS)), ...PILLPOS[c] });

// X: the phone ends under the wordmark in a rounded cut, as wide as its body (opaque columns 6..906 of the 918 px frame png)
const phoneEdge = (col) => VIEW.A.tx + VIEW.A.s * (PH_L + K * (FR.l + (FR.w * col) / 918));
const CUT_Y = TALL ? 330 : 186;
const CLIP = XV ? `inset(${CUT_Y}px ${W - phoneEdge(907)}px 0px ${phoneEdge(6)}px round 44px 44px 0px 0px)` : 'none';

// ---- the page
const html = `<!DOCTYPE html><html><head><meta charset="utf-8">
<link href="https://fonts.googleapis.com/css2?family=DM+Sans:opsz,wght@9..40,400;9..40,600&family=Outfit:wght@600&family=Roboto:wght@400;700&family=Material+Icons+Round&display=block" rel="stylesheet">
<style>
*{margin:0;box-sizing:border-box}
html,body{width:${W}px;height:${H}px;overflow:hidden;background:#FFFFFF;font-family:"DM Sans",Roboto,sans-serif}
.i{font-family:"Material Icons Round";font-weight:normal;font-style:normal;line-height:1;display:inline-block;white-space:nowrap;font-feature-settings:'liga'}
#intro{position:absolute;left:0;top:0;width:${W}px;height:${H}px;transform-origin:540px 960px;clip-path:${CLIP}}
#logo{position:absolute;left:0;top:0;font:600 ${WORD.size}px/1 Outfit,sans-serif;letter-spacing:-.02em;color:#1A242E;white-space:nowrap}
#logo span{color:#CC4D3C}
#stage{position:absolute;left:0;top:0;width:1080px;height:1920px;transform-origin:0 0}
#pw{position:absolute;left:0;top:0;width:1080px;height:1920px;${TALL ? '' : 'filter:drop-shadow(0 40px 45px rgba(26,36,46,.14))'}}
#shade{position:absolute;left:0;top:0;width:${W}px;height:${H}px;filter:drop-shadow(0 24px 30px rgba(26,36,46,.14))}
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
#air{position:absolute;display:none;align-items:center;gap:14px;padding:20px 34px 20px 26px;border-radius:999px;background:#fff;box-shadow:0 26px 50px #1A242E33,0 0 0 2px #1A242E10;font:600 40px/1 Outfit,sans-serif;color:#1A242E;white-space:nowrap;justify-content:center}
#air .i{font-size:46px;color:#5B5BD6}
</style></head><body>
${TALL ? '<div id="shade">' : ''}<div id="intro"><div id="stage"><div id="pw"><div class="phone"><div class="scr">
<div class="lay"><img></div>
<div class="sb" id="sb"><span>12:40</span><span class="r"><span class="i">airplanemode_active</span><span class="i">battery_full</span></span></div>
</div></div></div><div id="chips"></div><div id="air"><span class="i">airplanemode_active</span>Airplane mode: On</div></div></div>${TALL ? '</div>' : ''}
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
    if (c.light) el.appendChild(await lit(img, c));
  }
};
// the same glyphs, grey -> #E8EAEC: each pixel's share of the text colour is kept, only that colour changes
async function lit(img, c) {
  const n = img.naturalWidth / 412, [x, y, w, h] = c.css.map((v) => Math.round(v * n));
  const k = document.createElement('canvas'); k.width = img.naturalWidth; k.height = img.naturalHeight;
  const g = k.getContext('2d'); g.drawImage(img, 0, 0);
  const d = g.getImageData(x, y, w, h), a = d.data, lum = (i) => (a[i] + a[i + 1] + a[i + 2]) / 3;
  const bg = [a[0], a[1], a[2]], lo = lum(0); let hi = lo;
  for (let i = 0; i < a.length; i += 4) hi = Math.max(hi, lum(i));
  for (let i = 0; i < a.length; i += 4) { const m = Math.max(0, Math.min(1, (lum(i) - lo) / (hi - lo) * 1.1)); [232, 234, 236].forEach((v, j) => { a[i + j] = bg[j] + m * (v - bg[j]); }); }
  g.putImageData(d, x, y);
  const out = new Image(); out.src = k.toDataURL('image/png'); out.className = 'lit';
  out.style.cssText = img.style.cssText + ';opacity:0';
  await out.decode();
  return out;
}
// centre the logo by its ink: canvas ink box + the DOM line box (line-height 1) -> ink centre at (540, 960)
window.initLogo = async () => {
  await document.fonts.load('600 ${WORD.size}px Outfit');
  const el = $('logo'), c2 = document.createElement('canvas').getContext('2d');
  c2.font = '600 ${WORD.size}px Outfit'; c2.letterSpacing = '${-0.02 * WORD.size}px';
  const m = c2.measureText('typed.');
  const base = (${WORD.size} - (m.fontBoundingBoxAscent + m.fontBoundingBoxDescent)) / 2 + m.fontBoundingBoxAscent;
  const cx = (-m.actualBoundingBoxLeft + m.actualBoundingBoxRight) / 2, cy = base + (m.actualBoundingBoxDescent - m.actualBoundingBoxAscent) / 2;
  el.style.left = (540 - cx) + 'px'; el.style.top = (${WORD.y} - cy) + 'px'; el.style.transformOrigin = cx + 'px ' + cy + 'px';
  return { cx, cy, w: -m.actualBoundingBoxLeft + m.actualBoundingBoxRight, h: m.actualBoundingBoxAscent + m.actualBoundingBoxDescent };
};
window.measurePill = () => { const a = $('air'); a.style.display = 'flex'; const d = [a.offsetWidth, a.offsetHeight]; a.style.display = 'none'; return d; };
window.render = async (st) => {
  const lg = $('logo'); lg.style.opacity = st.logo.o; lg.style.transform = 'scale(' + st.logo.s + ')';
  const it = $('intro'); it.style.opacity = st.intro.o; it.style.transform = 'scale(' + st.intro.s + ')';
  $('stage').style.transform = 'translate(' + st.cam.tx + 'px,' + st.cam.ty + 'px) scale(' + st.cam.s + ')';
  const l = document.querySelector('.lay'), img = l.querySelector('img');
  await load(img, st.src);
  const [top, bot, fg] = colours(img);
  l.style.background = 'linear-gradient(transparent 0 70px,' + bot + ' 70px)';
  const sb = $('sb'); sb.style.background = top; sb.style.color = fg;
  document.querySelectorAll('.card').forEach((el, i) => {
    const c = st.cards[i];
    el.style.display = c.on ? 'block' : 'none';
    el.style.transform = 'scale(' + c.s + ')';
    const li = el.querySelector('.lit'); if (li) li.style.opacity = c.k;
    el.style.boxShadow = '0 ' + 10 * c.k + 'px ' + 26 * c.k + 'px rgba(0,0,0,' + 0.6 * c.k + '), 0 0 0 ' + c.k + 'px rgba(255,255,255,' + 0.07 * c.k + ')';
  });
  const a = $('air');
  if (st.pill) { a.style.display = 'flex'; a.style.left = st.pill.x + 'px'; a.style.top = st.pill.y + 'px'; a.style.opacity = Math.min(1, st.pill.k * 3); a.style.transform = 'translate(-50%,-50%) scale(' + st.pill.s + ')'; } else a.style.display = 'none';
};
</script></body></html>`;

// ---- logo, phone in and out
// 9:16: as in the 16-beat loops, the logo back 17.85 beats in; X: no intro, the wordmark never moves
const introAt = (t) => {
  if (XV) return { o: 1, s: 1 };
  if (t < 17.5 * P) { const e = easeOut(uu(t, 0.7 * P, 0.8 * P)); return { o: e, s: 0.94 + 0.06 * e }; }
  const e = easeIO(uu(t, 17.5 * P, 0.7 * P)); return { o: 1 - e, s: 1 - 0.06 * e };
};
const logoPre = (t) => { const e = easeIO(uu(t, 0.5 * P, 0.5 * P)); return { o: 1 - e, s: 1 - 0.04 * e }; };
const logoAt = (() => {
  const arr = [], t0 = 17.85 * P; let sp = null;
  for (let f = 0; f < N; f++) {
    const t = f / FPS;
    if (XV) { arr.push({ o: 1, s: 1 }); continue; }
    if (t < t0) { arr.push(logoPre(t)); continue; }
    if (!sp) sp = { s: { p: 1.06, v: 0 } }; else stepSpring(sp, 's', 1, SPRING.snap);
    arr.push({ o: easeOut(uu(t, t0, 0.2)), s: sp.s.p });
  }
  return arr;
})();

// a css box on the canvas at film frame f (before the intro scale)
const onCanvas = (css, f, s = 1) => { const c = camAt(f), q = stageBox(css); const w = q.w * c.s * s, h = q.h * c.s * s; return [c.tx + c.s * q.cx - w / 2, c.ty + c.s * q.cy - h / 2, w, h]; };
let pillW = 0, pillH = 0;                                          // at full size, measured in the page
const pillX = (c, q) => (q.right ? viewAt(c).tx + viewAt(c).s * stageX(CARD_R) - (pillW * PK) / 2 : 540);
const stateAt = (f) => {
  const c = cyc(f), cam = camAt(f), pill = pillAt(c);
  return {
    cam, logo: logoAt[f], intro: introAt(f / FPS), src: takeFrame(takeAt(c)),
    cards: LIFTS.map((l) => { const on = c >= l.from && c < l.until, s = on ? l.s[c - l.from] : 1; return { on, s, k: clamp((s - 1) / (l.to - 1)) }; }),
    pill: pill && { x: (pillX(c, pill) - viewAt(c).tx) / viewAt(c).s, y: (pill.y - viewAt(c).ty) / viewAt(c).s, k: pill.k, s: PILL.scale * pill.settle * (0.6 + 0.4 * back3(pill.k)) },
  };
};

// ---- story text inside the crop (9:16: 1:1 crop y 420..1500; X: under the cut), at the frame each state is read
const bx = TJ.boxes, rows = Object.values(bx.result.task_rows);
const CHECKS = [
  ['words', bx.listening.words, T.full + 10], ['badge', bx.listening.badge_on_this_phone, T.full + 10],
  ['refining', bx.draft.refining, T.draft + 20], ['draft block', bx.draft.note_block, T.draft + 20],
  ['shaped', bx.result.shaped_on_this_device, T.result + 45], ['title', bx.result.title, T.result + 45],
  ...rows.map((r, i) => [`task ${i + 1}`, r, T.result + 45]),
];
const crop = TALL ? [330, 1600] : XV ? [186, 1080] : [420, 1500];
const inside = CHECKS.map(([name, css, c]) => { const r = onCanvas(css, film(c)); if (r[0] < 0 || r[0] + r[2] > W || r[1] < crop[0] || r[1] + r[3] > crop[1]) throw new Error(`${name} outside: ${r.map(Math.round)}`); return [name, r.map(Math.round)]; });
const r4 = (v) => +v.toFixed(4), sec = (c) => r4(film(c) / FPS);
if (!XV) {
  if (N !== 343) throw new Error('expected 343 frames, got ' + N);
  for (const f of [0, N - 1]) if (introAt(f / FPS).o !== 0 || logoAt[f].o !== 1 || Math.abs(logoAt[f].s - 1) > 0.002) throw new Error(`frame ${f} is not the logo alone`);
}
for (let f = 0; f < N; f++) { const t = takeAt(cyc(f)); if ((t >= 304 && t <= 309) || t === 345) throw new Error(`film frame ${f} uses take ${t}`); }

fs.mkdirSync(OUT, { recursive: true });
const browser = await chromium.launch({ args: ['--allow-file-access-from-files'] });
const page = await browser.newPage({ viewport: { width: W, height: H } });
fs.writeFileSync(`${OUT}/page.html`, html);
await page.goto(abs(`${OUT}/page.html`), { waitUntil: 'networkidle' });
await page.evaluate(() => document.fonts.ready);
await page.evaluate(() => window.initLogo());
await page.evaluate((c) => window.init(c), LIFTS.map((c) => ({ box: c.box, css: c.css, src: c.src, light: c.light, px: PX, radius: RADIUS * PX })));
await page.evaluate(async () => { await Promise.all(['600 40px Outfit', '46px "Material Icons Round"'].map((x) => document.fonts.load(x, 'Airplane mode: On airplanemode_active'))); await document.fonts.ready; });
[pillW, pillH] = await page.evaluate(() => window.measurePill());
// canvas box [x, y, w, h] of the pill at story frame c, settled
const pillBox = (c) => { const q = pillAt(c), k = PK, w = pillW * k, h = pillH * k; return [pillX(c, q) - w / 2, q.y - h / 2, w, h]; };
// the pill, frame by frame: on screen from its pop to the end, inside the crop, and (9:16) never on the sheet
for (let f = 0; f < N; f++) {
  const c = cyc(f), q = pillAt(c);
  if (!q) { if (XV || c >= PILL.from) throw new Error('no pill at frame ' + f); continue; }
  const [, top, , h] = pillBox(c), bot = top + h;
  if (top < crop[0] || bot > crop[1]) throw new Error(`pill outside at ${f}: ${top} ${bot}`);
  const sheet = canvasY(viewAt(c), SHEET[c < T.draft ? 'listen' : c < T.result ? 'draft' : 'result']);
  if ((!XV || (TALL && c < T.result)) && bot > sheet) throw new Error(`pill on the sheet at ${f}: ${bot} > ${sheet}`);
}

let near = null;
if (XV) {
  const c = T.result + 45, p = pillBox(c), lift = LIFTS[1];
  const boxOf = (css, k = 1) => onCanvas(css, film(c), k);
  const title = boxOf([20, 328.67, 147.67, 17.33]), label = boxOf(lift.css, lift.to), card = boxOf(bx.result.task_rows['Buy cat food']);
  const gap = (a, q) => Math.hypot(Math.max(0, q[0] - a[0] - a[2], a[0] - q[0] - q[2]), Math.max(0, q[1] - a[1] - a[3], a[1] - q[1] - q[3]));
  near = { pill: p.map(Math.round), title: title.map(Math.round), liftedLabel: label.map(Math.round), firstCard: card.map(Math.round),
    gapPx: { title: Math.round(gap(p, title)), liftedLabel: Math.round(gap(p, label)), firstCard: Math.round(gap(p, card)) },
    ...(TALL ? { cutCssY: r4((CUT_Y - canvasY(VIEW.C, 0)) / (canvasY(VIEW.C, 1) - canvasY(VIEW.C, 0))) } : { canvasBottomCssY: r4(470 + 0 + (1080 - canvasY(VIEW.C, 470)) / 2.0) }) };
  if (Object.values(near.gapPx).some((g) => g < 10)) throw new Error('pill crowds the result: ' + JSON.stringify(near));
}
const at = (c) => ({ frame: film(((c % N) + N) % N), s: sec(((c % N) + N) % N) });
const sayFrame = (take) => Math.ceil(T.say + ((take - SAY0) / (SAY1 - SAY0)) * (T.full - T.say));
fs.writeFileSync(`${OUT}/events.json`, JSON.stringify({
  loop: TALL ? 'X-L5-916' : XV ? 'X-L5' : 'L5', fps: FPS, frames: N, length: r4(LEN),
  states: { memoStarts: sec(T.say), sentenceComplete: sec(T.full), draftCut: sec(T.draft), result: sec(T.result), settled: sec(T.result + SETTLED - RES0) },
  words: { first: at(sayFrame(SAY0)), lastMarkTake270: at(sayFrame(TJ.marks.last_word)), allShown: at(T.full) },
  cuts: [...(XV ? [{ to: 'listening', ...at(0) }] : []), { to: 'draft', ...at(T.draft) }, { to: 'result', ...at(T.result) }],
  lifts: LIFTS.map((l) => ({ text: l.text, up: at(l.from), gone: l.until < N || XV ? at(l.until) : null, scale: l.to })),
  taskPopIns: [['Buy cat food', 347], ['Book the flight home', 348], ['Fix the leaking sink', 349]].map(([task, take]) => ({ task, ...at(T.result + take - RES0) })),
  pill: { popsIn: XV ? null : at(PILL.from), alwaysOn: XV, moves: MOVES.map((m) => ({ to: m.to, ...at(m.at), box: pillBox((m.to === 'listen' ? 0 : m.to === 'draft' ? T.draft : T.result) + (XV ? 0 : 30)).map(Math.round) })), ...(near ?? {}) },
  ...(XV ? {} : { phoneIn: r4(0.7 * P), pullBack: r4(17.3 * P), phoneOut: r4(17.5 * P), logoBack: r4(17.85 * P) }),
  takeSpeedWhileSpeaking: r4((SAY1 - SAY0) / (T.full - T.say)),
  canvasPxPerCssPx: Object.fromEntries(Object.entries(VIEW).map(([k, v]) => [k, r4(v.s * PX)])),
}, null, 1));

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
console.log(fs.readFileSync(`${OUT}/events.json`, 'utf8').replace(/\s+/g, ' '));
console.log(JSON.stringify(Object.fromEntries(inside)));

if (!ONLY) {
  fs.mkdirSync(path.dirname(FINAL), { recursive: true });
  const enc = spawnSync('ffmpeg', ['-hide_banner', '-loglevel', 'error', '-y', '-framerate', String(FPS), '-i', `${OUT}/frames/%05d.jpg`,
    '-vf', 'scale=in_range=full:out_range=limited,format=yuv420p', '-c:v', 'libx264', '-preset', 'slow', '-crf', '17', '-color_range', 'tv', '-r', String(FPS), '-an', '-movflags', '+faststart', FINAL], { stdio: 'inherit' });
  if (enc.status !== 0) process.exit(1);
  console.log(FINAL);
}
