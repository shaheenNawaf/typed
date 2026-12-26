// What the four loop renderers (loops.mjs, loop_type.mjs, loop_sheet.mjs, loop_llm.mjs) share.

import { createRequire } from 'module';
import { spawnSync } from 'child_process';
import path from 'path';
import { pathToFileURL } from 'url';

const require = createRequire(import.meta.url);
export const { chromium } = require(process.env.APPDATA + '/npm/node_modules/playwright');

export const FPS = 30, W = 1080, H = 1920;
export const abs = (p) => pathToFileURL(path.resolve(p)).href;
export const clamp = (x) => Math.max(0, Math.min(1, x));
export const uu = (t, a, d) => clamp((t - a) / d);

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
export const easeOut = bezier(0.23, 1, 0.32, 1);     // fades
export const easeIO = bezier(0.65, 0, 0.35, 1);      // camera and crossfades

// ---- the phone (copied from formats.mjs / docs/store-screenshots/build.py: .ph 750x1666, screen 722x1638 at 14,14,
// status bar 70, image 722x1535 at top 70; the real S23 frame png overlays it).
const SCREEN_W = 1236, SCREEN_H = 2628;
export const FR = { l: -27.4, t: -28.3, w: 809.3, h: 1683 };            // the frame png's rect in .ph px
export const K = 600 / FR.w;                                           // phone outer width 600
export const PH_L = 540 - K * (FR.l + FR.w / 2), PH_T = 960 - K * (FR.t + FR.h / 2);   // the phone's 1080x1920 layout ("stage" px)
// image px (u, v of the 1236x2628 screen) -> canvas, through the same fit the screen image uses
const toCanvas = (u, v) => ({ x: PH_L + K * (14 + (u * 722) / SCREEN_W), y: PH_T + K * (84 + (v * 1535) / SCREEN_H) });
export const boxToCanvas = ([x, y, w, h]) => { const a = toCanvas(x, y), b = toCanvas(x + w, y + h); return { cx: (a.x + b.x) / 2, cy: (a.y + b.y) / 2, w: b.x - a.x, h: b.y - a.y }; };

// ---- springs
export const SPRING = { snap: { z: 0.8, k: 380 } };
export function stepSpring(st, key, target, sp) {            // st[key] = {p, v}
  const c = 2 * sp.z * Math.sqrt(sp.k), dt = 1 / 600;
  for (let n = 0; n < 20; n++) { const a = sp.k * (target - st[key].p) - c * st[key].v; st[key].v += a * dt; st[key].p += st[key].v * dt; }
}

// ---- logo, phone in and out. intro/outro curves (R2.1): logo at both ends, phone + chips between; the outro starts `out` beats in
export function logoCurves(P, N, out) {
  const introAt = (t) => {
    const b = P;
    if (t < out * b) { const e = easeOut(uu(t, 0.7 * b, 0.8 * b)); return { o: e, s: 0.94 + 0.06 * e }; }
    const e = easeIO(uu(t, out * b, 0.7 * b)); return { o: 1 - e, s: 1 - 0.06 * e };
  };
  const logoPre = (t) => { const e = easeIO(uu(t, 0.5 * P, 0.5 * P)); return { o: 1 - e, s: 1 - 0.04 * e }; };
  const logoAt = (() => {                                  // the end scale is a spring (SPRING.snap), stepped once per frame
    const arr = [], t0 = (out + 0.35) * P; let sp = null;
    for (let f = 0; f < N; f++) {
      const t = f / FPS;
      if (t < t0) { arr.push(logoPre(t)); continue; }
      if (!sp) sp = { s: { p: 1.06, v: 0 } }; else stepSpring(sp, 's', 1, SPRING.snap);
      arr.push({ o: easeOut(uu(t, t0, 0.2)), s: sp.s.p });
    }
    return arr;
  })();
  const assertLogoOnly = () => {
    for (const f of [0, N - 1]) {   // the first and last frames show only the logo
      if (introAt(f / FPS).o !== 0) throw new Error(`frame ${f}: intro opacity ${introAt(f / FPS).o}`);
      if (logoAt[f].o !== 1) throw new Error(`frame ${f}: logo opacity ${logoAt[f].o}`);
      if (Math.abs(logoAt[f].s - 1) > 0.002) throw new Error(`frame ${f}: logo scale ${logoAt[f].s}`);
    }
  };
  return { introAt, logoAt, assertLogoOnly };
}

const SAFE = { x0: 60, x1: 1020, y0: 460, y1: 1460 };
// box of a chip after its own transform, the camera and the intro wrapper: [x, y, w, h]
export function boxOf(c, w, h, S, F, si = 1) {
  const th = (c.r * Math.PI) / 180, cs = Math.abs(Math.cos(th)), sn = Math.abs(Math.sin(th));
  const hw = (w * c.s * cs + h * c.s * sn) / 2, hh = (w * c.s * sn + h * c.s * cs) / 2;
  const k = S * si;
  const cx = 540 + si * (F.x + S * (c.x - F.x) - 540), cy = 960 + si * (F.y + S * (c.y - F.y) - 960);
  return [cx - hw * k, cy - hh * k, 2 * hw * k, 2 * hh * k];
}
export const excess = (b) => Math.max(0, SAFE.x0 - b[0], b[0] + b[2] - SAFE.x1, SAFE.y0 - b[1], b[1] + b[3] - SAFE.y1);

// ---- the page: the style and script pieces the templates have in common
export const CSS_PAGE = `*{margin:0;box-sizing:border-box}
html,body{width:${W}px;height:${H}px;overflow:hidden;background:#FFFFFF;font-family:"DM Sans",Roboto,sans-serif}
.i{font-family:"Material Icons Round";font-weight:normal;font-style:normal;line-height:1;display:inline-block;white-space:nowrap;font-feature-settings:'liga'}
#intro{position:absolute;left:0;top:0;width:${W}px;height:${H}px;transform-origin:540px 960px}
#logo{position:absolute;left:0;top:0;font:600 200px/1 Outfit,sans-serif;letter-spacing:-.02em;color:#1A242E;white-space:nowrap}
#logo span{color:#CC4D3C}
#stage{position:absolute;left:0;top:0;width:${W}px;height:${H}px;transform-origin:0 0}
#pw{position:absolute;left:0;top:0;width:${W}px;height:${H}px;filter:drop-shadow(0 40px 45px rgba(26,36,46,.14))}`;
export const CSS_PHONE = `.phone{position:absolute;left:${PH_L}px;top:${PH_T}px;width:750px;height:1666px;border-radius:84px;background:transparent;padding:14px;transform-origin:0 0;transform:scale(${K})}
.phone::after{content:"";position:absolute;left:${FR.l}px;top:${FR.t}px;width:${FR.w}px;height:${FR.h}px;background:url(${abs('docs/store-screenshots/device/s23_frame.png')}) 0 0/100% 100% no-repeat;z-index:10;pointer-events:none}
.scr{width:722px;height:1598px;border-radius:66px;overflow:hidden;position:relative;background:#000}
.lay{position:absolute;left:0;top:0;width:722px;height:1598px;overflow:hidden}
.lay img{position:absolute;left:0;top:70px;width:722px;height:1535px}
.sb{position:absolute;left:0;right:0;top:0;height:70px;display:flex;justify-content:space-between;align-items:center;padding:8px 56px 0;font:600 26px "DM Sans",sans-serif;z-index:8}
.sb .r{display:flex;gap:10px;align-items:center}.sb .r .i{font-size:30px}
.chip{position:absolute;left:0;top:0;height:76px;padding:0 28px;border-radius:999px;background:#232629;box-shadow:0 14px 34px rgba(0,0,0,.20);
  font:600 40px/76px "DM Sans",sans-serif;white-space:nowrap;transform-origin:50% 50%;will-change:transform;opacity:0}
.chip.date{background:#E8B451}`;
export const SCRIPT_COLOURS = `const cv = document.createElement('canvas'); cv.width = cv.height = 1;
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
async function load(img, src) { if (img.dataset.src === src) return; img.dataset.src = src; img.src = src; await img.decode(); }`;
export const SCRIPT_CHIPS = `window.init = (chips, kinds) => {
  const host = $('chips'); host.innerHTML = '';
  chips.forEach((c, i) => {
    const el = document.createElement('div');
    el.className = 'chip' + (c.kind === 'date' ? ' date' : ''); el.id = 'c' + i;
    el.style.color = kinds[c.kind]; el.innerHTML = peso(c.text);
    host.appendChild(el);
  });
  return chips.map((c, i) => { const e = $('c' + i); return [e.getBoundingClientRect().width, e.getBoundingClientRect().height]; });
};`;
export const SCRIPT_CHIP_DRAW = `  const out = [];
  st.chips.forEach((c, i) => {
    const el = $('c' + i);
    el.style.opacity = c.o;
    el.style.transform = 'translate(' + (c.x - c.w / 2) + 'px,' + (c.y - c.h / 2) + 'px) rotate(' + c.r + 'deg) scale(' + c.s + ')';
  });
  st.chips.forEach((c, i) => { const r = $('c' + i).getBoundingClientRect(); out.push([r.left, r.top, r.width, r.height]); });
  return out;`;
export const scriptLogo = (size = 200, y = 960) => `// centre the logo by its ink: canvas ink box + the DOM line box (line-height 1) -> ink centre at (540, 960)
window.initLogo = async () => {
  await document.fonts.load('600 ${size}px Outfit');
  const el = $('logo'), c2 = document.createElement('canvas').getContext('2d');
  c2.font = '600 ${size}px Outfit'; c2.letterSpacing = '${-0.02 * size}px';
  const m = c2.measureText('typed.');
  const base = (${size} - (m.fontBoundingBoxAscent + m.fontBoundingBoxDescent)) / 2 + m.fontBoundingBoxAscent;
  const cx = (-m.actualBoundingBoxLeft + m.actualBoundingBoxRight) / 2, cy = base + (m.actualBoundingBoxDescent - m.actualBoundingBoxAscent) / 2;
  el.style.left = (540 - cx) + 'px'; el.style.top = (${y} - cy) + 'px'; el.style.transformOrigin = cx + 'px ' + cy + 'px';
  return { cx, cy, w: -m.actualBoundingBoxLeft + m.actualBoundingBoxRight, h: m.actualBoundingBoxAscent + m.actualBoundingBoxDescent };
};`;

// ---- the silent video from <OUT>/frames
export function encodeFrames(OUT) {
  const enc = spawnSync('ffmpeg', ['-hide_banner', '-loglevel', 'error', '-y', '-framerate', String(FPS), '-i', `${OUT}/frames/%05d.jpg`,
    '-c:v', 'libx264', '-preset', 'slow', '-crf', '17', '-pix_fmt', 'yuv420p', '-r', String(FPS), '-an', '-movflags', '+faststart', `${OUT}/video.mp4`], { stdio: 'inherit' });
  if (enc.status !== 0) process.exit(1);
  console.log(`${OUT}/video.mp4`);
}
