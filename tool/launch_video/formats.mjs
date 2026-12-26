// Six formats (A storytime, B chat, C race, D receipt, E listicle, F satisfying).
//
//   node tool/launch_video/formats.mjs <A|B|C|D|E|F>
//   ONLY=<secs,...>  renders those stills (ONLY=auto: the format's own check times) into
//                    build/launch_video/format-<X>/frames, and prints the times + the check log
//   STEMS=1          passes through to mix.py
//
// The runbook is docs/launch-video/RUNBOOK-formats-polish.md (design values) on top of RUNBOOK-formats.md.
// Every app screen is one real phone (P1: cam() + the .ph element); headlines are .hd (P2).
// (The slideshow format I used the old windows and is not part of the polish round.)

import { createRequire } from 'module';
import { spawnSync } from 'child_process';
import fs from 'fs';
import path from 'path';
import { pathToFileURL } from 'url';
import { OUTRO_HELPERS } from './outros.mjs';
import { ASPECT } from './reel_beats.mjs';

const require = createRequire(import.meta.url);
const { chromium } = require(process.env.APPDATA + '/npm/node_modules/playwright');

const X = process.argv[2];
if (!['A', 'B', 'C', 'D', 'E', 'F', 'I'].includes(X)) throw new Error('format must be A, B, C, D, E, F or I');

const B = 'build/launch_video';
// overrides (refresh runbook): TAKE_MONEY, TAKE_DAY, SCREENS, OUT_ROOT
const MONEY = process.env.TAKE_MONEY || `${B}/take-money`, TAKE4 = process.env.TAKE_DAY || `${B}/take4`;
const SCREENS = process.env.SCREENS || 'docs/store-screenshots/screens';
const OUT_ROOT = process.env.OUT_ROOT || 'docs/launch-video/renders/v2';
const FPS = 30, W = 1080;
const GAP = 12;
const abs = (p) => pathToFileURL(path.resolve(p)).href;
const clamp = (x) => Math.max(0, Math.min(1, x));
const ease = (x) => (x <= 0 ? 0 : x >= 1 ? 1 : x < 0.5 ? 4 * x * x * x : 1 - (-2 * x + 2) ** 3 / 2);
const outC = (x) => 1 - (1 - clamp(x)) ** 3;
const lerp = (a, b, k) => a + (b - a) * k;
const BEATS = JSON.parse(fs.readFileSync(`${B}/beats.json`, 'utf8'));
const scr = (n) => abs(`${SCREENS}/${n}.png`);

// ---- reel.mjs: ring box around a tight element box (12 px gap at ring-progress k), S = the screen's height in canvas px.
const pulse = (k) => 1 + 0.03 * Math.sin(k * Math.PI * 3) + 0.08 * (1 - outC(k / 0.2));
function ringFrac(b, S, k) {
  const Wd = S * ASPECT, sc = pulse(k);
  const pad = (dim) => (GAP + 5 + dim / 2) / sc - dim / 2;
  const px = pad((b.x1 - b.x0) * Wd), py = pad((b.y1 - b.y0) * S);
  return { x0: b.x0 - px / Wd, x1: b.x1 + px / Wd, y0: b.y0 - py / S, y1: b.y1 + py / S };
}
const mid = (b) => (b.y0 + b.y1) / 2;
// Measured tight boxes (fractions of the 1236x2628 store screen).
const BOX = {
  cats: { x0: 0.0388, x1: 0.9612, y0: 0.4909, y1: 0.71 },
  home: { x0: 0.0494, x1: 0.9506, y0: 0.2694, y1: 0.3402 },
  food: { x0: 0.0413, x1: 0.9587, y0: 0.5705, y1: 0.687 },
  badge: { x0: 0.6731, x1: 0.9515, y0: 0.7089, y1: 0.7352 },
  transc: { x0: 0.0485, x1: 0.9515, y0: 0.552, y1: 0.895 },
  meralco: { x0: 0.0916, x1: 0.903, y0: 0.4091, y1: 0.444 },
};

// ---- takes
function loadTake(dir) {
  const ev = JSON.parse(fs.readFileSync(`${dir}/events.json`, 'utf8'));
  const len = fs.readdirSync(dir).filter((f) => f.endsWith('.jpg')).length;
  const label = (l) => { const t = ev.labels[l]; if (t == null) throw new Error(`label not seen: ${l}`); return t; };
  const taps = ev.taps.filter((t) => t.type === 'down').map((d) => ({ ...d, up: ev.taps.find((u) => u.type === 'up' && u.t >= d.t).t }));
  const swipes = ev.taps.filter((t) => t.type === 'swipe');
  const src = (tk) => abs(`${dir}/f${String(Math.max(0, Math.min(Math.round(tk * FPS), len - 1))).padStart(5, '0')}.jpg`);
  const touch = (tk) => {
    let r = null;
    for (const tp of taps) if (tk >= tp.t - 0.02 && tk < tp.up + 0.3) r = { x: tp.x, y: tp.y, held: tk < tp.up, since: tk - tp.t, after: tk - tp.up, hold: tp.up - tp.t > 0.2 };
    for (const sw of swipes) {
      if (tk >= sw.t - 0.02 && tk < sw.t + sw.dur + 0.4) {
        const p = clamp((tk - sw.t) / sw.dur), k = 1 - (1 - p) ** 3, end = sw.t + sw.dur + 0.07;
        r = { x: sw.x, y: lerp(sw.y0, sw.y1, k), held: tk < end, since: tk - sw.t, after: tk - end, hold: false };
      }
    }
    return r;
  };
  return { dir, ev, len, label, taps, swipes, src, touch, view: ev.view };
}
// The status bar clock: Friday 6:09 until the take's clock reaches Saturday (the 'clock' event with d = 1), then 8:10.
const SAT_AT = loadTake(TAKE4).ev.taps.find((e) => e.type === 'clock' && e.d >= 1).t;
const TIME = (tk) => (tk >= SAT_AT ? '8:10' : '6:09');

// ---- state helpers
const nt = (i, text, t, t0, o = {}) => (t < t0 ? null : { i, text, k: clamp((t - t0) / 0.12), x: o.x ?? 60, y: o.y ?? 150, w: o.w ?? 960, align: o.align ?? 'center' });
const s = (name, at, db, extra = {}) => (at == null || at < 0 ? [] : [{ type: 'sample', name, at: +at.toFixed(4), db, ...extra }]);
const END_LEN = 2.4, LOCK_AT = -0.16;
const endSfx = (c) => [
  ...s('swoosh-in', c + LOCK_AT + 0.12 - 0.137, -19, { duck: 3 }),
  ...s('boom', c + LOCK_AT + 0.12, -17),
  ...s('place', c + LOCK_AT + 0.12, -20),
  ...s('pop-1', c + LOCK_AT + 0.45, -16),
];

// ---- P1: the phone. cam() places it; phone() wraps it as page state.
const CW = 1080, CH = 1920;
function cam(p) {
  const e = p.scale * (p.zoom ?? 1);
  if (750 * e > 1040 + 1e-6) throw new Error(`phone too wide: ${750 * e}`);
  let top = p.top != null ? p.top : p.anchorY - e * (14 + 70 + p.fy * 1535);
  if (p.topMax != null) top = Math.min(top, p.topMax);
  if (p.bottomGap != null) top = Math.max(top, (p.H ?? CH) - p.bottomGap - 1666 * e);
  top += p.lift || 0;
  return { e, left: CW / 2 - 375 * e, top };
}
function phone(p, mk, z) {
  const c = cam(p);
  return { L: c.left, T: c.top, e: c.e, swapK: p.swapK, tx: p.tiltX || 0, ty: p.tiltY || 0, z, layers: mk(c.e), glow: p.glow ? { cx: c.left + 375 * c.e, cy: c.top + 833 * c.e } : null,
    _log: { w: +(750 * c.e).toFixed(1), cx: +(c.left + 375 * c.e).toFixed(1), top: +c.top.toFixed(1), bottom: +(c.top + 1666 * c.e).toFixed(1) } };
}
const ringE = (tight, e, dur, k) => ({ ...ringFrac(tight, 1535 * e, 0.5 / dur), k, e });
const lay = (src, time, o = {}) => ({ src, time, ...o });
// The ground scrim: solid to hb + 24, then it fades. On when any phone's top is above thr.
const scrimIf = (phones, hb, thr = hb) => (hb != null && phones.some((p) => p._log.top < thr) ? { sc: hb + 24 } : null);

const ntw = (i, text, t, t0, t1, o) => { if (t < t0 || t >= t1 + 0.15) return null; const n = nt(i, text, t, t0, o); n.k = Math.min(n.k, 1 - clamp((t - t1) / 0.15)); return n; };

// ---- P2: headlines and measured boxes (measured once in the page; frame() reads .hb lazily)
const HDS = [], NTS = [];
const HD = (l1, l2, o = {}) => { const d = { l1, l2, top: o.top ?? 170, sm: !!o.sm, left: o.left ?? 60, right: o.right ?? 60, f1: o.f1, f2: o.f2, lh: o.lh, nw: o.nw }; HDS.push(d); return d; };
const NTM = (text, w = 960, y = 150) => { const d = { text, w, y }; NTS.push(d); return d; };
function hdStates(t, seq) {
  const out = [];
  for (const q of seq) {
    const t1 = q.t1 ?? Infinity;
    if (t < q.t0 || t >= t1 + 0.15) continue;
    const first = q.t0 <= 0, d = q.def;
    out.push({ l1: d.l1, l2: d.l2, top: d.top, sm: d.sm, left: d.left, right: d.right, f1: d.f1, f2: d.f2, lh: d.lh, nw: d.nw,
      a1: first ? 1 : outC((t - q.t0) / 0.28), a2: first ? 1 : outC((t - q.t0 - 0.08) / 0.28), o: t >= t1 ? clamp((t - t1) / 0.15) : 0 });
  }
  return out;
}
const hdNow = (t, seq) => seq.find((q) => t >= q.t0 && t < (q.t1 ?? Infinity))?.def;

// ---- the page
const PAPER = '0 26px 50px #1A242E33,0 0 0 2px #1A242E10';
function pageHtml(dark, H) {
  const ICON = abs('design/branding/icon-1024.png');
  return `<!DOCTYPE html><html><head><meta charset="utf-8">
<link href="https://fonts.googleapis.com/css2?family=Outfit:wght@400;600;700&family=DM+Sans:opsz,wght@9..40,400;9..40,600&family=Roboto:wght@400;700&family=TikTok+Sans:wght@600&family=JetBrains+Mono:wght@700&family=Material+Icons+Round&display=block" rel="stylesheet">
<style>
*{margin:0;box-sizing:border-box}
html,body{width:${W}px;height:${H}px;overflow:hidden;font-family:Outfit,Roboto,sans-serif}
.i{font-family:"Material Icons Round";font-weight:normal;font-style:normal;line-height:1;display:inline-block;white-space:nowrap;font-feature-settings:'liga'}
.gnd{position:absolute;left:0;top:0;width:${W}px;height:${H}px}
body.light .gnd{background-color:#F3F1EC;background-image:linear-gradient(#1A242E0f 1.5px,transparent 1.5px),linear-gradient(90deg,#1A242E0f 1.5px,transparent 1.5px);background-size:56px 56px}
body.dark .gnd{background-color:#141A20;background-image:linear-gradient(#ffffff09 1.5px,transparent 1.5px),linear-gradient(90deg,#ffffff09 1.5px,transparent 1.5px);background-size:56px 56px}
#scrim{height:0;display:none;z-index:20}
#bg{position:absolute;inset:0;overflow:hidden;display:none;z-index:1;background:#000}
#bg img{position:absolute;left:0;top:0;filter:blur(22px);transform-origin:50% 50%}
#bg .dim{position:absolute;inset:0;background:#0000008c}
#glow{position:absolute;width:1200px;height:1700px;background:radial-gradient(closest-side,#5B5BD680,transparent);filter:blur(60px);z-index:5;display:none}
/* P1: the phone */
.ph{position:absolute;left:0;top:0;width:750px;height:1666px;transform-origin:0 0;display:none}
.bd{position:absolute;inset:0;border-radius:92px;background:#08090a;padding:14px}
body.light .bd{box-shadow:0 60px 120px #1A242E59,0 0 0 2px #1A242E14}
body.dark .bd{box-shadow:0 60px 120px #000a,0 0 0 3px #ffffff22}
.scr{width:722px;height:1638px;border-radius:80px;overflow:hidden;position:relative;background:#000}
.isl{position:absolute;top:18px;left:50%;width:182px;height:52px;margin-left:-91px;background:#000;border-radius:28px;z-index:9}
.lay{position:absolute;left:0;top:0;width:722px;height:1638px;overflow:hidden}
.scr .sb{position:absolute;left:0;right:0;top:0;height:70px;display:flex;justify-content:space-between;align-items:center;padding:8px 56px 0;font:600 26px "DM Sans",sans-serif;z-index:8}
.scr .sb .r{display:flex;gap:10px;align-items:center}.scr .sb .r .i{font-size:30px}
.lay img.im{position:absolute;left:0;top:70px;width:722px;height:1535px}
.hl{position:absolute;border-style:solid;border-color:#FF7A66;display:none}
.tc{position:absolute;border-radius:50%;border-style:solid;border-color:#ffffffb3;background:#ffffff59;pointer-events:none;display:none}
.trg{position:absolute;border-radius:50%;border-style:solid;border-color:#fff;pointer-events:none;display:none}
.chat{position:absolute;left:0;top:70px;width:722px;height:1568px;background:#fff;display:none}
.chead{height:120px;display:flex;align-items:center;gap:22px;padding:0 36px;border-bottom:2px solid #E8E6E1}
.chead .av{width:72px;height:72px;border-radius:50%;background:#E8E6E1;display:grid;place-items:center;font:600 36px/1 Outfit;color:#1A242E}
.chead b{display:block;font:600 46px/1.1 Outfit;color:#1A242E}
.chead small{display:block;font:400 32px/1.1 Outfit;color:#6C7883}
.cv{position:absolute;left:0;right:0;top:120px;bottom:0;overflow:hidden}
.ccol{padding:28px 30px 20px}
.bw{display:flex;margin-bottom:16px;overflow:visible}
.bw.out{justify-content:flex-end}
.bb{max-width:560px;border-radius:34px;padding:22px 30px;font:400 46px/1.25 Outfit,Roboto,sans-serif;word-wrap:break-word}
.bb.in{background:#ECEAE5;color:#1A242E;border-bottom-left-radius:12px;transform-origin:0 100%}
.bb.out{background:#1A242E;color:#fff;border-bottom-right-radius:12px;transform-origin:100% 100%}
.dots{display:flex;gap:12px;padding:14px 4px}
.dots i{width:18px;height:18px;border-radius:50%;background:#6C7883;display:block}
/* text */
.nt{position:absolute;z-index:50;text-wrap:balance;font:600 66px/1.38 "TikTok Sans",Roboto,sans-serif;display:none}
.nt span{color:#161823;background:#fff;padding:5px 22px 7px;border-radius:14px;-webkit-box-decoration-break:clone;box-decoration-break:clone}
#stack{position:absolute;left:60px;top:300px;width:960px;display:flex;flex-direction:column;gap:18px;z-index:50;text-align:center}
#stack .nt{position:static;display:block}
.hd{position:absolute;left:60px;right:60px;top:170px;text-align:center;z-index:51;display:none;letter-spacing:-.025em;text-wrap:balance}
.hd .l1{font:400 96px/1.0 Outfit,sans-serif}.hd .l2{font:700 104px/1.0 Outfit,sans-serif}
.hd.sm{text-align:left}.hd.sm .l1{font:400 64px/1.05 Outfit,sans-serif}.hd.sm .l2{font:700 76px/1.05 Outfit,sans-serif}
body.light .hd{color:#1A242E}body.light .hd .p{color:#CC4D3C}
body.dark .hd{color:#fff}body.dark .hd .p{color:#FF7A66}
#hdm,#ntm{visibility:hidden;top:-4000px}
.pill{position:absolute;z-index:40;display:none;padding:0 26px;height:128px;border-radius:28px;background:#fff;color:#1A242E;box-shadow:${PAPER};font:700 96px/128px "JetBrains Mono",monospace;white-space:nowrap;transform-origin:100% 100%}
/* C: the spreadsheet (generic) and the voice card */
#sheet{position:absolute;border-radius:40px;background:#fff;box-shadow:${PAPER};overflow:hidden;display:none;z-index:30;font:400 46px/1 Roboto,sans-serif;color:#1A242E}
#sheet .r{display:grid;grid-template-columns:400px 200px 360px;height:80px;border-bottom:1.5px solid #DDD9D2}
#sheet .r.h{background:#F0EEE9;font-weight:700}
#sheet .c{padding:0 22px;display:flex;align-items:center;border-right:1.5px solid #DDD9D2;white-space:nowrap;position:relative}
#sheet .c:last-child{border-right:0}
#sheet .c.act{outline:4px solid #1A242E;outline-offset:-4px;z-index:2}
#sheet .car{display:inline-block;width:3px;height:52px;background:#1A242E;margin-left:1px}
#card{position:absolute;border-radius:40px;overflow:hidden;box-shadow:${PAPER};display:none;z-index:30;background:#1B1F22}
#card img{position:absolute;left:0}
/* D: the receipt */
#slot{position:absolute;left:60px;top:240px;width:960px;height:34px;border-radius:17px;background:#0A0D10;z-index:35;display:none;box-shadow:0 0 0 2px #ffffff12}
#recw{position:absolute;left:110px;top:257px;width:860px;z-index:32;display:none;filter:drop-shadow(0 30px 60px #0008);transform-origin:50% 0}
#rec{position:relative;width:860px;background:#FBFAF6;overflow:hidden;font:700 44px/62px "JetBrains Mono",monospace;color:#1A242E}
#rec .l{position:absolute;left:40px;right:40px;height:62px;display:flex;justify-content:space-between;white-space:nowrap}
#rec .l.c{justify-content:center}
#rec .rule{border-top:3px dashed #1A242E;margin-top:30px;height:0;width:100%}
/* E */
#num{position:absolute;left:60px;top:170px;width:220px;height:220px;overflow:hidden;z-index:30;display:none}
#num div{position:absolute;left:0;top:0;font:700 220px/1 Outfit,sans-serif;color:#CC4D3C}
#air{position:absolute;z-index:45;display:none;align-items:center;gap:14px;padding:20px 34px 20px 26px;border-radius:999px;background:#fff;box-shadow:${PAPER};font:600 40px/1 Outfit,sans-serif;color:#1A242E;white-space:nowrap}
#air .i{font-size:46px;color:#5B5BD6}
/* end card */
/* R6 (C): the two cards drawn as html by the frame, and the sheet inside card 1 */
#cx{position:absolute;left:0;top:0;width:${W}px;height:${H}px;z-index:30;pointer-events:none}
#cx .abs{position:absolute}
#cx .row{position:absolute;display:flex;align-items:center;white-space:nowrap;color:#1A242E;font:600 44px/1 Outfit,sans-serif}
#cx .tm{position:absolute;text-align:center;font:700 56px/72px "JetBrains Mono",monospace;border-radius:20px}
#cx .x4{position:absolute;text-align:center;font:700 36px/52px Outfit,sans-serif;background:#E8E6E1;color:#1A242E;border-radius:999px}
#cx .sh{position:absolute;border:1.5px solid #DDD9D2;border-radius:14px;overflow:hidden;background:#fff;font:400 34px/1 Roboto,sans-serif;color:#1A242E}
#cx .sh .r{display:grid;grid-template-columns:45% 20% 35%;height:56px;border-bottom:1.5px solid #DDD9D2}
#cx .sh .r:last-child{border-bottom:0}
#cx .sh .r.h{background:#F0EEE9;font-weight:700}
#cx .sh .c{padding:0 16px;display:flex;align-items:center;border-right:1.5px solid #DDD9D2;white-space:nowrap}
#cx .sh .c:last-child{border-right:0}
#cx .sh .c.act{outline:4px solid #1A242E;outline-offset:-4px}
#cx .sh .car{display:inline-block;width:3px;height:40px;background:#1A242E;margin-left:1px}
#end{position:absolute;inset:0;z-index:60;display:none;overflow:hidden}
#end .lock{position:absolute;left:0;right:0;display:flex;flex-direction:column;align-items:center}
#end .row{display:flex;align-items:center;gap:34px}
#end .icon{width:168px;height:168px;border-radius:38px}
#end .wm{font:600 168px/1 Outfit,sans-serif;letter-spacing:-.02em;margin-top:-14px}
#end .tag{display:none}
#end .cta{margin-top:46px;border-radius:999px;padding:26px 60px;font:700 50px/1 Outfit,sans-serif}
body.light #end .icon{box-shadow:0 26px 50px #1A242E33}
body.light #end .wm{color:#1A242E}body.light #end .wm span{color:#CC4D3C}
body.light #end .cta{background:#fff;color:#1A242E;box-shadow:0 26px 50px #1A242E33,0 0 0 2px #1A242E10}
body.dark #end .icon{box-shadow:0 26px 50px #0008}
body.dark #end .wm{color:#fff}body.dark #end .wm span{color:#FF7A66}
body.dark #end .cta{background:#1A242E;color:#fff;box-shadow:0 26px 50px #0008}
</style></head><body class="${dark ? 'dark' : 'light'}">
<div class="gnd" id="g"></div>
<div id="bg"><img><div class="dim"></div></div>
<div id="glow"></div>
${[0, 1, 2].map((i) => `<div class="ph" id="ph${i}"><div class="bd"><div class="scr"><div class="isl"></div><div class="sb"><span class="tm"></span><span class="r"><span class="i sg"></span><span class="i">battery_full</span></span></div>${[0, 1].map(() => `<div class="lay"><img class="im"><div class="chat"><div class="chead"><div class="av">J</div><div><b>Ate Joy</b><small>online</small></div></div><div class="cv"><div class="ccol"></div></div></div><div class="hl"></div><div class="tc"></div><div class="trg"></div></div>`).join('')}</div></div></div>`).join('')}
<div class="gnd" id="scrim"></div>
<div id="sheet"></div><div id="cx"></div><div id="card"><img></div>
<div id="slot"></div><div id="recw"><div id="rec"></div></div>
<div id="num"><div id="na"></div><div id="nb"></div></div>
<div id="air"><span class="i">airplanemode_active</span>Airplane mode: On</div>
<div class="pill" id="p0"></div><div class="pill" id="p1"></div>
<div id="stack">${[0, 1, 2, 3].map((i) => `<div class="nt" id="s${i}"><span></span></div>`).join('')}</div>
${[0, 1, 2, 3, 4, 5, 6, 7].map((i) => `<div class="nt" id="n${i}"><span></span></div>`).join('')}
${[0, 1, 2].map((i) => `<div class="hd" id="hd${i}"></div>`).join('')}
<div class="hd" id="hdm"></div><div class="nt" id="ntm"><span></span></div>
<div id="end"><div class="lock" id="lock"><div class="row"><img class="icon" src="${ICON}"><div class="wm">typed<span>.</span></div></div><div class="tag"></div><div class="cta">Link in bio</div></div></div>
</body></html>`;
}

// ---- the page's script: runs in the browser, once per frame via window.render(st)
const ease3 = (x) => (x <= 0 ? 0 : x >= 1 ? 1 : 1 - (1 - x) ** 3);
const back3 = (x) => { if (x >= 1) return 1; if (x <= 0) return 0; const c = 1.7; return 1 + (c + 1) * (x - 1) ** 3 + c * (x - 1) ** 2; };
function pageMain(D) {
  const $ = (id) => document.getElementById(id);
  const mixh = (a, b, k) => '#' + [1, 3, 5].map((i) => Math.round(parseInt(a.substr(i, 2), 16) * (1 - k) + parseInt(b.substr(i, 2), 16) * k).toString(16).padStart(2, '0')).join('');
  const mixc = (a, b, k) => 'rgba(' + a.map((v, i) => Math.round(v + (b[i] - v) * k)).join(',') + ')';
  const peso = (t) => t.replace(/₱/g, '<span style="font-family:Roboto">₱</span>');
  const capHtml = (text) => peso(text).replace(/([.?!])$/, '<span class="p">$1</span>');
  const hdHtml = (h) => (h.l1 ? '<div class="l1">' + peso(h.l1) + '</div>' : '') + (h.l2 ? '<div class="l2">' + capHtml(h.l2) + '</div>' : '');
  const cl = (x) => Math.max(0, Math.min(1, x));
  async function load(img, src) { if (!src || img.dataset.src === src) return; img.dataset.src = src; img.src = src; await img.decode(); }
  // the status bar colours: the source's pixel at (6, 6), and at (6, height - 6)
  const cv = document.createElement('canvas'); cv.width = cv.height = 1;
  const cx = cv.getContext('2d', { willReadFrequently: true });
  const cache = {};
  const hex = (d) => '#' + [d[0], d[1], d[2]].map((v) => v.toString(16).padStart(2, '0')).join('');
  function colours(img) {
    const k = img.dataset.src;
    if (cache[k]) return cache[k];
    const px = (y) => { cx.clearRect(0, 0, 1, 1); cx.drawImage(img, 6, y, 1, 1, 0, 0, 1, 1); return cx.getImageData(0, 0, 1, 1).data; };
    const a = px(6), b = px(img.naturalHeight - 7);
    return (cache[k] = [hex(a), hex(b), (a[0] + a[1] + a[2]) / 3 > 128 ? '#1A242E' : '#E8EAEC']);
  }
  function drawHl(hl, r) {
    const k = r.k, a = r.hold ? Math.min(1, k / 0.12) : Math.min(1, k / 0.12, (1 - k) / 0.2), pulse = 1 + 0.03 * Math.sin(k * Math.PI * 3);
    Object.assign(hl.style, { display: 'block', left: r.x0 * 722 + 'px', top: (70 + r.y0 * 1535) + 'px', width: (r.x1 - r.x0) * 722 + 'px',
      height: (r.y1 - r.y0) * 1535 + 'px', borderWidth: 5 / r.e + 'px', borderRadius: 28 / r.e + 'px',
      boxShadow: '0 0 0 0 #FF7A6688,0 0 ' + 40 / r.e + 'px #FF7A6655', opacity: a, transform: 'scale(' + (pulse + 0.08 * (1 - ease(k / 0.2))) + ')' });
  }
  function drawTouch(l, tp) {
    const tc = l.querySelector('.tc'), rg = l.querySelector('.trg');
    if (!tp) { tc.style.display = 'none'; rg.style.display = 'none'; return; }
    const e = tp.e, d = 56 / e, x = tp.x * 722, y = 70 + tp.y * 1535;
    if (tp.held) {
      Object.assign(tc.style, { display: 'block', left: x - d / 2 + 'px', top: y - d / 2 + 'px', width: d + 'px', height: d + 'px', borderWidth: 2 / e + 'px', opacity: 1, transform: 'scale(' + (1 - 0.1 * ease(tp.since / 0.06)) + ')' });
      rg.style.display = 'none';
    } else {
      const r = cl(tp.after / 0.3), g = (56 + 74 * r) / e;
      tc.style.display = 'none';
      Object.assign(rg.style, { display: 'block', left: x - g / 2 + 'px', top: y - g / 2 + 'px', width: g + 'px', height: g + 'px', borderWidth: 2 / e + 'px', opacity: 0.5 * (1 - r) });
    }
  }
  function drawChat(el, c) {
    el.style.display = 'block';
    const col = el.querySelector('.ccol'), cvw = el.querySelector('.cv');
    const dots = c.typing ? '<div class="bw in" data-k="1"><div class="bb in"><div class="dots">' + [0, 1, 2].map((i) => '<i style="opacity:' + (0.35 + 0.65 * (0.5 + 0.5 * Math.sin(c.typing.t * 9 - i * 1.0))).toFixed(2) + '"></i>').join('') + '</div></div></div>' : '';
    col.innerHTML = c.items.map((b) => '<div class="bw ' + b.side + '" data-k="' + b.k + '"><div class="bb ' + b.side + '" style="transform:scale(' + (0.85 + 0.15 * back(b.k)) + ');opacity:' + Math.min(1, b.k * 3) + '">' + b.text + '</div></div>').join('') + dots;
    col.querySelectorAll('.bw').forEach((w) => { const k = +w.dataset.k, h = w.offsetHeight; if (k < 1) w.style.height = h * ease(Math.min(1, k * 2.5)) + 'px'; });
    const over = Math.max(0, col.offsetHeight - cvw.offsetHeight);
    col.style.transform = 'translateY(' + (-over) + 'px)';
  }
  async function drawLayer(l, o) {
    if (!o) { l.style.display = 'none'; return null; }
    l.style.display = 'block'; l.style.transform = 'translateY(' + (o.y || 0) + 'px)';
    const img = l.querySelector('img.im'), ch = l.querySelector('.chat');
    let top = '#fff', bot = '#fff', fg = '#1A242E';
    if (o.chat) { img.style.display = 'none'; drawChat(ch, o.chat); }
    else { ch.style.display = 'none'; img.style.display = 'block'; await load(img, o.src); [top, bot, fg] = colours(img); }
    l.style.background = 'linear-gradient(transparent 0 70px,' + bot + ' 70px)';
    const hl = l.querySelector('.hl');
    if (o.hl) drawHl(hl, o.hl); else hl.style.display = 'none';
    drawTouch(l, o.touch);
    return { top, fg, time: o.time, airplane: o.airplane };
  }
  async function drawPhone(i, p) {
    const el = $('ph' + i);
    if (!p) { el.style.display = 'none'; return; }
    Object.assign(el.style, { display: 'block', left: p.L + 'px', top: p.T + 'px', transform: 'scale(' + p.e + ')', zIndex: p.z ?? 10 + i });
    el.firstChild.style.transform = p.tx || p.ty ? 'perspective(' + 2600 / p.e + 'px) rotateX(' + p.tx + 'deg) rotateY(' + p.ty + 'deg)' : 'none';
    const ls = el.querySelectorAll('.lay'), info = [];
    for (let j = 0; j < 2; j++) info[j] = await drawLayer(ls[j], p.layers[j]);
    // one status bar: its colours crossfade between the two screens, its clock switches at the midpoint
    const a = info[0], b = info[1] || info[0], k = info[1] ? cl(p.swapK ?? 1) : 1, sb = el.querySelector('.sb'), cur = k < 0.5 ? a : b;
    sb.style.background = a === b ? a.top : mixh(a.top, b.top, k); sb.style.color = a === b ? a.fg : mixh(a.fg, b.fg, k);
    sb.querySelector('.tm').textContent = cur.time; sb.querySelector('.sg').textContent = cur.airplane ? 'airplanemode_active' : 'signal_cellular_alt';
  }
  function drawNts(list) {
    const used = new Set();
    for (const n of list || []) {
      used.add(n.i);
      const el = $('n' + n.i), k = ease(n.k);
      el.firstChild.innerHTML = peso(n.text);
      Object.assign(el.style, { display: 'block', left: n.x + 'px', top: n.y + 'px', width: n.w + 'px', textAlign: n.align, opacity: k,
        transform: 'scale(' + (0.9 + 0.1 * k) + ')', transformOrigin: n.align === 'left' ? '0 50%' : n.align === 'right' ? '100% 50%' : '50% 50%', whiteSpace: n.nowrap ? 'nowrap' : '' });
    }
    for (let i = 0; i < 8; i++) if (!used.has(i)) $('n' + i).style.display = 'none';
  }
  const styleHd = (el, h) => {
    if (!h.f1) return;
    el.querySelectorAll('.l1').forEach((d) => { d.style.fontSize = h.f1 + 'px'; d.style.lineHeight = h.lh; });
    el.querySelectorAll('.l2').forEach((d) => { d.style.fontSize = h.f2 + 'px'; d.style.lineHeight = h.lh; });
    el.style.whiteSpace = h.nw ? 'nowrap' : '';
  };
  function drawHds(list) {
    for (let i = 0; i < 3; i++) {
      const el = $('hd' + i), h = (list || [])[i];
      if (!h) { el.style.display = 'none'; continue; }
      el.className = 'hd' + (h.sm ? ' sm' : '');
      el.innerHTML = hdHtml(h); styleHd(el, h);
      Object.assign(el.style, { display: 'block', left: h.left + 'px', right: h.right + 'px', top: h.top + 'px' });
      const o = h.o || 0;
      [['.l1', h.a1], ['.l2', h.a2]].forEach(([q, a]) => { const d = el.querySelector(q); if (d) { d.style.opacity = a * (1 - o); d.style.transform = 'translateY(' + (40 * (1 - a) - 30 * o) + 'px)'; } });
    }
  }
  function drawSheet(sh) {
    const el = $('sheet');
    if (!sh) { el.style.display = 'none'; return; }
    Object.assign(el.style, { display: 'block', left: sh.x + 'px', top: sh.y + 'px', width: sh.w + 'px', height: sh.h + 'px' });
    const rows = [['Item', '₱', 'Category'], ...sh.cells];
    while (rows.length < 4) rows.push(['', '', '']);
    el.innerHTML = rows.map((r, ri) => '<div class="r' + (ri === 0 ? ' h' : '') + '">' + r.map((c, ci) => {
      const act = sh.act && sh.act[0] === ri - 1 && sh.act[1] === ci;
      return '<div class="c' + (act ? ' act' : '') + '">' + peso(c) + (act && sh.blink ? '<span class="car"></span>' : '') + '</div>';
    }).join('') + '</div>').join('');
  }
  async function drawCard(c) {
    const el = $('card');
    if (!c) { el.style.display = 'none'; return; }
    Object.assign(el.style, { display: 'block', left: c.x + 'px', top: c.y + 'px', width: c.w + 'px', height: c.h + 'px', borderRadius: (c.r ?? 40) + 'px', boxShadow: c.noShadow ? 'none' : '' });
    const img = el.firstChild;
    await load(img, c.src);
    Object.assign(img.style, { width: c.iw + 'px', height: c.ih + 'px', top: c.it + 'px' });
  }
  function drawRec(r) {
    const slot = $('slot'), w = $('recw'), rec = $('rec');
    if (!r) { slot.style.display = 'none'; w.style.display = 'none'; return; }
    slot.style.display = 'block'; w.style.display = 'block';
    let vis = 0;
    const lh = 62;
    rec.innerHTML = r.lines.map((l, j) => {
      vis += lh * Math.max(0, Math.min(1, r.prog - j));
      const top = 40 + j * lh;
      if (l.k === 'rule') return '<div class="l" style="top:' + top + 'px"><div class="rule"></div></div>';
      if (l.k === 'lr') return '<div class="l" style="top:' + top + 'px;font-size:' + (l.size || 44) + 'px"><span>' + peso(l.a) + '</span><span>' + peso(l.b) + '</span></div>';
      return '<div class="l c" style="top:' + top + 'px;font-size:' + (l.size || 44) + 'px">' + l.a + '</div>';
    }).join('');
    const Hp = Math.round(40 + vis + 30 + 12), Wp = 860;
    rec.style.height = Hp + 'px';
    const pts = ['0 0', Wp + ' 0', Wp + ' ' + (Hp - 12)];
    for (let x = Wp - 12, up = false; x >= 0; x -= 12, up = !up) pts.push(x + ' ' + (up ? Hp - 12 : Hp));
    rec.style.clipPath = 'polygon(' + pts.map((p) => p.replace(' ', 'px ') + 'px').join(',') + ')';
    const newest = 257 + 40 + vis;
    const shift = newest > 1500 ? newest - 1450 : 0;
    w.style.transform = 'translateY(' + (r.dy - shift) + 'px) rotate(' + r.rot + 'deg)';
  }
  window.measureHd = (d) => {
    const el = $('hdm');
    el.className = 'hd' + (d.sm ? ' sm' : '');
    el.innerHTML = hdHtml(d); styleHd(el, d);
    Object.assign(el.style, { display: 'block', left: d.left + 'px', right: d.right + 'px', top: '-4000px' });
    return el.getBoundingClientRect().height;
  };
  // R6: widths of a text in a font (canvas, with letter-spacing), and the numeral's metrics
  window.measureSpan = (font, text, ls) => { const c = document.createElement('canvas').getContext('2d'); c.font = font; c.letterSpacing = ls || '0px'; return c.measureText(text).width; };
  window.inkBox = (font, text, ls) => { const c = document.createElement('canvas').getContext('2d'); c.font = font; c.letterSpacing = ls || '0px'; const m = c.measureText(text); return { l: -m.actualBoundingBoxLeft, r: m.actualBoundingBoxRight }; };
  window.numMetrics = (fs) => {
    const c = document.createElement('canvas').getContext('2d'); c.font = '700 ' + fs + 'px Outfit';
    const m = c.measureText('H'), fa = m.fontBoundingBoxAscent, fd = m.fontBoundingBoxDescent;
    return { capH: m.actualBoundingBoxAscent, baseline: (fs - (fa + fd)) / 2 + fa, digits: ['1', '2', '3'].map((d) => c.measureText(d).width) };
  };
  window.measureEl = (id) => { const r = $(id).getBoundingClientRect(); return [r.left, r.top, r.width, r.height]; };
  window.measureNt = (d) => {
    const el = $('ntm');
    el.firstChild.innerHTML = peso(d.text);
    Object.assign(el.style, { display: 'block', width: d.w + 'px', left: '0px', top: '-4000px' });
    const h = el.getBoundingClientRect().height;
    el.style.width = 'max-content';
    return { h, tw: el.firstChild.getBoundingClientRect().width };
  };
  window.render = async (st) => {
    $('g').style.display = '';
    const bg = $('bg');
    if (st.bg) {
      bg.style.display = 'block'; bg.style.opacity = st.bg.op;
      const img = bg.querySelector('img');
      await load(img, st.bg.src);
      const sc = Math.max(D.W / 1236, D.H / 2628), w = 1236 * sc, h = 2628 * sc;
      Object.assign(img.style, { width: w + 'px', height: h + 'px', left: ((D.W - w) / 2) + 'px', top: ((D.H - h) / 2 + st.bg.dy) + 'px', transform: 'scale(1.12)' });
    } else bg.style.display = 'none';
    const ps = st.phones || [];
    for (let i = 0; i < 3; i++) await drawPhone(i, ps[i]);
    const gp = ps.find((p) => p && p.glow), gl = $('glow');
    if (gp) Object.assign(gl.style, { display: 'block', left: gp.glow.cx - 600 + 'px', top: gp.glow.cy - 850 + 'px' }); else gl.style.display = 'none';
    const sc = $('scrim');
    if (st.scrim) {
      const a = st.scrim.sc, f = st.scrim.f ?? 160;
      const m = 'linear-gradient(#000 ' + a + 'px,rgba(0,0,0,.93) ' + (a + 0.45 * f) + 'px,transparent ' + (a + f) + 'px)';
      Object.assign(sc.style, { display: 'block', height: (a + f) + 'px', webkitMaskImage: m, maskImage: m });
    } else sc.style.display = 'none';
    drawSheet(st.sheet);
    $('cx').innerHTML = st.cx || '';
    await drawCard(st.card);
    drawRec(st.rec);
    const num = $('num');
    if (st.num) {
      num.style.display = 'block';
      const g = st.num.g || { x: 60, y: 170, w: 220, h: 220, fs: 220 };
      Object.assign(num.style, { left: g.x + 'px', top: g.y + 'px', width: g.w + 'px', height: g.h + 'px' });
      const a = $('na'), b = $('nb'), k = ease(st.num.k);
      for (const d of [a, b]) { d.style.fontSize = g.fs + 'px'; d.style.lineHeight = '1'; d.style.height = g.h + 'px'; }
      a.textContent = st.num.a ?? ''; b.textContent = st.num.b;
      a.style.display = st.num.a && st.num.k < 1 ? 'block' : 'none';
      a.style.transform = 'translateY(' + (-g.h * k) + 'px)'; b.style.transform = 'translateY(' + (g.h * (1 - k)) + 'px)';
    } else num.style.display = 'none';
    const air = $('air');
    if (st.air) Object.assign(air.style, { display: 'flex', left: st.air.x + 'px', top: st.air.y + 'px', opacity: Math.min(1, st.air.k * 3), transform: 'translate(-50%,0) rotate(' + (st.air.rot ?? -3) + 'deg) scale(' + (0.6 + 0.4 * back(st.air.k)) + ')' }); else air.style.display = 'none';
    for (let i = 0; i < 2; i++) {
      const p = (st.pills || []).find((q) => q.id === i), el = $('p' + i);
      if (!p) { el.style.display = 'none'; continue; }
      el.textContent = p.text;
      Object.assign(el.style, { display: 'block', left: p.x + 'px', top: p.y + 'px', transform: 'translate(-100%,-100%) scale(' + (p.sc ?? 1) + ')',
        background: p.green ? mixc([255, 255, 255], [60, 160, 107], p.green) : '#fff', color: p.green ? mixc([26, 36, 46], [255, 255, 255], p.green) : '#1A242E' });
    }
    if (st.stack) {
      $('stack').style.display = 'flex';
      Object.assign($('stack').style, { transform: 'translateY(' + (st.stack.drop * 80) + 'px)', opacity: 1 - st.stack.drop });
      st.stack.lines.forEach((l, i) => {
        const el = $('s' + i), k = ease(l.k);
        el.firstChild.innerHTML = peso(l.text);
        Object.assign(el.style, { visibility: l.k > 0 ? 'visible' : 'hidden', opacity: k, transform: 'scale(' + (0.9 + 0.1 * k) + ')' });
      });
    } else $('stack').style.display = 'none';
    drawNts(st.nts);
    drawHds(st.hds);
    const end = $('end');
    if (st.e != null) { end.style.display = 'block'; $('lock').style.top = D.lockTop + 'px'; lockIn(st.e, D.lockAt + 0.06); } else end.style.display = 'none';
  };
}

// ---- the sound and the picture, shared by A-F
const BED = { A: 'day-eleven', B: 'manila-sitcom-bounce', C: 'stopwatch', D: 'long-receipt', E: 'top-three', F: 'all-done' };
const LVL = { B: -27, C: -24, F: -32 };
const SLUG = { A: 'storytime', B: 'chat', C: 'race', D: 'receipt', E: 'listicle', F: 'satisfying' };
const SLIPS = [
  ['Lunch out', 'Food', 301], ['Phone load', 'Bills', 299], ['Jeep', 'Transport', 40], ['Groceries', 'Groceries', 1240],
  ['Food delivery', 'Food', 465], ['Pharmacy', 'Health', 620], ['Coffee', 'Food', 160], ['Dinner with the barkada', 'Food', 1235],
  ['Coffee', 'Food', 160], ['Grab', 'Transport', 180], ['Lunch', 'Food', 250], ['Kape', 'Food', 140],
];
if (SLIPS.reduce((a, x) => a + x[2], 0) !== 5090) throw new Error('slips must add up to 5,090');
const NOBG = -40; // bottomGap: the phone's bottom edge is at y >= 1960 (it bleeds off the bottom)
const endStills = (c) => [c - 0.05, c, c + 0.1, c + 0.2, c + 0.3, c + END_LEN - 0.05];

// ================= A: text storytime =================
function fmtA() {
  const H = 1920, bed = BEDS('day-eleven'), P = bed.period, M = loadTake(MONEY);
  const START = M.label('Listening…') + 0.4;
  const tL = [0, 2, 4, 6].map((i) => i * P), tDrop = 7 * P, tRise = 8 * P;
  const tT1 = tRise + 3.78, tCat = tT1, tHome = tCat + 2.4, cardAt = tHome + 2.6;
  const LINES = ['nag-sahod ako nung 1st', 'day 11 pa lang', '₱5,090 na nagastos ko', 'saan napunta??'];
  // Only the stretches where every visible card already shows its final label (no "Other", no "Grab then lunch", no "Lunch then kape").
  const SEGS = [[START, 2.25], [2.95, 3.65], [4.2, 4.85], [5.35, 6.25]];
  const takeAt = (u) => { for (const g of SEGS) { if (u < g[1] - g[0]) return g[0] + u; u -= g[1] - g[0]; } return SEGS.at(-1)[1] - 0.001; };
  const segStart = (k) => SEGS.slice(0, k).reduce((a, g) => a + g[1] - g[0], 0);
  const NT = [NTM('kaya sinasabi ko na lang gastos ko', 960, 300), NTM('kalahati pala, Food', 960, 300), NTM('ngayon alam ko na: ₱1,228 a day hanggang sahod', 960, 300)];
  const scene = (t, start, dur, fy, z, frozen, mk) => {
    const tt = Math.min(t, frozen ?? 1e9), u = tt - start;
    return phone({ scale: 1.16, zoom: 1 + 0.04 * clamp(u / dur), fy, anchorY: 1150, topMax: 640, bottomGap: NOBG, lift: 1400 * (1 - outC((t - start) / 0.35)) }, (e) => mk(e, tt), z);
  };
  const RD = 1.6;
  const ringed = (src, tight, start) => (e, tt) => { const k = (tt - (start + 0.35)) / RD; return [lay(src, '6:09', k >= 0 && k < 1 ? { hl: ringE(tight, e, RD, k) } : {})]; };
  const frame = (t) => {
    const st = { t, dark: true };
    if (t >= cardAt) { st.e = t - cardAt; return st; }
    const nts = [];
    if (t < tDrop + 0.15) st.stack = { lines: LINES.map((x, i) => ({ text: x, k: i === 0 ? 1 : clamp((t - tL[i]) / 0.12) })), drop: clamp((t - tDrop) / 0.15) };
    if (t < tRise + 0.3) st.bg = { src: scr('home_609pm'), op: 1 - ease((t - tRise) / 0.3), dy: -60 * clamp(t / tRise) };
    const ps = [];
    if (t >= tRise && t < tCat + 0.35) ps[0] = scene(t, tRise, tCat - tRise, mid(BOX.transc), 10, tCat, (e, tt) => [lay(M.src(takeAt(Math.max(0, tt - tRise))), '6:09')]);
    if (t >= tCat && t < tHome + 0.35) ps[1] = scene(t, tCat, 2.4, mid(BOX.cats), 11, tHome - 0.001, ringed(scr('m_categories'), BOX.cats, tCat));
    if (t >= tHome) ps[2] = scene(t, tHome, 2.6, mid(BOX.home), 12, null, ringed(scr('home_609pm'), BOX.home, tHome));
    st.phones = ps;
    let cur = null;
    // one caption at a time: the old one fades out over 0.15 s, then the new one enters
    for (const [d, text, t0, t1] of [[NT[0], 'kaya sinasabi ko na lang gastos ko', tDrop + 0.15, tCat], [NT[1], 'kalahati pala, Food', tCat + 0.15, tHome], [NT[2], 'ngayon alam ko na: ₱1,228 a day hanggang sahod', tHome + 0.15, Infinity]]) {
      const n = ntw(0, text, t, t0, t1, { y: 300 });
      if (n) { nts.push(n); cur = d; }
    }
    const real = ps.filter(Boolean);
    if (cur) st.scrim = scrimIf(real, cur.hb, cur.hb + 24);
    st.nts = nts.filter(Boolean);
    return st;
  };
  const sfx = [
    ...tL.flatMap((a) => s('click', a, -16)), ...s('click', tDrop, -16),
    ...s('whoosh-soft', tDrop, -20), ...s('swish', tRise - 0.02, -17),
    ...s('pop-1', tRise + segStart(1), -15), ...s('pop-2', tRise + segStart(2), -23), ...s('pop-3', tRise + segStart(3), -20),
    ...s('pop-1', tCat + 0.35, -16, { duck: 3 }), ...s('pop-1', tHome + 0.35, -16, { duck: 3 }),
  ];
  console.log(`A: take scene ${tRise.toFixed(3)}..${tCat.toFixed(3)}`);
  return { H, dark: true, bed, cardAt, frame, sfx, lockTop: 700, polish: tCat + 1.15, take: [tRise, tCat],
    stills: [0, tL[1] + 0.2, tL[2] + 0.2, tL[3] + 0.2, tDrop + 0.07, tDrop + 0.2, tRise + 0.2, tRise + 1.5, tT1 - 0.4, tCat + 0.1, tCat + 0.2, tCat + 1.15, tHome + 0.1, tHome + 0.2, tHome + 1.15, ...endStills(cardAt)] };
}

// ================= B: chat skit =================
function fmtB() {
  const H = 1920, bed = BEDS('manila-sitcom-bounce'), T = loadTake(TAKE4);
  const tOut1 = 5.2, tIn2 = 8.65, tOut2 = 11.7, tChip = 11.9, tPh2 = 12.8, tIn3 = 15.1, cardAt = 18.0;
  const takeA = 1.25, takeAEnd = T.label('TASKPay MeralcoTomorrow') + 0.9;
  if (Math.abs(tIn2 - (tOut1 + takeAEnd - takeA)) > 0.05) throw new Error('B timeline: take 1 does not fit');
  const takeB = 20.6;
  const BUB = [
    [0.2, 'in', 'uy bayad mo na Meralco?'], [1.4, 'out', 'huh. kailan due?'], [2.5, 'in', 'BUKAS'], [3.3, 'in', 'last month muntik na tayo maputulan ha'], [4.5, 'out', 'wait lang'],
    [tIn2 + 0.5, 'out', 'naka-remind na. bukas.'], [tIn2 + 1.7, 'in', 'sana all'],
    [tIn3 + 0.4, 'out', 'bayad na po'], [tIn3 + 1.5, 'in', 'wow. first time'],
  ];
  const RD = 0.9, tapM = T.taps[7], ringA = tapM.t;
  const H1 = HD('', 'Sinabi ko lang.', { top: 120 }), H2 = HD('', 'Bayad na.', { top: 120 }), H3 = HD('kinabukasan', 'Sat, Dec 12.', { top: 760 });
  const seq = [{ def: H1, t0: tOut1 + 0.1, t1: tIn2 }, { def: H2, t0: tPh2 + 0.1, t1: tIn3 }, { def: H3, t0: tChip, t1: tPh2 }];
  const chatLay = (t) => {
    const items = BUB.filter((b) => t >= b[0]).map((b) => ({ side: b[1], text: b[2], k: clamp((t - b[0]) / 0.3) }));
    const nextIn = BUB.find((b) => b[1] === 'in' && b[0] > t && b[0] - t <= 0.5) || (t < 0.2 ? BUB[0] : null);
    return { chat: { items, typing: nextIn && (nextIn[0] - t <= 0.5) ? { t } : null }, time: '6:09' };
  };
  const SEG = [0, tOut1, tIn2, tOut2, tIn3];
  const kindOf = (i) => (i % 2 === 0 ? 'chat' : i === 1 ? 'app1' : 'app2');
  const appLay = (kind, t, e) => {
    if (kind === 'app1') { const tk = Math.min(takeA + Math.max(0, t - tOut1), takeAEnd); return lay(T.src(tk), '6:09'); }
    const tk = Math.min(takeB + Math.max(0, t - tPh2), 22.9), k = (tk - ringA) / RD;
    const o = { touch: (() => { const tp = T.touch(tk); return tp && { ...tp, e }; })() };
    if (k >= 0 && k < 1) o.hl = ringE(BOX.meralco, e, RD, k);
    return lay(T.src(tk), '8:10', o);
  };
  const frame = (t) => {
    const st = { t, dark: false };
    if (t >= cardAt) { st.e = t - cardAt; return st; }
    let i = 0; SEG.forEach((x, j) => { if (t >= x) i = j; });
    const kind = kindOf(i), since = t - SEG[i];
    // camera: zoom follows the app scene it belongs to
    let zoom = 1, fy = 0.5, anchorY = 960, lift = 0;
    const zf = (t0, t1, f) => { fy = f; anchorY = 1050; return 1 + 0.15 * clamp((t - t0) / (t1 - t0)); };
    if (kind === 'app1') zoom = zf(tOut1, tIn2, mid(BOX.transc));
    else if (kind === 'app2') { zoom = t < tPh2 ? 1 : zf(tPh2, tIn3, mid(BOX.meralco)); if (t >= tOut2) lift = t < tPh2 ? 1800 * (clamp((t - tOut2) / 0.3)) ** 2 : 1800 * (1 - outC((t - tPh2) / 0.35)); }
    else if (i === 2) { const z0 = 1.15; fy = mid(BOX.transc); anchorY = 1050; zoom = lerp(z0, 1, ease(since / 0.35)); }
    else if (i === 4) { fy = mid(BOX.meralco); anchorY = 1050; zoom = lerp(1.15, 1, ease(since / 0.35)); }
    const e0 = null; void e0;
    const mk = (e) => {
      const slide = (k) => 1638 * (1 - outC(k));
      if (kind === 'chat') {
        const under = i === 0 ? null : (i === 2 ? appLay('app1', tIn2, e) : appLay('app2', tIn3, e));
        if (under && since < 0.35) return [under, { ...chatLay(t), y: slide(since / 0.35) }];
        return [chatLay(t)];
      }
      if (kind === 'app1') return since < 0.35 ? [chatLay(t), { ...appLay('app1', t, e), y: slide(since / 0.35) }] : [appLay('app1', t, e)];
      // app2: the chat drops with the phone, the Saturday screen is already on it when it comes back
      return t < tOut2 + 0.3 ? [chatLay(t)] : [appLay('app2', t, e)];
    };
    const swapK = (kind === 'chat' ? i > 0 : kind === 'app1') && since < 0.35 ? since / 0.35 : 1;
    st.phones = [phone({ scale: 0.88, zoom, fy, anchorY, topMax: 330, bottomGap: 120, lift, swapK }, mk, 10)];
    st.hds = hdStates(t, seq);
    const cur = hdNow(t, seq);
    if (cur && cur !== H3) st.scrim = scrimIf(st.phones, cur.hb);
    return st;
  };
  const sfx = [
    ...BUB.flatMap((b) => (b[1] === 'in' ? s('pop-2', b[0], -20) : s('click', b[0], -19))),
    ...[tOut1, tIn2, tOut2, tPh2, tIn3].flatMap((a) => s('whoosh-soft', a, -20)),
    ...s('pop-1', tOut1 + T.label('TASK') - takeA, -15),
    ...s('tap', tPh2 + T.taps[7].t - takeB, -15), ...s('pop-1', tPh2 + ringA - takeB, -16, { duck: 3 }),
  ];
  const tRing = tPh2 + ringA - takeB;
  return { H, dark: false, bed, cardAt, frame, sfx, lockTop: 700, polish: tRing + 0.45,
    stills: [0, 0.9, 3.0, 4.9, tOut1 + 0.15, tOut1 + 0.2, tOut1 + 0.6, tOut1 + 2.9, tIn2 - 0.05, tIn2 + 0.15, tIn2 + 0.2, tIn2 + 1.9, tOut2 + 0.2, tChip + 0.3, tPh2 + 0.2, tPh2 + 1.0, tRing + 0.45, tIn3 - 0.05, tIn3 + 0.15, tIn3 + 0.2, tIn3 + 2.3, ...endStills(cardAt)] };
}

// ================= C: split-screen race, stacked =================
function fmtC() {
  const H = 1920, bed = BEDS('stopwatch'), P = bed.period, M = loadTake(MONEY);
  const tR = 3 * P;
  const speech = M.ev.speechAt, doneDur = M.label('₱140') - speech;
  const endTake = M.label('₱140') + 0.5;
  const ROWS = [['Grab', '180', 'Transport'], ['Lunch', '250', 'Food'], ['Kape', '140', 'Food']];
  const ops = [], sel = [];
  let sim = 0, cell = 0;
  ROWS.forEach((row, r) => row.forEach((word, c) => {
    if (cell > 0) { sel.push({ s: sim + 0.3, r, c }); sim += 0.6; }
    const keys = (r === 0 && c === 2) ? [...'Trasnport'].map((ch) => ['c', ch]).concat(Array(6).fill(['bs', '']), [...'nsport'].map((ch) => ['c', ch])) : [...word].map((ch) => ['c', ch]);
    for (const [op, ch] of keys) { sim += 1 / 3; ops.push({ s: sim, r, c, op, ch }); }
    cell++;
  }));
  const TOTAL_SIM = sim;
  const tDone = tR + doneDur, tFF = tDone + 1.0, simFF = tFF - tR;
  const real = (sm) => (sm <= simFF ? tR + sm : tFF + (sm - simFF) / 4);
  const simAt = (t) => (t <= tFF ? Math.max(0, t - tR) : simFF + 4 * (t - tFF));
  const tEndL = real(TOTAL_SIM), tRes = tEndL + 0.4, cardAt = tRes + 1.6 + 0.25;
  const fmtT = (v) => v.toFixed(1) + ' s';
  console.log(`C: type it ${TOTAL_SIM.toFixed(3)} s, say it ${doneDur.toFixed(3)} s; race ${tR.toFixed(2)}, right done ${tDone.toFixed(2)}, x4 from ${tFF.toFixed(2)}, left done ${tEndL.toFixed(2)}`);
  const cellsAt = (sm) => {
    const cells = ROWS.map(() => ['', '', '']);
    for (const o of ops) if (o.s <= sm + 1e-9) { if (o.op === 'c') cells[o.r][o.c] += o.ch; else cells[o.r][o.c] = cells[o.r][o.c].slice(0, -1); }
    let act = [0, 0];
    const last = ops.filter((o) => o.s <= sm + 1e-9).pop();
    if (last) act = [last.r, last.c];
    for (const q of sel) if (q.s <= sm) act = [q.r, q.c];
    return { cells, act };
  };
  // R6 layout: two cards under a two-line headline (all numbers are canvas px)
  const HL = { top: 150, left: 64, right: 64, f1: 60, f2: 68, lh: 1.1, nw: true };
  const T1 = HD('same 3 gastos.', 'sino mas mabilis?', HL), T2 = HD(`type it: ${fmtT(TOTAL_SIM)}`, `say it: ${fmtT(doneDur)}.`, HL);
  const seq = [{ def: T1, t0: 0, t1: tRes }, { def: T2, t0: tRes }];
  // The handle of the voice sheet on the take frame at 'Got it: 3 expenses' (measured: y 1258-1270 of 2628).
  const CROP = 1258 - 12;
  const CX0 = 64, CWD = 952, PADC = 28, IX = CX0 + PADC, IW = CWD - 2 * PADC, CS = IW / 1236, ROWH = 88, SHH = 224, KAPE_END = 2352, CROP_END = KAPE_END + 24;   // R6b: the window ends 24 source px below the Kape row
  const lunchT = real(ops.filter((o) => o.r === 1 && o.c === 0).at(-1).s) + 0.15;
  let LW = null;                                           // label widths, measured in the page
  const measure = async (page) => { LW = await page.evaluate(() => ({ type: window.measureSpan('600 44px Outfit', 'type it'), say: window.measureSpan('600 44px Outfit', 'say it'), done: window.measureSpan('600 44px Outfit', 'done') })); };
  const mixc = (a, b2, k) => '#' + [0, 1, 2].map((i) => Math.round(a[i] + (b2[i] - a[i]) * k).toString(16).padStart(2, '0')).join('');
  const geo = () => {
    const hb = T1.hb, y1 = hb + 56, h1 = PADC + ROWH + 20 + SHH + PADC, y2 = y1 + h1 + 40, winY = y2 + PADC + ROWH + 20, winH = (CROP_END - CROP) * CS, h2 = PADC + ROWH + 20 + winH + PADC;
    return { hb, y1, h1, y2, h2, row1: y1 + PADC, row2: y2 + PADC, shY: y1 + PADC + ROWH + 20, winY, winH };
  };
  let asserted = false;
  const assertLayout = () => {
    const g = geo(), res = [];
    const chk = (name, ok, v) => { res.push(`${ok ? 'PASS' : 'FAIL'} ${name}: ${v}`); if (!ok) throw new Error(`C layout assertion failed: ${name} ${v}`); };
    const pwMax = '21.8 s'.length * 33.6 + 44;
    chk('side margins >= 64', CX0 >= 64 && 1080 - (CX0 + CWD) >= 64, `left ${CX0}, right ${1080 - CX0 - CWD}`);
    chk('headline top 150, to card 1 = 56', g.y1 - g.hb === 56, `hb ${g.hb.toFixed(1)}, card1 top ${g.y1.toFixed(1)}`);
    chk('card gap 40', Math.abs(g.y2 - (g.y1 + g.h1) - 40) < 0.01, `${(g.y2 - g.y1 - g.h1).toFixed(1)}`);
    chk('card 2 bottom <= 1800 (= window bottom + 28)', g.y2 + g.h2 <= 1800 && Math.abs(g.y2 + g.h2 - (g.winY + g.winH + PADC)) < 0.01, `card 2 bottom ${(g.y2 + g.h2).toFixed(1)}, window ${g.winY.toFixed(1)}..${(g.winY + g.winH).toFixed(1)}`);
    chk('inside-card gaps >= 20', 20 >= 20 && PADC >= 20, `row->content 20, padding ${PADC}`);
    const pl = IX + IW - pwMax, badgeL = pl - 20 - 76;
    chk('label vs x4 badge gap >= 20', badgeL - (IX + LW.type) >= 20, `${(badgeL - IX - LW.type).toFixed(1)}`);
    chk('label+done vs timer gap >= 20', pl - (IX + LW.say + 16 + LW.done) >= 20, `${(pl - IX - LW.say - 16 - LW.done).toFixed(1)}`);
    const ww = IW, scale = CS, top = CROP, bottom = CROP + g.winH / scale;
    chk('say-it window shows transcript + all 3 money rows, ends 24 below Kape (no nav/FAB)', top <= 1380 && Math.abs(bottom - CROP_END) < 0.01 && bottom - KAPE_END === 24, `source y ${top}..${bottom.toFixed(0)} (transcript from ~1380, last row ends 2352)`);
    chk('window width = card inner width', ww === CWD - 56, `${ww}`);
    console.log('C layout assertions\n' + res.join('\n'));
    fs.mkdirSync(`${B}/format-C`, { recursive: true });
    fs.writeFileSync(`${B}/format-C/layout.txt`, res.join('\n') + `\n${JSON.stringify(g)}\n`);
  };
  const cellHtml = (c) => c.replace(/₱/g, '<span style="font-family:Roboto">₱</span>');
  const frame = (t) => {
    const st = { t, dark: false };
    if (t >= cardAt) { st.e = t - cardAt; return st; }
    if (!asserted) { asserted = true; assertLayout(); }
    const g = geo();
    const sm = Math.min(TOTAL_SIM, simAt(t));
    const { cells, act } = cellsAt(sm);
    const fin = sm >= TOTAL_SIM - 1e-9;
    const blink = Math.floor(t * 2.2) % 2 === 0;
    const tk = t < tR ? speech : Math.min(speech + (t - tR), endTake);
    st.card = { x: IX, y: g.winY, w: IW, h: g.winH, src: M.src(tk), iw: IW, ih: 2628 * CS, it: -CROP * CS, r: 36, noShadow: true };
    const rv = Math.min(Math.max(0, tk - speech), doneDur), gr = clamp((t - tDone) / 0.15);
    const tt = fmtT(sm), tt2 = fmtT(rv);
    const pill = (txt, rowY, green) => {
      const pw = txt.length * 33.6 + 44;
      return { l: IX + IW - pw, html: `<div class="tm" style="left:${IX + IW - pw}px;top:${rowY + 8}px;width:${pw}px;height:72px;background:${mixc([243, 241, 236], [60, 160, 107], green)};color:${mixc([26, 36, 46], [255, 255, 255], green)}">${txt}</div>` };
    };
    const p1 = pill(tt, g.row1, 0), p2 = pill(tt2, g.row2, gr);
    const card = (y, h) => `<div class="abs" style="left:${CX0}px;top:${y}px;width:${CWD}px;height:${h}px;border-radius:28px;background:#fff;box-shadow:${PAPER}"></div>`;
    let html = card(g.y1, g.h1) + card(g.y2, g.h2);
    html += `<div class="row" style="left:${IX}px;top:${g.row1}px;height:${ROWH}px">type it</div>`;
    const doneK = t >= tDone && t < tRes ? ease3(clamp((t - tDone) / 0.12)) : 0;
    html += `<div class="row" style="left:${IX}px;top:${g.row2}px;height:${ROWH}px">say it<span style="margin-left:16px;opacity:${doneK}">done</span></div>`;
    html += p1.html + p2.html;
    if (t >= tFF && sm < TOTAL_SIM - 1e-9) html += `<div class="x4" style="left:${p1.l - 20 - 76}px;top:${g.row1 + 18}px;width:76px;height:52px;opacity:${ease3(clamp((t - tFF) / 0.12))}">×4</div>`;
    const rows = [['Item', '₱', 'Category'], ...cells];
    html += `<div class="sh" style="left:${IX}px;top:${g.shY}px;width:${IW}px;height:${SHH}px">` + rows.map((r, ri) => `<div class="r${ri === 0 ? ' h' : ''}">` + r.map((c, ci) => {
      const a = !fin && act[0] === ri - 1 && act[1] === ci;
      return `<div class="c${a ? ' act' : ''}">${cellHtml(c)}${a && blink ? '<span class="car"></span>' : ''}</div>`;
    }).join('') + '</div>').join('') + '</div>';
    st.cx = html;
    st.hds = hdStates(t, seq);
    st.phones = [];
    return st;
  };
  const ticks = ops.filter((o, i) => i % 3 === 2);
  const sfx = [
    ...ticks.flatMap((o) => s('tap', real(o.s), -24, { pan: -0.4 })),
    ...s('pop-1', tR + M.label('₱180') - speech, -15, { pan: 0.4 }), ...s('pop-2', tR + M.label('₱250') - speech, -23, { pan: 0.4 }), ...s('pop-3', tR + M.label('₱140') - speech, -20, { pan: 0.4 }),
    ...s('pop-2', tDone, -14, { duck: 3 }), ...s('whoosh-soft', tFF, -20), ...s('click', tEndL, -15), ...s('pop-1', tRes, -15),
  ];
  return { H, dark: false, bed, cardAt, frame, sfx, lockTop: 700, polish: lunchT, measure,
    stills: [0, tR + 0.2, tR + 1.5, lunchT, tDone + 0.2, tFF + 0.4, (tFF + tEndL) / 2, tEndL + 0.15, tRes + 0.2, tRes + 0.5, tRes + 1.4, ...endStills(cardAt)] };
}

// ================= D: receipt print =================
function fmtD() {
  const H = 1920, bed = BEDS('long-receipt');
  const name = (n) => n.slice(0, 16).trimEnd();
  const lines = [
    { k: 't', a: 'SAAN NAPUNTA?', size: 57, d: 0.4 }, { k: 't', a: 'DEC 1 - 11', d: 0.4 }, { k: 'rule', d: 0.4 },
    ...SLIPS.map(([n, , a]) => ({ k: 'lr', a: name(n), b: '₱' + a.toLocaleString('en-US'), d: 0.22 })),
    { k: 'rule', d: 0.3 }, { k: 'lr', a: 'TOTAL', b: '₱5,090.00', size: 57, d: 0.5 }, { k: 'lr', a: 'LEFT TO SAHOD', b: '4 DAYS', d: 0.5 },
  ];
  let acc = 0; const ends = lines.map((l, j) => (j === 0 ? 0 : (acc += l.d)));
  const starts = lines.map((l, j) => ends[j] - l.d);
  const tLast = ends.at(-1), tTear = tLast + 0.6, tFall = tTear + 0.12, tFallEnd = tFall + 0.4;
  const tP1 = tFallEnd + 0.1, tP2 = tP1 + 2.6, cardAt = tP2 + 2.6;
  const C1 = HD('Ayan.', 'Food pala.'), C2 = HD('Ngayon,', 'may limit na.');
  const seq = [{ def: C1, t0: tP1 + 0.1, t1: tP2 }, { def: C2, t0: tP2 }];
  const RD = 1.6;
  const scene = (t, start, screen, tight, z, frozen) => {
    const tt = Math.min(t, frozen ?? 1e9), u = tt - start;
    return phone({ scale: 1.16, zoom: 1 + 0.04 * clamp(u / 2.6), fy: mid(tight), anchorY: 1150, topMax: 640, bottomGap: NOBG, lift: 1400 * (1 - outC((t - start) / 0.35)) },
      (e) => { const k = (tt - (start + 0.35)) / RD; return [lay(scr(screen), '6:09', k >= 0 && k < 1 ? { hl: ringE(tight, e, RD, k) } : {})]; }, z);
  };
  const frame = (t) => {
    const st = { t, dark: true };
    if (t >= cardAt) { st.e = t - cardAt; return st; }
    if (t < tFallEnd) {
      let prog = 0; lines.forEach((l, j) => { prog += clamp((t - starts[j]) / l.d); });
      let dy = 0, rot = 0;
      if (t >= tTear) { rot = 3; dy = -6; }
      if (t >= tFall) { const f = (t - tFall) / 0.4; dy = -6 + 2000 * f * f; }
      st.rec = { lines, prog, dy, rot };
    }
    if (t >= tP1) {
      const ps = [];
      if (t < tP2 + 0.35) ps[0] = scene(t, tP1, 'm_categories', BOX.cats, 10, tP2 - 0.001);
      if (t >= tP2) ps[1] = scene(t, tP2, 'm_budgets', BOX.food, 11);
      st.phones = ps;
      st.hds = hdStates(t, seq);
      const cur = hdNow(t, seq);
      if (cur) st.scrim = scrimIf(ps.filter(Boolean), cur.hb);
    }
    return st;
  };
  const sfx = [
    ...s('receipt', 0.0, -19),
    ...lines.flatMap((l, j) => s('click', Math.max(0, ends[j] - 0.02), -26)),
    ...s('slip-2', tTear, -16), ...s('whoosh-soft', tFall, -20),
    ...s('swish', tP1 - 0.02, -17), ...s('swish', tP2 - 0.02, -17),
    ...s('pop-1', tP1 + 0.35, -16, { duck: 3 }), ...s('pop-1', tP2 + 0.35, -16, { duck: 3 }),
  ];
  return { H, dark: true, bed, cardAt, frame, sfx, lockTop: 700, polish: tLast + 0.3,
    stills: [0, 0.6, 1.5, 3.0, tLast - 0.05, tLast + 0.3, tTear + 0.05, tFall + 0.25, tP1 + 0.2, tP1 + 1.15, tP2 + 0.2, tP2 + 1.15, ...endStills(cardAt)] };
}

// ================= E: listicle =================
function fmtE() {
  const H = 1920, bed = BEDS('top-three'), P = bed.period, T = loadTake(TAKE4), M = loadTake(MONEY);
  const homeAt = M.label('3 entries logged · ₱570.00');
  const snap = (x) => Math.round(x / (P / 2)) * (P / 2); // nearest half beat
  const s1 = snap(1.8), s2 = snap(4.2), s3 = snap(6.6), cardAt = snap(9.7);
  const ST = [0, s1, s2, s3, cardAt];
  // R6 layout. Header band: top y 160; items 1-3 = numeral + 36 px + a two-line text column, centred as one group.
  // 88/96 instead of 96/104: at 900 px wide the first line would wrap into three lines (four lines in all)
  const HOOK = HD('3 bagay na ginagawa ng budget app ko', 'na di ko in-expect.', { top: 160, left: 90, right: 90, f1: 88, f2: 96, lh: 1.0 });
  const LINES = [['naiintindihan', 'Taglish ko.'], ['sinasabi kung magkano', 'lang pwede today.'], ['gumagana kahit', 'naka-airplane mode.']];
  const IT = LINES.map(([l1, l2]) => HD(l1, l2, { sm: true, nw: true, lh: 1.1 }));
  const seq = [{ def: HOOK, t0: 0, t1: s1 }, { def: IT[0], t0: s1, t1: s2 }, { def: IT[1], t0: s2, t1: s3 }, { def: IT[2], t0: s3 }];
  const RD = 1.6, ringAt = (i) => (i === 1 ? s2 + 0.8 : s3 + 0.5);
  const LY = { winTop: 440, pillTop: 0, num: [], asserts: [] };
  const measure = async (page) => {
    // R6b: after the fonts have loaded, and on ink boxes (not advance widths)
    await page.evaluate(async () => { await Promise.all(['400 56px Outfit', '700 64px Outfit', '700 200px Outfit', '46px "Material Icons Round"'].map((f) => document.fonts.load(f, 'naiintindihan Taglish 123 airplanemode_active'))); await document.fonts.ready; });
    const nm = await page.evaluate(() => window.numMetrics(200));
    const dig = await page.evaluate(() => ['1', '2', '3'].map((d) => window.inkBox('700 200px Outfit', d, '0px')));
    const GAPN = 36;
    const colInk = (f1, f2) => Promise.all(LINES.map(async ([l1, l2]) => {
      const a = await page.evaluate(([t, x]) => window.inkBox('400 ' + x + 'px Outfit', t, '-0.4px'), [l1, f1]);
      const b2 = await page.evaluate(([t, x]) => window.inkBox('700 ' + x + 'px Outfit', t, '-0.4px'), [l2, f2]);
      return { l: Math.min(a.l, b2.l), r: Math.max(a.r, b2.r), l1: a.r - a.l, l2: b2.r - b2.l };
    }));
    let f1 = 56, f2 = 64, ink = await colInk(f1, f2);
    while (Math.max(...ink.map((k) => Math.max(k.l1, k.l2))) > 700 && f1 > 48) { f1 -= 4; f2 -= 4; ink = await colInk(f1, f2); }
    const textH = (f1 + f2) * 1.1, capTop = nm.baseline - nm.capH, numTop = 160 - capTop, capCentre = 160 + nm.capH / 2;
    const textTop = capCentre - textH / 2, bandTop = Math.min(160, textTop), bandBottom = Math.max(160 + nm.capH, textTop + textH);
    LY.winTop = bandBottom + 140;
    const pill = await page.evaluate(() => { const el = document.getElementById('air'); el.style.display = 'flex'; el.style.transform = 'none'; el.style.left = '0px'; el.style.top = '0px'; const r = el.getBoundingClientRect(); el.style.display = 'none'; return [r.width, r.height]; });
    LY.pillTop = bandBottom + (140 - pill[1]) / 2;
    const rep = [];
    const chk = (name, ok, v) => { rep.push(`${ok ? 'PASS' : 'FAIL'} ${name}: ${v}`); if (!ok) throw new Error(`E layout assertion failed: ${name} ${v}`); };
    IT.forEach((d, i) => {
      const k = ink[i], dg = dig[i];
      const numInkW = dg.r - dg.l, textInkW = k.r - k.l, inkW = numInkW + GAPN + textInkW;
      const inkL = (1080 - inkW) / 2, inkR = inkL + inkW;
      const numX = inkL - dg.l;                         // the numeral box's origin, so its ink starts at inkL
      const textInkL = inkL + numInkW + GAPN, tx = textInkL - k.l;   // the column's origin
      Object.assign(d, { left: tx, right: Math.max(0, 1080 - tx - k.r - 30), top: textTop, f1, f2 });
      LY.num[i] = { x: numX, y: numTop, w: Math.max(dg.r, 1) + 8, h: 200, fs: 200 };
      LY.ink = LY.ink || [];
      LY.ink[i] = { numInk: [inkL, inkL + numInkW], textInk: [textInkL, inkR], inkL, inkR };
      chk(`item ${i + 1} ink margins equal (<= 2 px) and >= 72`, Math.abs(inkL - (1080 - inkR)) <= 2 && inkL >= 72, `left ${inkL.toFixed(1)} right ${(1080 - inkR).toFixed(1)}`);
      chk(`item ${i + 1} numeral-ink to text-ink gap = 36`, Math.abs(textInkL - (inkL + numInkW) - 36) < 0.01, `numeral ink ${inkL.toFixed(1)}..${(inkL + numInkW).toFixed(1)}, text ink ${textInkL.toFixed(1)}..${inkR.toFixed(1)}`);
      chk(`item ${i + 1} no header line wraps (widest <= 700)`, Math.max(k.l1, k.l2) <= 700, `ink lines ${k.l1.toFixed(0)}/${k.l2.toFixed(0)}`);
    });
    chk('band top = 160 on every item', Math.abs(bandTop - 160) < 0.5, `band ${bandTop.toFixed(1)}..${bandBottom.toFixed(1)} (cap ${nm.capH.toFixed(1)}, text col ${textH.toFixed(1)} at ${textTop.toFixed(1)})`);
    chk('text column centre = numeral cap-height centre', Math.abs((textTop + textH / 2) - capCentre) < 0.5, `${(textTop + textH / 2).toFixed(1)} vs ${capCentre.toFixed(1)}`);
    chk('window / phone top = band bottom + 140', Math.abs(LY.winTop - bandBottom - 140) < 0.01, `top ${LY.winTop.toFixed(1)}`);
    chk('pill gaps >= 24', (LY.pillTop - bandBottom) >= 24 && (LY.winTop - LY.pillTop - pill[1]) >= 24, `above ${(LY.pillTop - bandBottom).toFixed(1)}, below ${(LY.winTop - LY.pillTop - pill[1]).toFixed(1)} (pill ${pill[0].toFixed(0)}x${pill[1].toFixed(0)})`);
    chk('pill side margins >= 72', (1080 - pill[0]) / 2 >= 72, `${((1080 - pill[0]) / 2).toFixed(1)}`);
    LY.asserts = rep;
    console.log('E layout assertions\n' + rep.join('\n'));
    fs.mkdirSync(`${B}/format-E`, { recursive: true });
    fs.writeFileSync(`${B}/format-E/layout.txt`, rep.join('\n') + `\n${JSON.stringify({ f1, f2, ink: LY.ink, numTop, LY: { winTop: LY.winTop, pillTop: LY.pillTop } })}\n`);
  };
  const afterMeasure = () => {
    const exp = (HOOK.f1 * 2 + HOOK.f2) * HOOK.lh;
    const ok = Math.abs(HOOK.h - exp) < 4;
    const line = `${ok ? 'PASS' : 'FAIL'} hook header is three lines, width <= 900: height ${HOOK.h.toFixed(1)} (expected ${exp.toFixed(1)}), box ${HOOK.left}..${1080 - HOOK.right}`;
    console.log(line); fs.appendFileSync(`${B}/format-E/layout.txt`, line + '\n');
    if (!ok) throw new Error(line);
  };
  const frame = (t) => {
    const st = { t, dark: false };
    if (t >= cardAt) { st.e = t - cardAt; return st; }
    const ps = [];
    for (let i = 0; i < 4; i++) {
      const t0 = ST[i], t1 = ST[i + 1];
      if (t < t0 || t >= t1 + 0.3) continue;
      const u = t - t0;
      let lift = 0;
      if (i > 0 && u < 0.35) lift = 1400 * (1 - outC(u / 0.35));
      if (i < 3 && t >= t1) lift = -2200 * clamp((t - t1) / 0.3) ** 2;
      let p;
      if (i === 0) {
        const hb = HOOK.hb ?? 466;
        p = phone({ scale: 1.16, top: lerp(hb + 340, hb + 140, outC(t / 0.6)), bottomGap: NOBG, lift }, () => [lay(scr('home_609pm'), '6:09')], 10);
      } else {
        const fy = [0, mid(BOX.transc), mid(BOX.home), mid(BOX.badge)][i];
        const pos = i === 2 ? { top: LY.winTop } : { fy, anchorY: 1150, topMax: 640 };       // item 2 is a full phone whose top is the window top
        p = phone({ scale: 1.16, ...pos, bottomGap: NOBG, lift }, (e) => {
          if (i === 1) return [lay(T.src(Math.min(1.25 + u, 5.8)), '6:09')];
          if (i === 2) { const k = (t - ringAt(1)) / RD; return [lay(M.src(Math.min(homeAt - 0.2 + u, homeAt + 2.6)), '6:09', k >= 0 && k < 1 ? { hl: ringE(BOX.home, e, RD, k) } : {})]; }
          const k = (t - ringAt(2)) / RD;
          return [lay(scr('n_listening'), '6:09', { airplane: true, ...(k >= 0 && k < 1 ? { hl: ringE(BOX.badge, e, RD, k) } : {}) })];
        }, 10 + i);
        p.win = i !== 2;
      }
      ps.push(p);
    }
    st.phones = ps;
    st.hds = hdStates(t, seq);
    if (t >= s1 && ps.some((p) => p.win)) st.scrim = { sc: LY.winTop, f: 48 };
    if (t >= s1) {
      const i = ST.findIndex((x, j) => t >= x && t < ST[j + 1]); // 1..3
      const u = t - ST[i];
      st.num = { a: i > 1 ? String(i - 1) : null, b: String(i), k: clamp(u / 0.3), g: LY.num[i - 1] };
      if (i === 3 && t >= s3 + 0.3) st.air = { x: 540, y: LY.pillTop, k: clamp((t - s3 - 0.3) / 0.3), rot: 0 };
    }
    return st;
  };
  const sfx = [
    ...[s1, s2, s3].flatMap((a, i) => s('pop-1', a + (i === 0 ? 0 : 0.2), -15)),
    ...s('whoosh-soft', s2 - 0.05, -20), ...s('whoosh-soft', s3 - 0.05, -20),
    ...s('pop-1', s1 + T.label('TASK') - 1.25, -15),
    ...s('ratchet', s2 + 0.2, -27),
    ...s('pop-1', ringAt(1), -16, { duck: 3 }), ...s('pop-1', ringAt(2), -16, { duck: 3 }), ...s('click', s3 + 0.3, -17),
  ];
  console.log(`E: boundaries ${[s1, s2, s3, cardAt].map((x) => x.toFixed(3)).join(' / ')} (half beats of ${P.toFixed(4)})`);
  return { H, dark: false, bed, cardAt, frame, sfx, lockTop: 700, polish: ringAt(1) + 0.6, measure, afterMeasure,
    stills: [0, 1.0, s1 - 0.05, s1 + 0.2, s1 + 1.5, s2 + 0.2, ringAt(1) + 0.6, s3 + 0.2, s3 + 0.9, ringAt(2) + 0.6, ...endStills(cardAt)] };
}

// ================= F: satisfying (dark) =================
function fmtF() {
  const H = 1920, bed = BEDS('all-done'), P = bed.period, T = loadTake(TAKE4);
  const [, , , tapDone, tapMia, tapMama, , tapMeralco] = T.taps;
  const SL = 2 * P;
  const BEATSF = [
    { a: T.label('TASK'), fy: mid(BOX.transc), kind: 'pop-1' },
    { a: tapDone.t, fy: tapDone.y, kind: 'done' },
    { a: tapMia.t, fy: tapMia.y, kind: 'done' },
    { a: tapMama.t, fy: tapMama.y, kind: 'tick' },
    { a: tapMeralco.t, fy: tapMeralco.y, kind: 'mer' },
  ];
  const tHold = 5 * SL, tCap2 = 4 * SL, cardAt = tHold + 0.8;
  const N1 = NTM('pov: your whole day, tapos na', 960, 150), N2 = NTM('sobrang satisfying', 960, 150);
  const frame = (t) => {
    const st = { t, dark: true };
    if (t >= cardAt) { st.e = t - cardAt; return st; }
    const i = Math.min(4, Math.floor(t / SL + 1e-9)), u = t >= tHold ? SL : t - i * SL, k = u / SL, b = BEATSF[i], sgn = i % 2 === 0 ? 1 : -1;
    const tk = Math.min(b.a - 0.5 + u, T.len / FPS - 0.01);
    st.phones = [phone({ scale: 0.88, zoom: lerp(1.40, 1.50, k), fy: b.fy, anchorY: 1000, topMax: 300, bottomGap: 120, tiltX: lerp(4, 2, k), tiltY: sgn * lerp(5, 2, k), glow: true },
      (e) => { const tp = T.touch(tk); return [lay(T.src(tk), TIME(tk), { touch: tp && { ...tp, e } })]; }, 10)];
    const cur = t < tCap2 ? N1 : N2;
    st.nts = [t < tCap2 ? nt(0, 'pov: your whole day, tapos na', t, -1, { y: 150 }) : nt(0, 'sobrang satisfying', t, tCap2, { y: 150 })];
    st.scrim = scrimIf(st.phones, cur.hb);
    return st;
  };
  const sfx = [];
  BEATSF.forEach((b, i) => {
    const at = i * SL + 0.5;
    if (b.kind.startsWith('pop')) sfx.push(...s(b.kind, at, -12));
    if (b.kind === 'done') sfx.push(...s('tap', at, -11), ...s('click', at, -14));
    if (b.kind === 'tick') sfx.push(...s('click', at, -11), ...s('pop-2', at, -15));
    if (b.kind === 'mer') sfx.push(...s('tap', at, -11), ...s('pop-1', at, -13));
  });
  return { H, dark: true, bed, cardAt, frame, sfx, lockTop: 700, polish: 2 * SL + 0.55,
    stills: [0, SL + 0.2, 2 * SL + 0.2, 2 * SL + 0.55, 3 * SL + 0.2, 4 * SL + 0.2, tHold + 0.4, ...endStills(cardAt)] };
}
function BEDS(k) { const b = BEATS[k]; if (!b) throw new Error(`bed ${k} missing from beats.json`); return b; }

const FMT = { A: fmtA, B: fmtB, C: fmtC, D: fmtD, E: fmtE, F: fmtF };

function buildPage(dark, H, extra = {}) {
  const D = { asp: ASPECT, W, H, lockTop: 700, lockAt: LOCK_AT, ...extra };
  const helper = OUTRO_HELPERS.map((f) => f.toString()).join('\n');
  return pageHtml(dark, H).replace('</body>', `<script>
const ease=${ease3.toString()};const back=${back3.toString()};
${helper}
(${pageMain.toString()})(${JSON.stringify(D)});
</script></body>`);
}

// ================= I: slideshow (the P1 phone, NT on top) =================
async function runI() {
  const OUT = `${OUT_ROOT}/formats/slideshow`;
  const sizes = [{ H: 1920, dir: OUT }, { H: 1350, dir: `${OUT}/carousel` }];
  const bp = fs.readFileSync('docs/store-screenshots/build.py', 'utf8');
  const hasFree = /\bFree\b/.test(bp) && /No account/.test(bp);
  console.log(`I: "Free" in build.py: ${/\bFree\b/.test(bp)}; "No account": ${/No account/.test(bp)} -> NT line on slide 6: ${hasFree}`);
  const ITEMS = [
    ['m_categories', BOX.cats, 'so tiningnan ko. kalahati, Food.'],
    ['f2_listening_money', BOX.transc, 'ngayon sinasabi ko na lang: grab 180, lunch 250, kape 140'],
    ['home_609pm', BOX.home, 'tapos sinasabi niya kung magkano lang pwede today'],
    ['m_budgets', BOX.food, 'may limit per category, kita mo agad kung magkano pa natitira'],
  ];
  const browser = await chromium.launch({ args: ['--allow-file-access-from-files'] });
  const lines = [];
  for (const { H, dir } of sizes) {
    fs.mkdirSync(dir, { recursive: true });
    const work = `${B}/format-I`;
    fs.mkdirSync(work, { recursive: true });
    fs.writeFileSync(`${work}/page-${H}.html`, buildPage(false, H, { lockTop: H === 1920 ? 700 : 480, W, H }));
    const page = await browser.newPage({ viewport: { width: W, height: H } });
    await page.goto(abs(`${work}/page-${H}.html`), { waitUntil: 'networkidle' });
    await page.evaluate(() => document.fonts.ready);
    const NTY = H === 1920 ? 150 : 90;
    const defs = ITEMS.map((it) => NTM(it[2], 960, NTY));
    for (const d of defs) { const m = await page.evaluate((x) => window.measureNt(x), d); d.h = m.h; d.hb = d.y + m.h; }
    const slide = ([screen, tight], i) => {
      const def = defs[i];
      let scale = 1.16, ph, yb, yt;
      for (let n = 0; n < 12; n++) {
        ph = phone({ scale, fy: mid(tight), anchorY: H === 1920 ? 1050 : 780, topMax: def.hb + 60, bottomGap: -40, H },
          (e) => [lay(scr(screen), '6:09', { hl: { ...ringE(tight, e, 1, 0.5), hold: true } })], 10);
        const rg = ringFrac(tight, 1535 * ph.e, 0.5);
        yb = ph._log.top + ph.e * (84 + rg.y1 * 1535); yt = ph._log.top + ph.e * (84 + rg.y0 * 1535);
        if (yb <= H - 24 && yt >= 0) break;
        scale = +(scale - 0.04).toFixed(2);
      }
      lines.push(`I ${H} slide ${i + 2}: scale ${scale} w ${ph._log.w} cx ${ph._log.cx} top ${ph._log.top} bottom ${ph._log.bottom}; ring y ${yt.toFixed(0)}..${yb.toFixed(0)} (canvas ${H}); NT bottom ${def.hb.toFixed(0)}`);
      return { phones: [ph], scrim: scrimIf([ph], def.hb, def.hb + 24), nts: [nt(0, ITEMS[i][2], 9, 0, { y: NTY })] };
    };
    const list = [
      { nts: [nt(0, 'day 11 pa lang<br>₱5,090 na nagastos ko<br>saan napunta??', 9, 0, { y: H === 1920 ? 580 : 420 })] },
      ...ITEMS.map(slide),
      { e: 9, nts: hasFree ? [nt(0, 'libre, walang account', 9, 0, { y: H === 1920 ? 500 : 250 })] : [] },
    ];
    for (let i = 0; i < list.length; i++) {
      await page.evaluate((x) => window.render(x), { t: 9, dark: false, ...list[i] });
      await page.screenshot({ path: `${dir}/${String(i + 1).padStart(2, '0')}.png`, type: 'png' });
    }
    await page.close();
  }
  await browser.close();
  fs.writeFileSync(`${B}/format-I/checklog.txt`, lines.join('\n'));
  console.log(lines.join('\n') + `\nslides in ${OUT}`);
}

// ================= run =================
if (X === 'I') { await runI(); process.exit(0); }
const F = FMT[X]();
const bed = F.bed, P = bed.period;
const total = +(F.cardAt + END_LEN).toFixed(3);
const spliceAt = Math.round(F.cardAt / P) * P;
const out = `${B}/format-${X}`;
fs.rmSync(out, { recursive: true, force: true });
fs.mkdirSync(`${out}/frames`, { recursive: true });
fs.writeFileSync(`${out}/page.html`, buildPage(F.dark, F.H, { lockTop: F.lockTop }));
const stills = F.stills.map((x) => +(Math.round(x * FPS) / FPS).toFixed(4)).sort((a, b) => a - b);
console.log('check times ' + JSON.stringify({ stills, total }));

const ONLY = process.env.ONLY ? (process.env.ONLY === 'auto' ? stills : process.env.ONLY.split(',').map(Number)) : null;
const browser = await chromium.launch({ args: ['--allow-file-access-from-files'] });
const page = await browser.newPage({ viewport: { width: W, height: F.H } });
await page.goto(abs(`${out}/page.html`), { waitUntil: 'networkidle' });
await page.evaluate(() => document.fonts.ready);
if (F.measure) await F.measure(page);
for (const d of HDS) { d.h = await page.evaluate((x) => window.measureHd(x), d); d.hb = d.top + d.h; console.log(`headline "${d.l1} / ${d.l2}": top ${d.top} height ${d.h} -> hb ${d.hb}`); }
if (F.afterMeasure) F.afterMeasure();
for (const d of NTS) { const m = await page.evaluate((x) => window.measureNt(x), d); d.h = m.h; d.tw = m.tw; d.hb = d.y + d.h; console.log(`NT "${d.text}": y ${d.y} height ${d.h} -> bottom ${d.hb}`); }
const N = Math.round(total * FPS);
const list = ONLY ? ONLY.map((x) => Math.round(x * FPS)) : [...Array(N).keys()];
const polishI = F.polish != null ? Math.round(F.polish * FPS) : -1;
const logLines = [];
for (const i of list) {
  const st = F.frame(i / FPS);
  await page.evaluate((x) => window.render(x), st);
  await page.screenshot({ path: `${out}/frames/${String(i).padStart(5, '0')}.jpg`, type: 'jpeg', quality: 92 });
  if (ONLY && i === polishI) {
    fs.mkdirSync(`${OUT_ROOT}/formats/check/polish`, { recursive: true });
    await page.screenshot({ path: `${OUT_ROOT}/formats/check/polish/${X}.jpg`, type: 'jpeg', quality: 90 });
    logLines.push(`polish still: t=${(i / FPS).toFixed(3)} -> check/polish/${X}.jpg`);
  }
  if (ONLY) {
    const ph = (st.phones || []).filter(Boolean).map((p) => `[w ${p._log.w} cx ${p._log.cx} top ${p._log.top} bottom ${p._log.bottom}]`).join(' ') || '(no phone)';
    logLines.push(`${X} t=${(i / FPS).toFixed(2)} ${ph} scrim=${st.scrim ? 'on(sc ' + st.scrim.sc.toFixed(0) + ')' : 'off'}`);
  }
  if (!ONLY && i % 90 === 0) process.stdout.write(`${i}/${N} `);
}
await browser.close();
if (ONLY) { console.log(logLines.join('\n')); fs.writeFileSync(`${out}/checklog.txt`, logLines.join('\n')); console.log(`stills in ${out}/frames`); process.exit(0); }

// ---- the sound, on the same timeline
const sfx = [...F.sfx, ...endSfx(F.cardAt)];
const timeline = {
  total, fps: FPS, hook: null, mama: null, voice: null, f3: null,
  music: { file: `docs/launch-video/audio/${bed.file}`, from: bed.beat, at: 0, lvl: LVL[X] ?? -21, spliceAt, tailStart: bed.tail_beat, end: bed.end },
  sfx,
};
fs.writeFileSync(`${out}/timeline.json`, JSON.stringify(timeline, null, 1));
const mix = spawnSync('python', ['-E', 'tool/launch_video/mix.py', `${out}/timeline.json`, `${out}/mix.wav`], { stdio: 'inherit' });
if (mix.status !== 0) process.exit(1);
const dest = `${OUT_ROOT}/formats/typed-format-${X}-${SLUG[X]}-novoice.mp4`;
fs.mkdirSync(path.dirname(dest), { recursive: true });
const enc = spawnSync('ffmpeg', ['-hide_banner', '-loglevel', 'error', '-y', '-framerate', String(FPS), '-i', `${out}/frames/%05d.jpg`, '-i', `${out}/mix.wav`,
  '-c:v', 'libx264', '-preset', 'slow', '-crf', '17', '-pix_fmt', 'yuv420p', '-r', String(FPS),
  '-c:a', 'aac', '-b:a', '192k', '-shortest', '-movflags', '+faststart', dest], { stdio: 'inherit' });
if (enc.status !== 0) process.exit(1);
console.log(`\n${dest} (${total.toFixed(2)} s)`);
