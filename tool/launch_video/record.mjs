// Screen-records the demo build (tool/launch_video/demo_main.dart) frame by
// frame. The page runs on a virtual clock (timers, rAF, performance.now,
// Date), so each step advances exactly 1/FPS s and every frame is a full
// device-pixel screenshot: no dropped frames, true animation timing.
// Input is Android touch events through CDP.
//
//   python -m http.server 8765 -d build/launch_video_web
//   node tool/launch_video/record.mjs [url] [outDir] [ending]
//
// ending: "day" goes on through the rest of the demo day and the next morning
// (compose.mjs cuts endings A and B from it); left out, the take ends on Home
// after the first Done. The page's clock is
// pinned to the demo day (Fri, Dec 11, 12:40), so every take shows the same
// dates whenever it is recorded.
//   ffmpeg -framerate 30 -i outDir/f%05d.jpg -c:v libx264 -crf 14 -pix_fmt yuv420p app.mp4

import { createRequire } from 'module';
import fs from 'fs';
import path from 'path';

const require = createRequire(import.meta.url);
const { chromium } = require(process.env.APPDATA + '/npm/node_modules/playwright');

const ENDING = process.argv[4] || '';
// "money": the "Saan napunta?" ad. The demo build's money scene (?scene=money):
// hold +, a money memo, Log, Home's per-day figure rolls down, then Finance
// scrolled to Top categories and on to Budgets.
const MONEY = ENDING === 'money';
let URL = process.argv[2] || 'http://localhost:8765/';
if (MONEY && !URL.includes('scene=money')) URL += (URL.includes('?') ? '&' : '?') + 'scene=money';
const OUT = process.argv[3] || 'build/launch_video/take';
const PROBE = process.env.PROBE; // "d:h:m,d:h:m": screenshots Home at those times, no take
const FPS = 30;
const STEP = 1000 / FPS;
const DPR = 3;
const VIEW = { width: 412, height: 876 };
// When each word starts in the spoken take (flow/shots/F2-say-it.mp4, read
// off its voice-band loudness). Recognition shows a word ~0.35 s after it
// starts; speech begins SPEECH_AT s into the recording, once the sheet is
// listening, so the edit can lay that audio under this screen.
const SPEECH_AT = 1.6;
const LAG = 0.35;
// money: word starts in the memo's voice file. VOICE_WORDS=<json> ([[word, t],
// ...], e.g. from Whisper's word timestamps on a real recording) replaces the
// default, which is an even conversational pace for a draft with no voice yet.
const MONEY_WORDS = process.env.VOICE_WORDS
  ? JSON.parse(fs.readFileSync(process.env.VOICE_WORDS, 'utf8'))
  : [['Paid', 0.0], ['180', 0.28], ['for', 0.78], ['Grab,', 0.95],
    ['then', 1.55], ['lunch', 1.75], ['250,', 2.08],
    ['then', 2.78], ['kape', 2.98], ['140.', 3.3]];
const WORDS = MONEY ? MONEY_WORDS : [
  ['Remind', 0.6], ['me', 0.85], ['to', 1.0], ['pay', 1.15], ['Meralco', 1.35], ['bukas,', 1.8],
  ['tapos', 2.6], ['text', 2.95], ['Mama', 3.25], ['mamaya.', 3.5],
  ['Lunch', 4.7], ['250.', 5.0],
];

fs.rmSync(OUT, { recursive: true, force: true });
fs.mkdirSync(OUT, { recursive: true });

// Installed before any page script, so Flutter only ever sees virtual time.
const virtualTime = () => {
  let now = 0;
  let shift = 0;
  const RealDate = Date;
  const epoch = new RealDate(2026, 11, 11, 12, 39, 40).getTime();
  const timers = new Map();
  const rafs = new Map();
  let ids = 1;
  window.__vt = {
    advance(ms) {
      const target = now + ms;
      for (let fired = 0; ; fired++) {
        let id = null, t = null;
        for (const [k, v] of timers) if (v.at <= target && (!t || v.at < t.at)) { id = k; t = v; }
        if (!t) break;
        // A timer that keeps rescheduling itself without time passing would
        // hang the take: say which, and leave the rest for the next frame.
        if (fired > 5000) { console.error('vt: timer storm: ' + String(t.fn).slice(0, 400)); break; }
        now = Math.max(now, t.at);
        if (t.every) t.at += t.every; else timers.delete(id);
        try { t.fn(...t.args); } catch (e) { console.error(e); }
      }
      now = target;
    },
    // Jumps the wall clock (Date) to `ms`; timers and animations keep running.
    setClock(ms) { shift = ms - (epoch + now); },
    frame() {
      const cbs = [...rafs.values()];
      rafs.clear();
      for (const cb of cbs) { try { cb(now); } catch (e) { console.error(e); } }
    },
  };
  const fn = (f) => (typeof f === 'function' ? f : () => (0, eval)(f));
  window.setTimeout = (f, ms = 0, ...args) => { timers.set(ids, { fn: fn(f), at: now + Math.max(0, +ms || 0), args }); return ids++; };
  window.setInterval = (f, ms = 0, ...args) => { const e = Math.max(1, +ms || 1); timers.set(ids, { fn: fn(f), at: now + e, every: e, args }); return ids++; };
  window.clearTimeout = window.clearInterval = (id) => timers.delete(id);
  window.requestAnimationFrame = (cb) => { rafs.set(ids, cb); return ids++; };
  window.cancelAnimationFrame = (id) => rafs.delete(id);
  performance.now = () => now;
  class VDate extends RealDate {
    constructor(...a) { if (a.length) super(...a); else super(epoch + now + shift); }
    static now() { return epoch + now + shift; }
  }
  window.Date = VDate;
};

const browser = await chromium.launch({ channel: 'chrome', headless: true });
const ctx = await browser.newContext({
  viewport: VIEW,
  deviceScaleFactor: DPR,
  isMobile: true,
  hasTouch: true,
  userAgent:
    'Mozilla/5.0 (Linux; Android 16; SM-S918B) AppleWebKit/537.36 ' +
    '(KHTML, like Gecko) Chrome/158.0.0.0 Mobile Safari/537.36',
});
await ctx.addInitScript(virtualTime);
const page = await ctx.newPage();
const cdp = await ctx.newCDPSession(page);
page.on('console', (m) => { if (m.type() === 'error') console.log('page:', m.text()); });

let n = 0;
async function step(shoot) {
  await page.evaluate((ms) => { window.__vt.advance(ms); window.__vt.frame(); }, STEP);
  if (shoot) {
    if (!PROBE && !process.env.NOSHOT) await page.screenshot({ path: path.join(OUT, `f${String(n).padStart(5, '0')}.jpg`), type: 'jpeg', quality: 93 });
    n++;
  }
}
const play = async (ms, shoot = true) => { for (let t = 0; t < ms; t += STEP) await step(shoot); };

// The smallest semantics node whose label (or first text line) is exactly
// `name`, so "Done" finds the button, not a screen that contains it; with
// `top`, the highest one on screen (Up next's Done, not a section's chip).
async function find(name, top = false) {
  for (let tries = 0; tries < 300; tries++) {
    const p = await page.evaluate(([nm, top]) => {
      let best = null;
      for (const e of document.querySelectorAll('flt-semantics')) {
        const label = e.getAttribute('aria-label') || (e.textContent || '').trim().split('\n')[0];
        if (label !== nm) continue;
        const r = e.getBoundingClientRect();
        if (r.width === 0 || r.height === 0 || (top && (r.y < 0 || r.y > innerHeight * 0.8))) continue;
        if (!best || (top ? r.y < best.y : r.width * r.height < best.width * best.height)) best = r;
      }
      return best && { x: best.x + best.width / 2, y: best.y + best.height / 2 };
    }, [name, top]);
    if (p) return p;
    await step(false);
  }
  throw new Error(`not found: ${name}`);
}

const down = (p) => cdp.send('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: [{ x: p.x, y: p.y }] });
const up = () => cdp.send('Input.dispatchTouchEvent', { type: 'touchEnd', touchPoints: [] });
const move = (p) => cdp.send('Input.dispatchTouchEvent', { type: 'touchMove', touchPoints: [{ x: p.x, y: p.y }] });

await page.goto(URL);
for (let i = 0; i < 600 && !(await page.evaluate(() => window.typedReady === true)); i++) {
  await page.waitForTimeout(20);
  await step(false);
}
await find('Create');
await play(3000, false); // fonts, first layout, entry animations

// The take, on the recording's own clock (seconds from frame 0). The edit
// (compose.mjs) reads events.json: when each tap happened and where, and when
// each label first appeared on screen (cards, snackbar), to drive the camera,
// the touch rings and the sound effects.
const say = (w) => () => page.evaluate((x) => window.typedSay(x), w);
const log = [];
const tap = (name, at, hold = 0.07, top = false) => [
  [at, async () => { const p = await find(name, top); log.push({ type: 'down', name, t: n / FPS, x: p.x / VIEW.width, y: p.y / VIEW.height }); await down(p); }],
  [at + hold, async () => { log.push({ type: 'up', name, t: n / FPS }); await up(); }],
];
// Moves the demo day's clock: the page's Date and Home's own clock together.
const clock = (at, d, h, m) => [[at, async () => {
  log.push({ type: 'clock', t: n / FPS, d, h, m });
  await page.evaluate(([d, h, m]) => {
    window.__vt.setClock(new Date(2026, 11, 11 + d, h, m, 0).getTime());
    window.typedClock(d, h, m);
  }, [d, h, m]);
}]];
// A slow drag up by `dy` px (eased out, so it lets go without a fling).
const swipe = (at, x, y, dy, dur = 0.5) => {
  const steps = Math.round(dur * FPS);
  const ev = [[at, async () => { log.push({ type: 'swipe', t: n / FPS, x: x / VIEW.width, y0: y / VIEW.height, y1: (y - dy) / VIEW.height, dur }); await down({ x, y }); }]];
  for (let i = 1; i <= steps; i++) {
    const k = 1 - (1 - i / steps) ** 3;
    ev.push([at + i / FPS, () => move({ x, y: y - dy * k })]);
  }
  ev.push([at + (steps + 2) / FPS, up]);
  return ev;
};
const speechEnd = SPEECH_AT + (MONEY ? WORDS.at(-1)[1] + 0.45 : 5.35) + LAG;
const E = speechEnd + 5.9; // the rest of the day starts after the first Done settles
// money: after Log, Home holds while the per-day figure rolls; then Finance.
const M = speechEnd + 1.6; // the Log tap
const endings = {
  '': { events: [], end: speechEnd + 8.0 },
  money: {
    events: [
      ...tap('Finance', M + 3.6),
      ...swipe(M + 5.0, 206, 700, Number(process.env.SWIPE1 || 380), 0.6),
      ...swipe(M + 8.0, 206, 700, Number(process.env.SWIPE2 || 380), 0.6),
    ],
    end: M + 11.0,
  },
  // The rest of the demo day in jumps, then the next morning. The edit uses
  // the evening for ending B and cuts from the first Done to the morning for
  // ending A (Pay Meralco, done before Mama asks again).
  day: {
    events: [
      ...clock(E, 0, 17, 20), ...tap('Done', E + 1.0, 0.07, true), ...tap('Complete Text Mama', E + 1.8),
      ...clock(E + 2.7, 0, 19, 50), ...tap('Done', E + 3.6, 0.07, true),
      ...swipe(E + 4.6, 206, 640, 340, 0.6),
      ...clock(E + 7.6, 1, 8, 10), ...tap('Complete Pay Meralco', E + 8.8),
    ],
    end: E + 11.4,
  },
};
const ending = endings[ENDING];
if (!ending) throw new Error(`unknown ending: ${ENDING}`);
const events = [
  ...tap('Create', 0.5, 0.75),
  ...WORDS.map(([w, t]) => [SPEECH_AT + t + LAG, say(w)]),
  ...tap('Done', speechEnd + 0.6),
  ...(MONEY ? tap('Log', M) : [...tap('Save', speechEnd + 1.6), ...tap('Done', speechEnd + 4.6)]),
  ...ending.events,
].sort((a, b) => a[0] - b[0]);
const END = PROBE ? speechEnd + 5.6 : ending.end;

// First time each semantics label shows up (cards, chips, the snackbar).
const seen = new Map();
async function watch() {
  const labels = await page.evaluate(() => [...document.querySelectorAll('flt-semantics')]
    .map((e) => (e.getAttribute('aria-label') || (e.textContent || '').trim()).split(String.fromCharCode(10))[0].trim())
    .filter((l) => l && l.length < 60));
  for (const l of labels) if (!seen.has(l)) seen.set(l, n / FPS);
}

let next = 0;
while (n / FPS < END) {
  while (next < events.length && events[next][0] <= n / FPS) await events[next++][1]();
  await step(true);
  await watch();
}
if (PROBE) {
  for (const spec of PROBE.split(',')) {
    const [d, h, m] = spec.split(':').map(Number);
    await clock(0, d, h, m)[0][1]();
    await play(1500, false);
    await page.screenshot({ path: path.join(OUT, `probe-${d}-${h}-${m}.png`) });
    const labels = await page.evaluate(() => [...document.querySelectorAll('flt-semantics')]
      .map((e) => e.getAttribute('aria-label') || '').filter((l) => l));
    fs.writeFileSync(path.join(OUT, `probe-${d}-${h}-${m}.txt`), [...new Set(labels)].join(String.fromCharCode(10)));
  }
  await browser.close();
  process.exit(0);
}
if (next < events.length) throw new Error('events left over');
fs.writeFileSync(path.join(OUT, 'events.json'), JSON.stringify({
  fps: FPS, view: VIEW, speechAt: SPEECH_AT, lag: LAG, words: WORDS, taps: log,
  labels: Object.fromEntries([...seen].filter(([, t]) => t > 0.4)),
}, null, 1));
console.log(`frames: ${n} (${(n / FPS).toFixed(1)} s at ${FPS} fps)`);
await browser.close();
