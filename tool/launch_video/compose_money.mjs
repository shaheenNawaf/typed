// "Saan napunta?": the money ad, frame by frame.
//
//   flutter build web --release -t tool/launch_video/demo_main.dart -o build/launch_video_web
//   (serve a copy of the build) node tool/launch_video/record.mjs http://localhost:8765/ build/launch_video/take-money money
//   BG=grid|gradient|paper node tool/launch_video/compose_money.mjs [bed]
//
// Scenes (docs: the "Typed ad storyboard" canvas, page "New concept"):
//   1 hook   drawn: expense slips pile up under a counter that stops at ₱5,090
//            (the slips are the month's real entries, so the total is the one
//            Finance shows later); "POV: petsa de peligro" in the platform's style
//   2 say    the real take: hold +, the money memo, three cards, Log
//   3 today  Home: the per-day figure rolls down; a coral ring around the money line
//   4 where  Finance, Advanced: a coral ring around Top categories
//   5 left   Budgets: a coral ring around the Food budget
//   6 card   the Checklist outro (outros.mjs): Notes, Tasks, Money tick off on the
//            beats and gather under the "typed." lockup with Link in bio
// Every sound is a recorded CC0 effect (docs/launch-video/audio/sfx, see CREDITS.md).
//
// The memo's voice: docs/launch-video/audio/voice/money-memo.(wav|m4a|mp3) if it
// exists, placed so each word is heard 0.35 s before the app shows it (the take
// must then be recorded with VOICE_WORDS from that file). Without it the cut
// has no voice.

import { createRequire } from 'module';
import { spawnSync } from 'child_process';
import fs from 'fs';
import path from 'path';
import { pathToFileURL } from 'url';
import { OUTROS, OUTRO_HELPERS } from './outros.mjs';

const require = createRequire(import.meta.url);
const { chromium } = require(process.env.APPDATA + '/npm/node_modules/playwright');

const BED = process.argv[2] || 'checked-off';
const B = 'build/launch_video';
const TAKE = process.env.TAKE_MONEY || `${B}/take-money`;     // overrides (refresh runbook): TAKE_MONEY, OUT_ROOT
const OUT_ROOT = process.env.OUT_ROOT || 'docs/launch-video/renders/v2';
const FPS = 30;
const W = 1080, H = 1920;

const ev = JSON.parse(fs.readFileSync(`${TAKE}/events.json`, 'utf8'));
const beats = JSON.parse(fs.readFileSync(`${B}/beats.json`, 'utf8'))[BED];
if (!beats) throw new Error(`unknown bed ${BED}`);
const takeLen = fs.readdirSync(TAKE).filter((f) => f.endsWith('.jpg')).length / FPS;
const label = (l) => { const t = ev.labels[l]; if (t == null) throw new Error(`label not seen: ${l}`); return t; };
const taps = ev.taps.filter((t) => t.type === 'down').map((d) => ({ ...d, up: ev.taps.find((u) => u.type === 'up' && u.t >= d.t).t }));
const [tapCreate, tapDone, tapLog, tapFin] = taps;
const swipes = ev.taps.filter((t) => t.type === 'swipe');
const VOICE = ['wav', 'm4a', 'mp3'].map((x) => `docs/launch-video/audio/voice/money-memo.${x}`).find((f) => fs.existsSync(f));
// The ground behind everything. BG=grid (the default) is the paper grid the store
// screenshots use (docs/store-screenshots/build.py): cream #F3F1EC with a 56 px grid,
// charcoal ink, the #CC4D3C period and the faint "t." mark, all static. The earlier
// options: BG=gradient (indigo with slowly drifting light and film grain) and BG=paper
// (indigo with a crumpled-paper texture, see docs/launch-video/bg/CREDITS.md).
const BG = process.env.BG || 'grid';
if (!['grid', 'gradient', 'paper'].includes(BG)) throw new Error(`BG must be grid, gradient or paper, not ${BG}`);
// The end card: the Checklist outro (Notes, Tasks, Money tick off on the beats).
const O = OUTROS.checklist;

// ---- The hook's slips: the month's entries (the demo build's money scene),
// in the order they fall. They add up to ₱5,090.
const SLIPS = [
  ['Lunch out', 'Food', 301, 'restaurant'],
  ['Phone load', 'Bills', 299, 'receipt'],
  ['Jeep', 'Transport', 40, 'directions_car'],
  ['Groceries', 'Groceries', 1240, 'local_grocery_store'],
  ['Food delivery', 'Food', 465, 'restaurant'],
  ['Pharmacy', 'Health', 620, 'health_and_safety'],
  ['Coffee', 'Food', 160, 'restaurant'],
  ['Dinner with the barkada', 'Food', 1235, 'restaurant'],
  ['Coffee', 'Food', 160, 'restaurant'],
  ['Grab', 'Transport', 180, 'directions_car'],
  ['Lunch', 'Food', 250, 'restaurant'],
  ['Kape', 'Food', 140, 'restaurant'],
];
if (SLIPS.reduce((s, x) => s + x[2], 0) !== 5090) throw new Error('slips must add up to 5,090');
// When each lands (faster and faster), and where on the pile: [x offset, y centre, degrees].
const LAND = [0.1, 0.36, 0.58, 0.77, 0.93, 1.07, 1.19, 1.3, 1.4, 1.49, 1.57, 1.64];
const POS = [[-120, 1640, -9], [130, 1585, 7], [-60, 1515, 4], [110, 1455, -11], [-140, 1395, 10], [60, 1340, -5],
  [-90, 1280, 13], [120, 1225, -8], [-30, 1170, 6], [140, 1115, -13], [-130, 1065, 9], [20, 1015, -4]];

// ---- Timeline (seconds).
const T0 = 2.4; // the hook whips up and away; the music starts here, on a beat
const WHIP = 0.3;
const PRESS = tapCreate.t + 0.05; // the take's moment on screen when the whip lands
const homeAt = label('3 entries logged · ₱570.00');
const segs = [];
{
  const offA = T0 + WHIP - PRESS;
  const aEnd = homeAt + 2.5; // take time
  segs.push({ a: T0, b: aEnd + offA, off: offA });
  const b0 = tapFin.t - 0.15, b1 = swipes[0].t + 2.95;
  segs.push({ a: segs[0].b, b: segs[0].b + b1 - b0, off: segs[0].b - b0, punch: true });
  const c0 = swipes[1].t - 0.15, c1 = swipes[1].t + 2.95;
  segs.push({ a: segs[1].b, b: segs[1].b + c1 - c0, off: segs[1].b - c0, punch: true });
}
const [A, SB, SC] = segs;
// Each scene is long enough for its ring (1.9 s), and never runs into the next tap or past the take.
if (homeAt + 2.5 > tapFin.t - 0.3) throw new Error('Home scene would run into the Finance tap');
if (swipes[0].t + 2.95 > swipes[1].t - 0.03) throw new Error('Top categories scene would run into the second swipe');
if (swipes[1].t + 2.95 > takeLen - 0.03) throw new Error('Budgets scene would run past the take');
const cardAt = SC.b;
const tlOf = (take) => {
  for (const g of segs) if (take + g.off >= g.a - 1e-6 && take + g.off < g.b) return take + g.off;
  return null;
};

// The card's beats (from its first frame; the first at least 0.25 s in).
const P = beats.period;
const spliceAt = T0 + Math.round((cardAt - T0) / P) * P;
const CB = [];
{
  let b = spliceAt - cardAt;
  while (b < 0.25) b += P;
  while (b - P >= 0.25) b -= P;
  for (let i = 0; i < 8; i++) CB.push(+(b + i * P).toFixed(4));
}
const total = +(cardAt + O.len(CB)).toFixed(3);

// ---- Captions (timeline seconds).
const CAPS = [
  ['Just say what you spent.', T0 + WHIP + 0.1, tlOf(tapLog.t)],
  ['Your ₱ for today, until payday.', tlOf(homeAt + 0.1), A.b],
  ['Saan napunta? Now you know.', SB.a + 0.1, SB.b],
  ["Know before it's gone.", SC.a + 0.1, SC.b],
];

// ---- Camera: the screen is S px tall on the canvas; its point at fraction ay
// of its height sits at canvas y py.
const SHOT = {
  // sc: how far down the caption's scrim is solid (px); 0 keeps the soft fade.
  wide: { S: 1440, ay: 0, py: 410, sc: 0 },
  sheet: { S: 2480, ay: 0.43, py: 440, sc: 0 },
  // Home and Finance a little wider than the full-bleed zoom, so the ring around
  // a card sits clear of the frame's edges.
  home: { S: 2000, ay: 0.115, py: 470, sc: BG === 'grid' ? 330 : 0 },
  // Top categories high; the solid scrim hides the list rows scrolled up under the caption.
  cats: { S: 2150, ay: 0.5, py: 640, sc: 440 },
  budget: { S: 2150, ay: 0.5, py: 560, sc: 440 },
};
const moves = [ // [take time, shot, ease seconds]
  [0, 'wide', 0],
  [label('Dialog') - 0.05, 'sheet', 0.65],
  [tapLog.t + 0.1, 'wide', 0.45],
  [homeAt + 0.05, 'home', 0.7],
  [tapFin.t - 0.2, 'wide', 0], // on the cut
  [swipes[0].t + 0.55, 'cats', 0.6],
  [swipes[1].t, 'budget', 0.6],
];
// The feature each scene is about gets the coral ring the other cut uses (compose.mjs #hl):
// it pops in around the card on the live screen, pulses, and fades within RING_DUR, before the cut.
// (take seconds; boxes as fractions of the screen)
const RING_DUR = 1.9;
const RINGS = [
  { a: homeAt + 0.6, r: { x0: 0.045, x1: 0.955, y0: 0.266, y1: 0.347 } }, // ₱1,228 a day
  { a: swipes[0].t + 1.0, r: { x0: 0.03, x1: 0.97, y0: 0.5, y1: 0.737 } }, // Top categories
  { a: swipes[1].t + 1.0, r: { x0: 0.04, x1: 0.96, y0: 0.59, y1: 0.718 } }, // Food budget
];
for (const R of RINGS) {
  const s0 = segs.find((g) => { const t = tlOf(R.a); return t != null && t >= g.a && t < g.b; });
  const t1 = tlOf(R.a + RING_DUR - 0.001);
  if (!s0 || t1 == null || t1 >= s0.b) throw new Error('a ring does not fit inside its scene');
}

const ease = (x) => (x <= 0 ? 0 : x >= 1 ? 1 : x < 0.5 ? 4 * x * x * x : 1 - (-2 * x + 2) ** 3 / 2);
const lerp = (a, b, k) => a + (b - a) * k;
function camera(take) {
  let cur = SHOT.wide;
  for (const [at, shot, dur] of moves) {
    if (take < at) break;
    const k = dur ? ease((take - at) / dur) : 1;
    const to = SHOT[shot];
    cur = { S: lerp(cur.S, to.S, k), ay: 0, py: lerp(cur.py - cur.ay * cur.S, to.py - to.ay * to.S, k), sc: lerp(cur.sc, to.sc, k) };
  }
  return { S: cur.S, top: cur.py - cur.ay * cur.S, sc: cur.sc };
}

function frameState(t) {
  const st = { t };
  if (t < T0 + WHIP) st.hook = { t, whip: t < T0 ? 0 : ease((t - T0) / WHIP) };
  const g = segs.find((s) => t >= s.a && t < s.b);
  if (g) {
    const take = t - g.off;
    st.src = `${TAKE}/f${String(Math.min(Math.round(take * FPS), Math.round(takeLen * FPS) - 1)).padStart(5, '0')}.jpg`;
    const cam = camera(take);
    const punch = g.punch ? 1 + 0.05 * (1 - ease((t - g.a) / 0.3)) : 1;
    st.cam = { S: cam.S * punch, top: cam.top - (punch - 1) * 300, sc: cam.sc };
    st.slide = t < T0 + WHIP ? H * (1 - ease((t - T0) / WHIP)) : 0;
    st.touch = null;
    for (const tp of taps) {
      if (take >= tp.t - 0.02 && take < tp.up + 0.3) {
        st.touch = { x: tp.x, y: tp.y, held: take < tp.up, since: take - tp.t, after: take - tp.up, hold: tp.up - tp.t > 0.2 };
      }
    }
    for (const sw of swipes) {
      if (take >= sw.t - 0.02 && take < sw.t + sw.dur + 0.4) {
        const p = Math.min(1, Math.max(0, (take - sw.t) / sw.dur)), k = 1 - (1 - p) ** 3;
        const end = sw.t + sw.dur + 0.07;
        st.touch = { x: sw.x, y: lerp(sw.y0, sw.y1, k), held: take < end, since: take - sw.t, after: take - end, hold: false };
      }
    }
    for (const R of RINGS) {
      // Only the ring that belongs to this scene.
      const k = (take - R.a) / RING_DUR, at = tlOf(R.a);
      if (k >= 0 && k < 1 && at != null && at >= g.a && at < g.b) st.hl = { ...R.r, k };
    }
  }
  if (t >= cardAt) st.e = t - cardAt;
  for (const [text, s, e] of CAPS) if (t >= s && t < e) st.cap = { text, in: (t - s) / 0.12 };
  return st;
}

// ---- The page.
const abs = (p) => pathToFileURL(path.resolve(p)).href;
const slipHtml = (cls) => SLIPS.map(([name, cat, amt, icon], i) =>
  `<div class="slip ${cls}" data-i="${i}"><span class="k"><span class="i">${icon}</span></span><span class="n"><b>${name}</b><small>${cat}</small></span><em>−₱${amt.toLocaleString('en-US')}</em></div>`).join('');
// The ground's layers (drawn every frame by drawGround in the page). The same ground
// goes inside the caption scrim, so the scrim shows the background, not a flat band.
const GROUND = BG === 'gradient'
  ? '<div class="ground"><div class="gb"></div><div class="gb"></div><div class="gb"></div><div class="gb"></div><div class="grain"></div></div>'
  : BG === 'paper'
    ? '<div class="ground"><div class="paper"></div></div>'
    : '<div class="ground"><div class="mark">t.</div></div>';
// The Checklist end card, with the wordmark as the brand writes it ("typed.").
const END_SRC = O.html.replace('ICON', abs('design/branding/icon-1024.png'));
if (!END_SRC.includes('T<span>y</span>ped')) throw new Error('outros.mjs checklist wordmark markup changed');
const END_HTML = END_SRC.replace('T<span>y</span>ped', 'typed<span>.</span>');
// The end card's draw code sets two colours inline, made for an indigo ground: the empty
// tick's white ring and the burst's white and mint dots. On the grid they'd vanish, so
// they're swapped for charcoal, the tick's green and the brand red.
let DRAW_SRC = O.draw.toString();
if (BG === 'grid') {
  for (const [a, b] of [
    ["'inset 0 0 0 11px #ffffff70'", "'inset 0 0 0 11px #1A242E33'"],
    ["j % 3 === 0 ? '#FF7A66' : j % 3 === 1 ? '#7DE3A1' : '#ffffff'", "j % 3 === 0 ? '#CC4D3C' : j % 3 === 1 ? '#3CA06B' : '#1A242E'"],
  ]) {
    if (DRAW_SRC.split(a).length !== 2) throw new Error(`outros.mjs checklist draw code changed: ${a}`);
    DRAW_SRC = DRAW_SRC.replace(a, b);
  }
}
const html = `<!DOCTYPE html><html><head><meta charset="utf-8">
<link href="https://fonts.googleapis.com/css2?family=Outfit:wght@400;600;700&family=Roboto:wght@400;700&family=TikTok+Sans:wght@600&family=JetBrains+Mono:wght@700&family=Material+Icons+Round&display=block" rel="stylesheet">
<style>
*{margin:0;box-sizing:border-box}
html,body{width:${W}px;height:${H}px;overflow:hidden;background:#4646B8;font-family:Outfit,Roboto,sans-serif}
.i{font-family:"Material Icons Round";font-weight:normal;font-style:normal;line-height:1;display:inline-block;white-space:nowrap;font-feature-settings:'liga'}
.ground{position:absolute;left:0;top:0;width:${W}px;height:${H}px;overflow:hidden;isolation:isolate}
.bg-gradient .ground{background:linear-gradient(180deg,#5B5BD6 0%,#4646B8 100%)}
.gb{position:absolute;border-radius:50%}
.grain{position:absolute;inset:0;mix-blend-mode:overlay;opacity:.07;background-size:256px 256px}
.bg-paper .ground{background:radial-gradient(120% 80% at 80% 10%,#6B6BE0 0%,#5B5BD6 45%,#4646B8 100%)}
.paper{position:absolute;left:-420px;top:0;width:1920px;height:1920px;background:url(${abs('docs/launch-video/bg/paper-crumple.jpg')}) center/cover;mix-blend-mode:overlay;opacity:.5;transform-origin:50% 50%}
#app{position:absolute;inset:0}
#phone{position:absolute;left:50%;transform-origin:0 0;border-radius:64px;overflow:hidden;
  box-shadow:0 0 0 14px #0d0d16,0 0 0 16px #ffffff22,0 60px 120px rgba(10,10,40,.55)}
#phone img{display:block;width:100%;height:100%}
#touch{position:absolute;border-radius:50%;pointer-events:none}
#hl{position:absolute;border-radius:28px;border:5px solid #FF7A66;box-shadow:0 0 0 0 #FF7A6688,0 0 40px #FF7A6655}
#scrim{position:absolute;left:0;right:0;top:0;height:470px;overflow:hidden}
.cap{position:absolute;left:70px;top:150px;width:900px;color:#fff;font:700 78px/1.08 Outfit,Roboto,sans-serif;letter-spacing:-.025em}
.p{color:#FF7A66}
#hook{position:absolute;inset:0}
#hook .lab{position:absolute;left:0;right:0;top:190px;text-align:center;font:700 38px/1 "JetBrains Mono",monospace;color:#DCDCFA;letter-spacing:.06em}
#hook .num{position:absolute;left:0;right:0;top:250px;text-align:center;font:700 200px/1 Outfit,Roboto,sans-serif;color:#fff;letter-spacing:-.03em}
#hook .num .peso{font-family:Roboto,sans-serif;font-weight:700;font-size:150px;margin-right:6px}
#hook .ugc{position:absolute;left:60px;right:60px;top:560px;text-align:center}
#hook .ugc span{font:600 62px/1.38 "TikTok Sans",sans-serif;color:#161823;background:#fff;padding:5px 22px 7px;border-radius:14px;
  -webkit-box-decoration-break:clone;box-decoration-break:clone;letter-spacing:-.005em}
.slip{position:absolute;left:0;top:0;width:680px;height:150px;display:flex;align-items:center;gap:28px;padding:0 40px 0 26px;background:#232629;border-radius:34px;
  box-shadow:0 22px 44px rgba(8,8,30,.45),0 0 0 2px #ffffff10;color:#E8EAEC;transform-origin:50% 50%}
.slip .k{width:96px;height:96px;border-radius:50%;background:#2E3236;display:grid;place-items:center;flex:none}
.slip .k .i{font-size:52px;color:#E8EAEC}
.slip .n{flex:1;min-width:0}
.slip b{display:block;font:500 46px/1.15 Outfit,Roboto,sans-serif;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.slip small{display:block;font:400 34px/1.2 Outfit,Roboto,sans-serif;color:#8A929A}
.slip em{font:600 48px/1 Roboto,sans-serif;font-style:normal;white-space:nowrap}
.plus{position:absolute;width:190px;height:190px;border-radius:50%;background:#7C7CE8;display:grid;place-items:center;box-shadow:0 26px 54px rgba(10,10,40,.5)}
.plus .i{font-size:110px;color:#fff}
#press{position:absolute;border-radius:50%}
${O.css.trim()}
#end .lock .tag{display:none}
/* BG=grid: the store screenshots' paper grid (docs/store-screenshots/build.py). Charcoal ink,
   the #CC4D3C period, soft charcoal shadows. The ring stays coral: it sits on the dark screens. */
.bg-grid .ground{background-color:#F3F1EC;background-image:linear-gradient(#1A242E0f 1.5px,transparent 1.5px),linear-gradient(90deg,#1A242E0f 1.5px,transparent 1.5px);background-size:56px 56px}
.ground .mark{position:absolute;left:-140px;top:560px;font:700 1500px/1 "JetBrains Mono",monospace;color:#1A242E0a;letter-spacing:-.06em}
.bg-grid .cap{left:90px;text-align:center;text-wrap:balance;color:#1A242E}
.bg-grid .p{color:#CC4D3C}
.bg-grid #hook .lab{color:#6C7883}
.bg-grid #hook .num{color:#1A242E}
.bg-grid .slip{box-shadow:0 22px 44px #1A242E33,0 0 0 2px #1A242E10}
.bg-grid .plus{box-shadow:0 26px 50px #1A242E33}
.bg-grid #phone{box-shadow:0 0 0 14px #0d0d16,0 0 0 16px #1A242E14,0 60px 120px #1A242E59}
.bg-grid #end .it b{color:#1A242E}
.bg-grid #end .wm{color:#1A242E}
.bg-grid #end .wm span,.bg-grid #end .p{color:#CC4D3C}
.bg-grid #end .icon{box-shadow:0 26px 50px #1A242E33}
.bg-grid #end .cta{background:#fff;color:#1A242E;box-shadow:0 26px 50px #1A242E33,0 0 0 2px #1A242E10}
</style></head><body class="bg-${BG}">
${GROUND}
<div id="app">
 <div id="phone"><img id="screen"><div id="hl"></div><div id="touch"></div></div>
 <div id="scrim">${GROUND}</div>
</div>
<div id="hook">
 <div class="lab">SPENT SINCE SAHOD</div>
 <div class="num"><span class="peso">₱</span><span id="count">0</span></div>
 <div class="ugc"><span>POV: petsa de peligro<br>saan napunta yung sahod ko</span></div>
 <div id="pile">${slipHtml('h')}</div>
 <div class="plus" id="hplus"><span class="i">add</span></div>
 <div id="press"></div>
</div>
<div id="end">${END_HTML}</div>
<div id="cap" class="cap"></div>
<script>
const $ = (id) => document.getElementById(id);
const D = ${JSON.stringify({ LAND, POS, AMT: SLIPS.map((s) => s[2]), CB, view: ev.view })};
const ease = (x) => (x <= 0 ? 0 : x >= 1 ? 1 : 1 - (1 - x) ** 3);
const back = (x) => { if (x >= 1) return 1; if (x <= 0) return 0; const c = 1.7; return 1 + (c + 1) * (x - 1) ** 3 + c * (x - 1) ** 2; };
const clamp = (x) => Math.max(0, Math.min(1, x));
const OB = ${JSON.stringify({ beats: CB })};
${OUTRO_HELPERS.map((f) => f.toString()).join(String.fromCharCode(10))}
const OUTRO_DRAW = function ${DRAW_SRC};
const BG = ${JSON.stringify(BG)}, TOTAL = ${total};
// Light drifting across the gradient ground: [colour, size px, x(t), y(t)], periods 8-14 s.
const BLOBS = [
  ['rgba(124,124,232,.85)', 1200, (t) => 760 + 220 * Math.sin(2 * Math.PI * t / 11), (t) => 300 + 180 * Math.cos(2 * Math.PI * t / 13)],
  ['rgba(58,58,168,.9)', 1300, (t) => 200 + 200 * Math.cos(2 * Math.PI * t / 12), (t) => 1500 + 220 * Math.sin(2 * Math.PI * t / 9)],
  ['rgba(255,122,102,.22)', 900, (t) => 900 + 160 * Math.sin(2 * Math.PI * t / 8 + 1), (t) => 1150 + 260 * Math.cos(2 * Math.PI * t / 10)],
  ['rgba(150,140,255,.5)', 1000, (t) => 150 + 180 * Math.sin(2 * Math.PI * t / 14 + 2), (t) => 650 + 200 * Math.cos(2 * Math.PI * t / 11 + 1)],
];
// Film grain: one 256 px tile of seeded noise, shifted every frame.
const GRAIN = (() => {
  const c = document.createElement('canvas'); c.width = c.height = 256;
  const x = c.getContext('2d'), im = x.createImageData(256, 256);
  let s = 7;
  const r = () => { s = (s + 0x6D2B79F5) | 0; let q = Math.imul(s ^ (s >>> 15), 1 | s); q = (q + Math.imul(q ^ (q >>> 7), 61 | q)) ^ q; return ((q ^ (q >>> 14)) >>> 0) / 4294967296; };
  for (let i = 0; i < im.data.length; i += 4) { const v = Math.round(r() * 255); im.data[i] = im.data[i + 1] = im.data[i + 2] = v; im.data[i + 3] = 255; }
  x.putImageData(im, 0, 0);
  return c.toDataURL('image/png');
})();
function drawGround(g, t) {
  if (BG === 'gradient') {
    g.querySelectorAll('.gb').forEach((el, i) => {
      const [c, sz, fx, fy] = BLOBS[i];
      Object.assign(el.style, { width: sz + 'px', height: sz + 'px', left: (fx(t) - sz / 2) + 'px', top: (fy(t) - sz / 2) + 'px',
        background: 'radial-gradient(circle closest-side,' + c + ' 0%,transparent 100%)' });
    });
    const f = Math.round(t * 30), gr = g.querySelector('.grain');
    gr.style.backgroundImage = 'url(' + GRAIN + ')';
    gr.style.backgroundPosition = (f * 73 % 256) + 'px ' + (f * 151 % 256) + 'px';
  } else if (BG === 'paper') {
    // A slow push-in over the whole video.
    g.querySelector('.paper').style.transform = 'scale(' + (1 + 0.04 * t / TOTAL) + ')';
  }
}
async function load(img, src) {
  if (!src || img.dataset.src === src) return;
  img.dataset.src = src; img.src = src; await img.decode();
}
function hookDraw(t, whip) {
  $('hook').style.transform = 'translateY(' + (-${H} * whip) + 'px)';
  // The slips are tossed down onto the pile from the camera (big, blurred and
  // see-through, then landing with a little squash), so none crosses the counter.
  let total = 0;
  document.querySelectorAll('.slip.h').forEach((el, i) => {
    const land = D.LAND[i], [dx, y, r] = D.POS[i];
    const f = (t - (land - 0.26)) / 0.26;
    if (f < 0) { el.style.display = 'none'; return; }
    el.style.display = '';
    const k = Math.min(1, f), kk = k * k;
    const after = t - land, sq = after > 0 ? 1 + 0.05 * Math.max(0, 1 - after / 0.14) : 1;
    const rr = r + (1 - kk) * (i % 2 ? 22 : -22), sc = 1 + 0.7 * (1 - kk);
    el.style.transform = 'translate(' + (540 - 340 + dx) + 'px,' + (y - 75 - 90 * (1 - kk)) + 'px) rotate(' + rr + 'deg) scale(' + (sc * sq) + ',' + (sc * (2 - sq)) + ')';
    el.style.opacity = Math.min(1, k * 2.2);
    el.style.filter = k < 1 ? 'blur(' + (10 * (1 - kk)).toFixed(2) + 'px)' : '';
    el.style.zIndex = i;
    if (after >= 0) total += D.AMT[i] * Math.min(1, after / 0.12);
  });
  $('count').textContent = Math.round(total).toLocaleString('en-US');
  // The pile dims and + rises out of it; a fingertip presses it.
  const dimK = clamp((t - 1.8) / 0.3);
  $('pile').style.opacity = 1 - 0.5 * dimK;
  $('pile').style.filter = dimK ? 'blur(' + (3 * dimK).toFixed(2) + 'px)' : '';
  const pk = back(clamp((t - 1.85) / 0.38));
  const pl = $('hplus');
  pl.style.display = t >= 1.85 ? '' : 'none';
  pl.style.left = (540 - 95) + 'px';
  pl.style.top = (2050 - (2050 - 1405) * pk) + 'px';
  const press = t - 2.12, pr = $('press');
  if (press >= 0) {
    const held = press < 0.5, s = held ? 0.85 + 0.15 * ease(press / 0.12) : 1;
    Object.assign(pr.style, { display: '', left: (540 - 60) + 'px', top: (1500 - 60) + 'px', width: '120px', height: '120px',
      background: 'rgba(255,255,255,.42)', transform: 'scale(' + s + ')', boxShadow: '0 0 0 ' + (3 + 10 * Math.min(1, press / 0.5)) + 'px rgba(255,255,255,.38)' });
    pl.style.transform = 'scale(' + (0.94 + 0.06 * (1 - Math.min(1, press / 0.1))) + ')';
  } else pr.style.display = 'none';
}
const lerp = (a, b, k) => a + (b - a) * k;
window.render = async (st) => {
  document.querySelectorAll('.ground').forEach((g) => drawGround(g, st.t));
  const show = (id, on) => { $(id).style.display = on ? '' : 'none'; };
  show('hook', !!st.hook); show('app', !!st.src); show('end', st.e != null);
  if (st.hook) hookDraw(st.hook.t, st.hook.whip);
  if (st.src) {
    await load($('screen'), st.src);
    const S = st.cam.S, Wd = S * D.view.width / D.view.height, top = st.cam.top + st.slide;
    Object.assign($('phone').style, { width: Wd + 'px', height: S + 'px', top: top + 'px', marginLeft: (-Wd / 2) + 'px', borderRadius: (64 * S / 1440) + 'px' });
    $('scrim').style.opacity = Math.min(1, Math.max(0, (S - 1440) / 500));
    { const sc = st.cam.sc, f = 1 - 0.72 * sc / 440;
      const m = 'linear-gradient(#000 ' + sc + 'px,rgba(0,0,0,.93) ' + (sc + 211 * f) + 'px,transparent ' + (sc + 470 * f) + 'px)';
      Object.assign($('scrim').style, { height: (sc + 470 * f) + 'px', webkitMaskImage: m, maskImage: m }); }
    $('app').style.transform = '';
    const tc = $('touch');
    if (st.touch) {
      const tp = st.touch, r = 46 * S / 1440;
      let scale = 1, a = 0.42, ring = 0;
      if (tp.held) { scale = 0.85 + 0.15 * ease(tp.since / 0.12); ring = tp.hold ? Math.min(1, tp.since / 0.7) : 0; }
      else { scale = 1 + 0.9 * ease(tp.after / 0.3); a = 0.42 * (1 - ease(tp.after / 0.3)); }
      Object.assign(tc.style, { display: '', left: (tp.x * Wd - r) + 'px', top: (tp.y * S - r) + 'px', width: 2 * r + 'px', height: 2 * r + 'px',
        background: 'rgba(255,255,255,' + a + ')', transform: 'scale(' + scale + ')', boxShadow: '0 0 0 ' + (3 + ring * 10) + 'px rgba(255,255,255,' + (a * 0.9) + ')' });
    } else tc.style.display = 'none';
    const hl = $('hl');
    if (st.hl) {
      const k = st.hl.k, a = Math.min(1, k / 0.12, (1 - k) / 0.2), pulse = 1 + 0.03 * Math.sin(k * Math.PI * 3);
      Object.assign(hl.style, { display: '', left: st.hl.x0 * Wd + 'px', top: st.hl.y0 * S + 'px', width: (st.hl.x1 - st.hl.x0) * Wd + 'px',
        height: (st.hl.y1 - st.hl.y0) * S + 'px', opacity: a, transform: 'scale(' + (pulse + 0.08 * (1 - ease(k / 0.2))) + ')' });
    } else hl.style.display = 'none';
  }
  if (st.e != null) OUTRO_DRAW(st.e, OB);
  const cap = $('cap');
  if (st.cap) {
    const k = ease(Math.min(st.cap.in, 1));
    cap.innerHTML = st.cap.text.replace(/₱/g, '<span style="font-family:Roboto">₱</span>').replace(/([.?!])$/, '<span class="p">$1</span>');
    cap.style.opacity = k; cap.style.transform = 'translateY(' + (16 * (1 - k)) + 'px)'; cap.style.display = '';
  } else cap.style.display = 'none';
};
</script></body></html>`;

const NAME = `saan-napunta-${BED}-bg-${BG}`;
const out = `${B}/compose-${NAME}`;
fs.rmSync(out, { recursive: true, force: true });
fs.mkdirSync(`${out}/frames`, { recursive: true });
fs.writeFileSync(`${out}/page.html`, html);

const ONLY = process.env.ONLY ? process.env.ONLY.split(',').map(Number) : null; // seconds to render as stills, for checks
console.log('check times ' + JSON.stringify({
  rings: RINGS.map((R) => +(tlOf(R.a) + 0.5).toFixed(2)),
  card: [+(cardAt + CB[1] + 0.1).toFixed(2), +(cardAt + CB[3] + 0.6).toFixed(2), +(total - 0.1).toFixed(2)],
  total,
}));
const browser = await chromium.launch({ args: ['--allow-file-access-from-files'] });
const page = await browser.newPage({ viewport: { width: W, height: H } });
await page.goto(abs(`${out}/page.html`), { waitUntil: 'networkidle' });
await page.evaluate(() => document.fonts.ready);
const N = Math.round(total * FPS);
const list = ONLY ? ONLY.map((s) => Math.round(s * FPS)) : [...Array(N).keys()];
for (const i of list) {
  const st = frameState(i / FPS);
  if (st.src) st.src = abs(st.src);
  await page.evaluate((s) => window.render(s), st);
  await page.screenshot({ path: `${out}/frames/${String(i).padStart(5, '0')}.jpg`, type: 'jpeg', quality: 92 });
  if (!ONLY && i % 90 === 0) process.stdout.write(`${i}/${N} `);
}
await browser.close();
if (ONLY) { console.log(`stills in ${out}/frames`); process.exit(0); }

// ---- The sound, on the same timeline. Recorded effects only.
const s = (name, at, db, extra = {}) => (at == null ? [] : [{ type: 'sample', name, at: +at.toFixed(4), db, ...extra }]);
const tl = (take) => tlOf(take);
const sfx = [
  // Hook: paper starts falling, a receipt prints while the counter climbs, every slip lands.
  ...s('paper-fall', 0.0, -22),
  ...s('receipt', 0.05, -21),
  ...LAND.flatMap((t, i) => s(`slip-${(i % 6) + 1}`, t - 0.01, -14 - (i % 3), { pan: Math.max(-0.5, Math.min(0.5, POS[i][0] / 300)), rate: +(0.95 + 0.1 * ((i * 37) % 10) / 10).toFixed(3) })),
  ...s('chips', LAND.at(-1) + 0.03, -18),
  ...s('whoosh-soft', 1.82, -22),
  ...s('tap', 2.12, -18),
  ...s('whoosh-long', T0 - 0.12, -20),
  // Say it: the sheet opens, a card pops in for each amount, Done, Log (the cards drop).
  // (No swell on the press: whoosh-long already carries the cut, and the old swell was sub-bass a phone can't play.)
  ...s('swish', tl(label('Dialog')) - 0.05, -17, { duck: 4 }),
  // pop-1 has the least top end of the three: it needs more level to sit with the others.
  ...s('pop-1', tl(label('₱180')), -15),
  ...s('pop-2', tl(label('₱250')), -23),
  ...s('pop-3', tl(label('₱140')), -20),
  ...s('tap', tl(tapDone.t), -21),
  ...s('whoosh-soft', tl(label('Note')) - 0.02, -26),
  ...s('click', tl(tapLog.t), -19),
  ...s('whoosh-soft', tl(tapLog.t + 0.1), -26),
  // The cards drop into the list: a card landing (phone speakers) over the thud (earbuds).
  ...s('thud', tl(tapLog.t + 0.55), -22),
  ...s('slip-2', tl(tapLog.t + 0.55), -22),
  // Today: the digits roll; the money line gets its ring (a pop, as in the other cut).
  ...s('ratchet', tl(homeAt), -27),
  ...s('pop-1', tl(RINGS[0].a), -18),
  // Where it went, and what's left.
  ...s('whoosh-long', SB.a - 0.15, -17, { duck: 2 }),
  ...s('tap', tl(tapFin.t), -13, { duck: 4 }),
  // The swipes sit over the busiest stretch of the track: each dips the music under it.
  ...s('swipe', tl(swipes[0].t) + 0.05, -14, { duck: 6 }),
  ...s('pop-1', tl(RINGS[1].a), -16, { duck: 4 }),
  ...s('whoosh-long', SC.a - 0.15, -19),
  ...s('swish', tl(swipes[1].t) + 0.05, -14, { duck: 6 }),
  ...s('pop-1', tl(RINGS[2].a), -16, { duck: 4 }),
  // The card: Notes, Tasks, Money tick off on three beats (a click and a pop, a little
  // higher each time), the list gathers, the lockup lands (lockIn starts at CB[3] + 0.06),
  // Link in bio pops. swoosh-in peaks 0.137 s in; boom is low end (earbuds), place is what a phone plays.
  ...s('whoosh-long', cardAt - 0.2, -22),
  ...[0, 1, 2].flatMap((i) => [...s('click', cardAt + CB[i] + 0.02, [-14, -12, -17][i], i < 2 ? { duck: [2, 4][i] } : {}), ...s('pop-2', cardAt + CB[i] + 0.02, [-18, -15, -21][i], { rate: [1, 1.06, 1.12][i], ...(i < 2 ? { duck: [2, 4][i] } : {}) })]),
  ...s('whoosh-soft', cardAt + CB[3] - 0.3, -19, { duck: 2 }),
  ...s('swoosh-in', cardAt + CB[3] + 0.12 - 0.137, -19, { duck: 3 }),
  ...s('boom', cardAt + CB[3] + 0.12, -17),
  ...s('place', cardAt + CB[3] + 0.12, -20),
  ...s('pop-1', cardAt + CB[3] + 0.45, -16),
];
const timeline = {
  total, T0, fps: FPS,
  hook: null,
  mama: null,
  // pre: the track runs muffled under the hook and opens on the whip.
  music: { file: `docs/launch-video/audio/${beats.file}`, from: beats.beat, at: T0, pre: T0, preDb: 4, lvl: -21, spliceAt, tailStart: beats.tail_beat, end: beats.end },
  voice: VOICE ? { src: VOICE, from: 0, to: 30, at: tl(ev.speechAt), fin: 0.02, fout: 0.3 } : null,
  f3: null,
  sfx,
};
fs.writeFileSync(`${out}/timeline.json`, JSON.stringify(timeline, null, 1));
const mix = spawnSync('python', ['tool/launch_video/mix.py', `${out}/timeline.json`, `${out}/mix.wav`], { stdio: 'inherit' });
if (mix.status !== 0) process.exit(1);

const dest = `${OUT_ROOT}/concept/typed-${NAME}${VOICE ? '' : '-novoice'}.mp4`;
fs.mkdirSync(path.dirname(dest), { recursive: true });
const enc = spawnSync('ffmpeg', ['-hide_banner', '-loglevel', 'error', '-y', '-framerate', String(FPS), '-i', `${out}/frames/%05d.jpg`, '-i', `${out}/mix.wav`,
  '-c:v', 'libx264', '-preset', 'slow', '-crf', '17', '-pix_fmt', 'yuv420p', '-r', String(FPS),
  '-c:a', 'aac', '-b:a', '192k', '-shortest', '-movflags', '+faststart', dest], { stdio: 'inherit' });
if (enc.status !== 0) process.exit(1);
console.log(`\n${dest} (${total.toFixed(2)} s; cuts ${segs.map((g) => g.a.toFixed(2)).join(' ')} card ${cardAt.toFixed(2)}; ${beats.bpm} bpm)`);
