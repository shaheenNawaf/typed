// The launch video, frame by frame: the real app take (record.mjs) in a phone
// on the brand ground with an easing camera, touch rings and a lip-synced
// bubble of her talking; the Flow clips full-bleed; captions and the end card
// animated. Cuts land on the music's beat (beats.py). The sound (mix.py)
// follows the same timeline.
//
//   node tool/launch_video/record.mjs http://localhost:8765/ build/launch_video/take3
//   python tool/launch_video/beats.py
//   node tool/launch_video/compose.mjs B checked-off      (hook B|C, bed)
//   node tool/launch_video/compose.mjs B checked-off A    (ending A|B instead of the café)
//   node tool/launch_video/compose.mjs S checked-off A    (S: no call, she just talks; needs an ending)
//   node tool/launch_video/compose.mjs F checked-off B checklist
//        (F: opens on her F2 shot, already talking; it shrinks into the bubble at
//        the cut, so one face carries the whole video)
//
// Endings (from take4, recorded with `record.mjs … take4 day`): no café shot
// and no bubble of her face, only the app. A: the clock jumps to the next
// morning and Pay Meralco gets done. B: the rest of the day in jumps (Mia,
// Mama, the kids), ending on "Nothing else today" with tomorrow below.

import { createRequire } from 'module';
import { spawnSync } from 'child_process';
import fs from 'fs';
import path from 'path';
import { pathToFileURL } from 'url';
import { createHash } from 'crypto';
import { CAPTIONS } from './captions.mjs';
import { OUTROS, OUTRO_HELPERS } from './outros.mjs';

const require = createRequire(import.meta.url);
const { chromium } = require(process.env.APPDATA + '/npm/node_modules/playwright');

const HOOK = process.argv[2] || 'B';
const BED = process.argv[3] || 'checked-off';
const ENDING = (process.argv[4] || '').toUpperCase();
const OUTRO = process.argv[5] || 'basic'; // an end card from outros.mjs
const O = OUTROS[OUTRO];
if (!O) throw new Error(`unknown outro ${OUTRO}: ${Object.keys(OUTROS).join(' ')}`);
if (!['', 'A', 'B'].includes(ENDING)) throw new Error(`unknown ending ${ENDING}`);
const B = 'build/launch_video';
const TAKE = ENDING ? `${B}/take4` : `${B}/take3`;
const FLOW = `${B}/flow-frames`;
const FPS = 30;
const FLOW_FPS = 24;
const W = 1080, H = 1920;

// Flow clips. A newer take dropped in under the first name wins.
const R = 'docs/launch-video/flow';
const pick = (...files) => files.find((f) => fs.existsSync(f));
const CLIPS = {
  B: pick(`${R}/hooks/B3-hook.mp4`, `${R}/hooks/B2-jeepney.mp4`, `${R}/hooks/B-voice-note-720p.mp4`),
  C: pick(`${R}/hooks/C-sticky-storm-720p.mp4`),
  S: pick(`${R}/hooks/B3-hook.mp4`),
  // F2c: Flow's edit of F2 with the passengers behind her removed (same woman,
  // same line, words within 0.06 s of F2), upscaled to 720p in Flow.
  // ASK=<file in shots/> swaps in another talking clip, e.g. ASK=A2-ask-take2-720p.mp4.
  F: process.env.ASK ? `${R}/shots/${process.env.ASK}`
    : pick(`${R}/shots/F2c-clean-720p.mp4`, `${R}/shots/F2b-say-it.mp4`, `${R}/shots/F2-say-it-720p.mp4`),
  F2: pick(`${R}/shots/F2b-say-it.mp4`, `${R}/shots/F2-say-it-720p.mp4`),
  F3: pick(`${R}/shots/F3b-carinderia.mp4`, `${R}/shots/F3-carinderia-720p.mp4`),
};
const TALK = HOOK === 'F';
if (TALK) CLIPS.F2 = CLIPS.F; // hook F: one clip for the shot, the bubble and her voice
// Where her face sits in F2, for the bubble: [x, y, size] as fractions of width/height/width.
// Hook F's talking clips: her face for the bubble, where the hook starts in the
// clip, her speech [first word, end] in clip time, and how far her words run
// ahead of F2's (the app take's memo was timed to F2's words), and the top of
// the POV caption (clear of the phone in her hands).
// A2: Veo 3.1 Lite from B3's 6.3 s frame (B3's woman), jeep stopped in traffic.
const TALKS = {
  F2c: { face: [0.43, 0.33, 0.66], in: 0.35, speech: [0.6, 5.35], lead: 0, capTop: 1170 },
  A2: { face: [0.5, 0.33, 0.64], in: 0, speech: [0.09, 5.56], lead: -0.7, capTop: 1310 },
};
const TALK_KEY = TALK ? Object.keys(TALKS).find((k) => CLIPS.F2.includes(k)) : null;
const TK = TALKS[TALK_KEY] || TALKS.F2c;
const F2_FACE = TALK_KEY ? TK.face : CLIPS.F2.includes('F2c') ? [0.43, 0.33, 0.66] : CLIPS.F2.includes('F2b') ? [0.5, 0.36, 0.72] : [0.46, 0.37, 0.72];
// Hook F reads as a phone video, not a render: a little less colour and
// contrast, a phone's sharpening, and the grain.
const UGC = 'eq=saturation=0.9:contrast=0.97:gamma=1.03,unsharp=5:5:0.4';
// Phone footage has grain; Flow's is smooth, so it gets some (luma, moving).
const GRAIN = 'noise=c0s=12:c0f=t+u:c1s=3:c1f=t+u:c2s=3:c2f=t+u';
const FRAME_DIRS = {};
function frames(key, src, vf) {
  const stamp = Math.round(fs.statSync(src).mtimeMs);
  const hash = createHash('sha1').update(vf).digest('hex').slice(0, 8);
  const dir = `${FLOW}/${key}-${path.basename(src, '.mp4')}-${stamp}-${hash}`;
  if (!fs.existsSync(`${dir}/0001.jpg`)) {
    fs.mkdirSync(dir, { recursive: true });
    const r = spawnSync('ffmpeg', ['-hide_banner', '-loglevel', 'error', '-y', '-i', src, '-vf', `${vf},fps=${FLOW_FPS}`, '-q:v', '2', `${dir}/%04d.jpg`], { stdio: 'inherit' });
    if (r.status !== 0) throw new Error(`frames ${key}`);
  }
  FRAME_DIRS[key] = { dir, n: fs.readdirSync(dir).length };
}
const ev = JSON.parse(fs.readFileSync(`${TAKE}/events.json`, 'utf8'));
const beats = JSON.parse(fs.readFileSync(`${B}/beats.json`, 'utf8'))[BED];
if (!beats) throw new Error(`unknown bed ${BED}`);
{
  const full = `scale=1080:1920:force_original_aspect_ratio=increase:flags=lanczos,crop=1080:1920,${GRAIN}`;
  if (HOOK !== 'F') frames(HOOK, CLIPS[HOOK], full); // F plays F2full
  // F: frames at 1440x2560 so the punched-in window stays sharp in the page.
  if (TALK) frames('F2hd', CLIPS.F2, `scale=1440:2560:flags=lanczos,${UGC},${GRAIN}`);
  else frames('F2full', CLIPS.F2, full);
  if (!ENDING) frames('F3', CLIPS.F3, full);
  const [fx, fy, fs_] = F2_FACE;
  frames('F2', CLIPS.F2, `crop=iw*${fs_}:iw*${fs_}:iw*${fx}-iw*${fs_ / 2}:ih*${fy}-iw*${fs_ / 2},scale=420:420:flags=lanczos,${TALK ? UGC + ',' : ''}${GRAIN}`);
}
const takeLen = fs.readdirSync(TAKE).filter((f) => f.endsWith('.jpg')).length / FPS;
const label = (l) => { const t = ev.labels[l]; if (t == null) throw new Error(`label not seen: ${l}`); return t; };
const taps = ev.taps.filter((t) => t.type === 'down').map((d) => ({ ...d, up: ev.taps.find((u) => u.type === 'up' && u.t >= d.t).t }));
const [tapCreate, tapCheck, tapSave, tapDone, tapMia, tapMama, tapKids, tapMeralco] = taps;
const clocks = ev.taps.filter((t) => t.type === 'clock');
const swipe = ev.taps.find((t) => t.type === 'swipe');

// ---- Timeline (seconds). Content decides the cuts; the music fits around
// them (it starts on a beat at the first cut, and its own ending is spliced
// on a beat near the end card).
// B3: she listens to Mama with the phone at her ear, then brings the phone to
// her mouth. Veo made her shout between 0.75 s and 5 s, so that is cut out: a
// jump cut with a small punch-in. Mama's line is its own clip (MAMA).
const B3 = HOOK === 'B' && CLIPS.B.includes('B3-hook');
const MAMA = `${R}/hooks/B3-mama-voice.mp4`;
const B3_OUT = 0.75, B3_IN = 5.05, B3_END = 7.95, B3_PUNCH = 1.1;
// S: no call and no Mama. The same clip from where she glances at the phone
// (6.3 s); it reaches her mouth at ~6.9 s and her memo starts there, so the
// cut to the app (7.95 s) lands mid-sentence, the sheet already listening.
// F: her F2 shot from just before "Remind" (F2 time 0.54), cut between
// "Meralco" and "bukas" (1.78); the shot shrinks into the bubble over the app.
// B3's woman and F2's are visibly different people, so F never shows B3.
const SPEAK = HOOK === 'S' || TALK;
if (SPEAK && !ENDING) throw new Error(`hook ${HOOK} is cut for the endings (A|B)`);
const S_IN = 6.3, S_END = 7.95;
const F_IN = TK.in, F_CUT = F_IN + 1.45, MORPH = 0.42;
const T0 = TALK ? F_CUT - F_IN : SPEAK ? S_END - S_IN : B3 ? B3_OUT + B3_END - B3_IN : 3.6; // hook → app: the music starts here, on a beat
const P = beats.period;
const NEXT = label('in 4 h 50 min · 5:30 – 6:00 PM · Today');
const MEMO_FROM = ev.speechAt + ev.lag; // take time her F2-time 0 lines up with
let segs, VOICE0, F2_IN, F2_OUT;
if (HOOK === 'B' && !B3) {
  // Mama's voice note plays out under the app opening; then her own shot,
  // talking into the phone on the jeepney; back to the app as the words land.
  VOICE0 = T0 + 1.4; // F2-time f is heard at VOICE0 + f (her first word 2 s after the cut)
  F2_IN = T0 + 1.6;
  F2_OUT = VOICE0 + 2.3; // through "…Meralco bukas,"
  const off2 = VOICE0 + 0.1 - MEMO_FROM; // each word shows 0.1 s after it is said
  segs = [
    { mode: 'flow', dir: 'B', from: 0, a: 0, b: T0 },
    { mode: 'app', a: T0, b: F2_IN, off: T0 - 0.2 },
    { mode: 'flow', dir: 'F2full', from: F2_IN - VOICE0, a: F2_IN, b: F2_OUT },
    { mode: 'app', a: F2_OUT, b: NEXT + 1.3 + off2, off: off2 },
  ];
} else {
  // C, and B3: the hook, then the app straight through; she is heard over the
  // app with her face in a bubble (no full-frame shot of her talking).
  // S: her first word ("Remind", F2-time 0.6) as the phone reaches her mouth.
  if (SPEAK) VOICE0 = TALK ? -F_IN : 0.02;
  const off = SPEAK ? VOICE0 + (TALK ? TK.lead : 0) - MEMO_FROM + 0.1 : T0 - 0.2;
  if (!SPEAK) VOICE0 = MEMO_FROM + off - 0.1;
  segs = TALK ? [
    { mode: 'flow', dir: 'F2hd', from: F_IN, a: 0, b: T0 },
  ] : SPEAK ? [
    { mode: 'flow', dir: 'S', from: S_IN, a: 0, b: T0 },
  ] : B3 ? [
    { mode: 'flow', dir: 'B', from: 0, a: 0, b: B3_OUT },
    { mode: 'flow', dir: 'B', from: B3_IN, a: B3_OUT, b: T0, zoom: B3_PUNCH },
  ] : [
    { mode: 'flow', dir: 'C', from: 0.2, a: 0, b: T0 },
  ];
  segs.push({ mode: 'app', a: T0, b: NEXT + 1.3 + off, off });
}
// Where the screen jumps in time (timeline seconds): a blur and the clock pill hide it.
const JUMPS = [];
if (ENDING === 'B') {
  // Straight on through the afternoon and evening, to the scroll down to tomorrow.
  const g = segs.at(-1);
  g.b = swipe.t + swipe.dur + 1.7 + g.off;
  JUMPS.push(clocks[0].t + g.off, clocks[1].t + g.off);
} else if (ENDING === 'A') {
  // Cut from 12:40 to the next morning, once the snackbar has gone.
  const g = segs.at(-1);
  g.b = clocks[0].t - 0.02 + g.off;
  const off2 = g.b - (clocks[2].t + 0.3);
  segs.push({ mode: 'app', a: g.b, b: tapMeralco.t + 2.3 + off2, off: off2, noPunch: true });
  JUMPS.push(g.b);
}
const appEnd = segs.at(-1).b;
const cardAt = ENDING ? appEnd : appEnd + 3.4;
if (!ENDING) segs.push({ mode: 'flow', dir: 'F3', from: 0.3, a: appEnd, b: cardAt });
const spliceAt = T0 + Math.round((cardAt - T0) / P) * P;
let tailStart = beats.tail_beat;
// The card's beats (from its first frame; the first one at least 0.25 s in),
// so the outro's moves land on the music; its length follows from them.
const CB = [];
{
  let b = spliceAt - cardAt;
  while (b < 0.25) b += P;
  while (b - P >= 0.25) b -= P;
  for (let i = 0; i < 10; i++) CB.push(+(b + i * P).toFixed(4));
}
const OLEN = O.len(CB);
const want = cardAt + OLEN - 0.2 - spliceAt; // the track ends 0.2 s before the last frame
while (beats.end - tailStart > want + P / 2) tailStart += P;
while (beats.end - tailStart < want - P / 2) tailStart -= P;
const total = +(spliceAt + beats.end - tailStart + 0.2).toFixed(3);
segs.push({ mode: 'end', a: cardAt, b: total });

const seg = (t) => segs.find((g) => t >= g.a && t < g.b) || segs.at(-1);
// Take time → timeline, if that moment of the take is on screen.
const tlOf = (take) => {
  for (const g of segs) if (g.mode === 'app' && take + g.off >= g.a - 1e-6 && take + g.off < g.b) return take + g.off;
  return null;
};
const SPEECH = (TALK ? TK.speech : [0.6, 5.35]).map((f) => VOICE0 + f);

const captions = HOOK === 'B' && !B3 ? [
  ['hookB', 0.12, T0],
  ['say', T0 + 0.08, F2_IN],
  ['taglish', F2_IN, tlOf(label('Text')) + 0.25],
] : SPEAK ? [
  ['hookB', TALK ? 0 : 0.12, T0],
  // F: once her shot has mostly shrunk into the bubble.
  ['taglish', T0 + (TALK ? 0.3 : 0.08), tlOf(label('Text')) + 0.25],
] : [
  [B3 ? 'hookB' : 'hookC', 0.12, T0],
  ['say', T0 + 0.08, SPEECH[0]],
  ['taglish', SPEECH[0], tlOf(label('Text')) + 0.25],
];
captions.push(
  ['sorts', tlOf(label('Text')) + 0.25, tlOf(tapSave.t)],
  ['peso', tlOf(label('List saved · ₱250.00 logged')) + 0.15, tlOf(tapDone.t)],
);
// The clock pill rolls from one time to the next as the screen jumps
// (minutes from the demo day's midnight; 12:40 PM is 760).
const ROLL = 0.35;
const MIN = (d, h, m) => d * 1440 + h * 60 + m;
const clockMin = clocks.map((c) => MIN(c.d, c.h, c.m));
if (ENDING === 'B') {
  const falls = tlOf(swipe.t);
  captions.push(
    ['tidy', tlOf(tapDone.t), JUMPS[0] - ROLL],
    ['clock', JUMPS[0] - ROLL, JUMPS[1] - ROLL, { from: 760, to: clockMin[0], at: JUMPS[0] }],
    ['clock', JUMPS[1] - ROLL, falls, { from: clockMin[0], to: clockMin[1], at: JUMPS[1], stay: true }],
    ['falls', falls, cardAt],
  );
} else if (ENDING === 'A') {
  captions.push(
    ['tidy', tlOf(tapDone.t), JUMPS[0] - ROLL],
    ['clock', JUMPS[0] - ROLL, tlOf(tapMeralco.t), { from: 760, to: clockMin[2], at: JUMPS[0] }],
    ['paid', tlOf(tapMeralco.t), cardAt],
  );
} else {
  captions.push(['tidy', tlOf(tapDone.t), appEnd], ['sorted', appEnd + 0.1, cardAt]);
}
const clockText = (m) => {
  const d = Math.floor(m / 1440), h = Math.floor(m / 60) % 24, mm = Math.floor(m % 60);
  return `${d ? 'Sat ' : ''}${h % 12 || 12}:${String(mm).padStart(2, '0')} ${h < 12 ? 'AM' : 'PM'}`;
};

// The Up next card on the take's screen (fractions), from a frame at the Done tap.
const UPNEXT = { box: { x0: 0.045, x1: 0.955, y0: 0.495, y1: 0.655 }, cy: 0.575 };
// A list row around a tap on its check circle; its ring goes before the list
// moves the row into "done" (about 1.2 s after the tap).
const row = (tp) => ({ box: { x0: 0.03, x1: 0.97, y0: tp.y - 0.031, y1: tp.y + 0.031 }, cy: tp.y, dur: 1.0 });
// Every tap that finishes a task: a burst from the tap, a green ring on what got done.
const DONES = [[tapDone, UPNEXT]];
// The kids are the last task: Up next empties 0.1 s after the tap and the
// list moves up, so no ring there (it would land on other rows), only the burst.
if (ENDING === 'B') DONES.push([tapMia, UPNEXT], [tapMama, row(tapMama)], [tapKids, { ...UPNEXT, ring: false }]);
if (ENDING === 'A') DONES.push([tapMeralco, row(tapMeralco)]);

// Camera framings: the screen is S px tall on the canvas, and its point at
// fraction ay of its height sits at canvas y py.
const SHOT = {
  wide: { S: 1440, ay: 0, py: 410 },
  sheet: { S: 2480, ay: 0.43, py: 440 },
  home: { S: 2300, ay: 0.115, py: 440 },
  sat: { S: 2300, ay: 0.115, py: 540 }, // A's morning: "Saturday" clear of the two-line caption
  day: { S: 2300, ay: 0, py: 40 }, // further down: Anytime's rows, tomorrow; the snackbar (0.83+) stays out
};
const moves = [ // [take time, shot, ease seconds]
  [0, 'wide', 0],
  [label('Dialog') - 0.05, 'sheet', 0.65],
  [label('Save to') - 0.02, 'wide', 0.45],
  [label('List saved · ₱250.00 logged') + 0.05, 'home', 0.7],
  // B: the move happens inside the first time jump's blur.
  ...(ENDING === 'B' ? [[clocks[0].t - 0.2, 'day', 0.45]] : []),
  ...(ENDING === 'A' ? [[clocks[2].t, 'sat', 0]] : []), // on the cut
];

const ease = (x) => (x <= 0 ? 0 : x >= 1 ? 1 : x < 0.5 ? 4 * x * x * x : 1 - (-2 * x + 2) ** 3 / 2);
const outBack = (x) => { if (x >= 1) return 1; const c = 1.5; return 1 + (c + 1) * (x - 1) ** 3 + c * (x - 1) ** 2; };
const lerp = (a, b, k) => a + (b - a) * k;
function camera(take) {
  let cur = SHOT.wide;
  for (const [at, shot, dur] of moves) {
    if (take < at) break;
    const k = dur ? ease((take - at) / dur) : 1;
    const to = SHOT[shot];
    const S = lerp(cur.S, to.S, k);
    const top = lerp(cur.py - cur.ay * cur.S, to.py - to.ay * to.S, k);
    cur = { S, ay: 0, py: top };
  }
  return { S: cur.S, top: cur.py - cur.ay * cur.S };
}
const flowFrame = (key, sec) => `${FRAME_DIRS[key].dir}/${String(Math.min(Math.floor(sec * FLOW_FPS) + 1, FRAME_DIRS[key].n)).padStart(4, '0')}.jpg`;

// F: her shot, seen through a window (HW, in the frame's 1080x1920 units) a
// little closer than the clip: the seatmates' sleeves at its edges stay out,
// and it drifts like a hand-held phone with a slow push in. At the cut the
// window eases to the bubble's crop (F2_FACE) while the box on screen eases
// from full screen to the bubble (right 56, top 96, 300 px).
const BUB = { x: W - 56 - 300, y: 96, s: 300 };
const HW = { x: 105, y: 180, w: 864, h: 1536 };
function hookWin(t) {
  const z = 1 + 0.035 * ease(Math.min(1, t / (T0 + MORPH)));
  const u = HW.w / W; // frame units per output pixel
  const dx = (6 * Math.sin(2 * Math.PI * 0.43 * t + 1.1) + 3 * Math.sin(2 * Math.PI * 1.27 * t + 0.3)) * u;
  const dy = (5 * Math.sin(2 * Math.PI * 0.61 * t + 2.0) + 2.5 * Math.sin(2 * Math.PI * 1.53 * t + 0.9)) * u;
  const w = HW.w / z, h = HW.h / z;
  return { x: HW.x + (HW.w - w) / 2 + dx, y: HW.y + (HW.h - h) / 2 + dy, w, h };
}
function morph(t) {
  const k = t < T0 ? 0 : ease((t - T0) / MORPH), hw = hookWin(t);
  const [fx, fy, fs_] = F2_FACE, cs = fs_ * W;
  const c = { x: lerp(hw.x, fx * W - cs / 2, k), y: lerp(hw.y, fy * H - cs / 2, k), w: lerp(hw.w, cs, k), h: lerp(hw.h, cs, k) };
  const sc = Math.exp(lerp(Math.log(W / hw.w), Math.log(BUB.s / cs), k));
  const cx = lerp(W / 2, BUB.x + BUB.s / 2, k), cy = lerp(H / 2, BUB.y + BUB.s / 2, k);
  const w = c.w * sc, h = c.h * sc;
  return { src: flowFrame('F2hd', t - VOICE0), k, box: { x: cx - w / 2, y: cy - h / 2, w, h }, img: { x: -c.x * sc, y: -c.y * sc, s: sc } };
}
// Her voice level per frame of F2 (voice band, de-noised: words peak near
// -12 dB, the jeepney between them sits near -35), eased like a meter.
const LVL = (() => {
  if (!TALK) return [0];
  const r = spawnSync('ffmpeg', ['-v', 'error', '-i', CLIPS.F2, '-af', 'highpass=f=400,lowpass=f=3500,afftdn=nr=20:nf=-30',
    '-ac', '1', '-ar', '16000', '-f', 'f32le', '-'], { maxBuffer: 1 << 28 });
  const b = Buffer.from(r.stdout), x = new Float32Array(b.buffer.slice(b.byteOffset, b.byteOffset + b.length));
  const hop = 16000 / FPS, out = [];
  let s = 0;
  for (let i = 0; i * hop < x.length; i++) {
    let e = 0, n = 0;
    for (let j = Math.floor((i - 0.5) * hop); j < (i + 0.5) * hop; j++) if (j >= 0 && j < x.length) { e += x[j] * x[j]; n++; }
    const v = Math.min(1, Math.max(0, (10 * Math.log10(e / Math.max(1, n) + 1e-12) + 32) / 20));
    s += (v > s ? 0.65 : 0.2) * (v - s);
    out.push(s);
  }
  return out;
})();
const lvlAt = (f2) => LVL[Math.max(0, Math.min(LVL.length - 1, Math.round(f2 * FPS)))];

function frameState(t) {
  const g = seg(t);
  const st = { t, caption: null, mode: g.mode };
  for (const [id, s, e, c] of captions) {
    // Captions pop in quickly and change on the cut: no fade-outs.
    // F's hook caption is the platform's own text style, there from the first frame.
    if (t >= s && t < e) st.caption = g.mode !== 'app' && TALK
      ? { text: CAPTIONS[id === 'hookB' ? 'hookUgc' : id], kind: 'ugc', in: 9, out: 9, id }
      : { text: CAPTIONS[id], kind: g.mode === 'app' ? 'app' : 'flow', in: (t - s) / 0.12, out: 9, id };
    if (t >= s && t < e && id === 'clock') {
      const k = ease((t - (c.at - ROLL)) / ROLL);
      st.caption = { text: clockText(lerp(c.from, c.to, k)), kind: 'clock', in: c.stay ? 9 : (t - s) / 0.12, rolling: k > 0 && k < 1, id };
    }
  }
  if (g.mode === 'flow' && TALK) {
    st.morph = morph(t);
  } else if (g.mode === 'flow') {
    st.src = flowFrame(g.dir, g.from + t - g.a);
    st.zoom = g.zoom || 1;
  } else if (g.mode === 'app') {
    const take = t - g.off;
    st.src = `${TAKE}/f${String(Math.min(Math.round(take * FPS), Math.round(takeLen * FPS) - 1)).padStart(5, '0')}.jpg`;
    const cam = camera(take);
    const punch = g.noPunch ? 1 : 1 + 0.05 * (1 - ease((t - g.a) / 0.3));
    st.cam = { S: cam.S * punch, top: cam.top - (punch - 1) * 300 };
    // A time jump: the screen blurs through it and the camera breathes out.
    for (const j of JUMPS) {
      const d = Math.abs(t - j);
      if (d < 0.2) {
        const k = 1 - d / 0.2;
        st.blur = 9 * k * k;
        const br = 1 - 0.03 * k, cy = st.cam.top + 0.45 * st.cam.S;
        st.cam = { S: st.cam.S * br, top: cy - (cy - st.cam.top) * br };
      }
    }
    // A task done: a push-in toward it, a burst from the tap, and a ring on it
    // while it turns into the next task (Up next) or ticks off (a row).
    for (const [tp, at] of DONES) {
      const dk = take - tp.t;
      if (!(dk >= 0 && dk < 1.6)) continue;
      const push = 1 + 0.04 * Math.sin(Math.PI * Math.min(1, dk / 1.2));
      const cy = st.cam.top + at.cy * st.cam.S;
      st.cam = { S: st.cam.S * push, top: cy - (cy - st.cam.top) * push };
      st.burst = { x: tp.x, y: tp.y, k: dk / 0.6 };
      if (at.ring !== false && dk < (at.dur || 1.6)) st.hl = { ...at.box, k: dk / (at.dur || 1.6), tone: 'done' };
    }
    st.touch = null;
    for (const tp of taps) {
      if (take >= tp.t - 0.02 && take < tp.up + 0.3) {
        st.touch = { x: tp.x, y: tp.y, held: take < tp.up, since: take - tp.t, after: take - tp.up, hold: tp.up - tp.t > 0.2 };
      }
    }
    // The scroll: the finger rides up with the list, eased like the drag.
    if (swipe && take >= swipe.t - 0.02 && take < swipe.t + swipe.dur + 0.4) {
      const p = Math.min(1, Math.max(0, (take - swipe.t) / swipe.dur)), k = 1 - (1 - p) ** 3;
      const end = swipe.t + swipe.dur + 0.07;
      st.touch = { x: swipe.x, y: lerp(swipe.y0, swipe.y1, k), held: take < end, since: take - swipe.t, after: take - end, hold: false };
    }
    // A ring around the money line once Home is back: the per-day figure moved.
    const h0 = label('List saved · ₱250.00 logged') + 0.55;
    if (take >= h0 && take < Math.min(h0 + 1.9, tapDone.t - 0.1)) st.hl = { x0: 0.05, x1: 0.95, y0: 0.266, y1: 0.344, k: (take - h0) / 1.9 };
    // Her face in a bubble while she talks over the app. F: her full shot
    // shrinks into it at the cut, and a ring pulses with her voice.
    const b0 = TALK ? T0 : HOOK === 'B' && !B3 ? F2_OUT : SPEECH[0] - 0.35, b1 = SPEECH[1] + 0.35;
    if ((!ENDING || TALK) && t >= b0 && t < b1 + 0.2) {
      if (TALK && t < T0 + MORPH) st.morph = morph(t);
      else st.bubble = {
        src: flowFrame('F2', Math.max(0, t - VOICE0)),
        k: t < b1 ? (TALK ? 1 : outBack((t - b0) / 0.3)) : 1 - ease((t - b1) / 0.2),
        mic: TALK ? Math.max(0, outBack((t - T0 - MORPH + 0.08) / 0.3)) : null,
        lvl: TALK ? lvlAt(t - VOICE0) : 0,
      };
    }
  } else {
    st.e = t - cardAt;
  }
  return st;
}

// ---- The page.
const abs = (p) => pathToFileURL(path.resolve(p)).href;
const HER = FRAME_DIRS[HOOK] && (HOOK === 'S' || B3) ? abs(flowFrame(HOOK, 7.55)) : '';
const html = `<!DOCTYPE html><html><head><meta charset="utf-8">
<link href="https://fonts.googleapis.com/css2?family=Outfit:wght@400;600;700&family=TikTok+Sans:wght@600&family=JetBrains+Mono:wght@700&family=Material+Icons+Round&display=block" rel="stylesheet">
<style>
*{margin:0;box-sizing:border-box}
html,body{width:${W}px;height:${H}px;overflow:hidden;background:#4646B8}
.ground{position:absolute;inset:0;background:radial-gradient(120% 80% at 80% 10%,#6B6BE0 0%,#5B5BD6 45%,#4646B8 100%)}
.ground:after{content:'t.';position:absolute;left:-140px;top:560px;font:700 1500px/1 "JetBrains Mono",monospace;color:#ffffff0b;letter-spacing:-.06em}
#phone{position:absolute;left:50%;transform-origin:0 0;border-radius:64px;overflow:hidden;
  box-shadow:0 0 0 14px #0d0d16,0 0 0 16px #ffffff22,0 60px 120px rgba(10,10,40,.55)}
#phone img{display:block;width:100%;height:100%}
#hl{position:absolute;border-radius:28px;border:5px solid #FF7A66;box-shadow:0 0 0 0 #FF7A6688,0 0 40px #FF7A6655}
#hl.done{border-color:#7DE3A1;box-shadow:0 0 40px #7DE3A166}
#flash{position:absolute;border-radius:28px;background:#fff}
#burst{position:absolute;left:0;top:0;width:0;height:0}
#burst i{position:absolute;border-radius:50%;display:block}
#touch{position:absolute;border-radius:50%;pointer-events:none}
#scrim{position:absolute;left:0;right:0;top:0;height:470px;background:linear-gradient(#5555cf 0%,#5555cfee 45%,#5555cf00 100%)}
#full{position:absolute;inset:0;width:${W}px;height:${H}px;object-fit:cover}
#bubble{position:absolute;right:56px;top:96px;width:300px;height:300px;border-radius:50%;overflow:hidden;
  box-shadow:0 0 0 8px #fff,0 24px 50px rgba(10,10,40,.45);transform-origin:70% 30%}
#bubble img{width:100%;height:100%}
#morph{position:absolute;overflow:hidden}
#morph img{position:absolute;left:0;top:0;width:${W}px;height:${H}px;transform-origin:0 0}
#mic{position:absolute;right:56px;top:350px;width:84px;height:84px;border-radius:50%;background:#FF7A66;display:flex;align-items:center;justify-content:center;
  box-shadow:0 10px 24px rgba(0,0,0,.3)}
.cap{position:absolute;color:#fff;font:700 78px/1.08 Outfit,sans-serif;letter-spacing:-.025em}
.cap.app{left:70px;top:150px;width:640px}
.cap.clock{left:70px;top:150px}
.cap.clock span.t{display:inline-flex;align-items:center;gap:22px;background:#fff;color:#4646B8;border-radius:999px;padding:20px 40px 22px 30px;
  font:700 76px/1 "JetBrains Mono",monospace;letter-spacing:-.04em;box-shadow:0 18px 40px rgba(10,10,40,.3)}
.cap.clock svg{flex:none}
.cap.flow{left:90px;right:90px;top:250px;text-align:center}
.cap.ugc{left:70px;right:70px;top:${TK.capTop}px;text-align:center}
.cap.ugc span.t{font:600 62px/1.38 "TikTok Sans",sans-serif;color:#161823;background:#fff;padding:5px 22px 7px;border-radius:14px;
  -webkit-box-decoration-break:clone;box-decoration-break:clone;letter-spacing:-.005em}
.cap.flow span.t{display:inline-block;max-width:900px;font-size:72px;line-height:1.12;background:rgba(14,14,30,.58);border-radius:30px;padding:22px 36px 26px;box-shadow:0 18px 40px rgba(0,0,0,.25)}
.p{color:#FF7A66}
${O.css.trim()}
</style></head><body>
<div class="ground"></div>
<div id="phone"><img id="screen"><div id="flash"></div><div id="hl"></div><div id="burst"></div><div id="touch"></div></div>
<div id="scrim"></div>
<img id="full">
<div id="morph"><img id="mimg"></div>
<div id="bubble"><img id="bimg"></div>
<div id="mic"><svg width="40" height="40" viewBox="0 0 24 24" fill="#fff"><path d="M12 14a3 3 0 0 0 3-3V5a3 3 0 0 0-6 0v6a3 3 0 0 0 3 3zm5-3a5 5 0 0 1-10 0H5a7 7 0 0 0 6 6.92V21h2v-3.08A7 7 0 0 0 19 11h-2z"/></svg></div>
<div id="cap" class="cap"></div>
<div id="end">${O.html.replace('ICON', abs('design/branding/icon-1024.png')).replace('HER', HER)}</div>
<script>
const $ = (id) => document.getElementById(id);
const OB = ${JSON.stringify({ beats: CB })};
const ease = (x) => (x <= 0 ? 0 : x >= 1 ? 1 : 1 - (1 - x) ** 3);
const back = (x) => { if (x >= 1) return 1; if (x <= 0) return 0; const c = 1.7; return 1 + (c + 1) * (x - 1) ** 3 + c * (x - 1) ** 2; };
${OUTRO_HELPERS.map((f) => f.toString()).join(String.fromCharCode(10))}
const OUTRO_DRAW = function ${O.draw.toString()};
async function load(img, src) {
  if (!src) return;
  if (img.dataset.src === src) return;
  img.dataset.src = src; img.src = src; await img.decode();
}
window.render = async (st) => {
  const show = (id, on) => { $(id).style.display = on ? '' : 'none'; };
  show('phone', st.mode === 'app'); show('scrim', st.mode === 'app'); show('full', st.mode === 'flow' && !st.morph);
  show('end', st.mode === 'end'); show('bubble', !!st.bubble); show('mic', !!st.bubble); show('morph', !!st.morph);
  document.querySelector('.ground').style.display = st.mode === 'flow' ? 'none' : '';
  if (st.mode === 'flow') {
    await load($('full'), st.src);
    Object.assign($('full').style, { transformOrigin: '45% 32%', transform: 'scale(' + (st.zoom || 1) + ')' });
  }
  if (st.mode === 'app') {
    await load($('screen'), st.src);
    $('screen').style.filter = st.blur ? 'blur(' + st.blur.toFixed(2) + 'px)' : '';
    const S = st.cam.S, Wd = S * ${ev.view.width / ev.view.height};
    Object.assign($('phone').style, { width: Wd + 'px', height: S + 'px', top: st.cam.top + 'px', marginLeft: (-Wd / 2) + 'px',
      borderRadius: (64 * S / 1440) + 'px' });
    $('scrim').style.opacity = Math.min(1, Math.max(0, (S - 1440) / 500));
    const hl = $('hl'), fl = $('flash'), bu = $('burst');
    hl.className = st.hl && st.hl.tone === 'done' ? 'done' : '';
    if (st.hl && st.hl.tone === 'done') {
      const k = st.hl.k * 1.6;
      Object.assign(fl.style, { display: '', left: st.hl.x0 * Wd + 'px', top: st.hl.y0 * S + 'px', width: (st.hl.x1 - st.hl.x0) * Wd + 'px',
        height: (st.hl.y1 - st.hl.y0) * S + 'px', opacity: 0.16 * Math.max(0, 1 - k / 0.35) });
    } else fl.style.display = 'none';
    if (st.burst && st.burst.k < 1) {
      const b = st.burst, cx = b.x * Wd, cy = b.y * S, R = (60 + 150 * ease(b.k)) * S / 1440;
      if (!bu.children.length) for (let i = 0; i < 12; i++) bu.appendChild(document.createElement('i'));
      [...bu.children].forEach((d, i) => {
        const a = (i / 12) * Math.PI * 2 + 0.2, r = R * (i % 2 ? 0.78 : 1), sz = (i % 2 ? 12 : 18) * S / 1440 * (1 - 0.6 * b.k);
        Object.assign(d.style, { left: (cx + Math.cos(a) * r - sz / 2) + 'px', top: (cy + Math.sin(a) * r - sz / 2) + 'px',
          width: sz + 'px', height: sz + 'px', background: i % 3 === 0 ? '#FF7A66' : i % 3 === 1 ? '#7DE3A1' : '#ffffff', opacity: 1 - b.k ** 2 });
      });
      bu.style.display = '';
    } else bu.style.display = 'none';
    if (st.hl) {
      const k = st.hl.k, a = Math.min(1, k / 0.12, (1 - k) / 0.2), pulse = 1 + 0.03 * Math.sin(k * Math.PI * 3);
      Object.assign(hl.style, { display: '', left: st.hl.x0 * Wd + 'px', top: st.hl.y0 * S + 'px', width: (st.hl.x1 - st.hl.x0) * Wd + 'px',
        height: (st.hl.y1 - st.hl.y0) * S + 'px', opacity: a, transform: 'scale(' + (pulse + 0.08 * (1 - ease(k / 0.2))) + ')' });
    } else hl.style.display = 'none';
    const tc = $('touch');
    if (st.touch) {
      const tp = st.touch, r = 46 * S / 1440;
      let scale = 1, a = 0.42, ring = 0;
      if (tp.held) { scale = 0.85 + 0.15 * ease(tp.since / 0.12); ring = tp.hold ? Math.min(1, tp.since / 0.7) : 0; }
      else { scale = 1 + 0.9 * ease(tp.after / 0.3); a = 0.42 * (1 - ease(tp.after / 0.3)); }
      Object.assign(tc.style, { display: '', left: (tp.x * Wd - r) + 'px', top: (tp.y * S - r) + 'px', width: 2 * r + 'px', height: 2 * r + 'px',
        background: 'rgba(255,255,255,' + a + ')', transform: 'scale(' + scale + ')',
        boxShadow: '0 0 0 ' + (3 + ring * 10) + 'px rgba(255,255,255,' + (a * 0.9) + ')' });
    } else tc.style.display = 'none';
  }
  if (st.morph) {
    const m = st.morph, b = m.box;
    await load($('mimg'), m.src);
    Object.assign($('morph').style, { left: b.x + 'px', top: b.y + 'px', width: b.w + 'px', height: b.h + 'px',
      borderRadius: (Math.min(b.w, b.h) / 2) * Math.min(1, m.k * 1.25) + 'px',
      boxShadow: '0 0 0 ' + (8 * m.k) + 'px #fff,0 24px 50px rgba(10,10,40,' + (0.45 * m.k) + ')' });
    $('mimg').style.transform = 'translate(' + m.img.x + 'px,' + m.img.y + 'px) scale(' + m.img.s + ')';
  }
  if (st.bubble) {
    await load($('bimg'), st.bubble.src);
    const mk = st.bubble.mic == null ? st.bubble.k : st.bubble.mic * st.bubble.k, l = st.bubble.lvl || 0;
    $('bubble').style.transform = 'scale(' + st.bubble.k + ')';
    // Speaking: a coral ring outside the white one, out and back with her voice.
    $('bubble').style.boxShadow = '0 0 0 8px #fff,0 0 0 ' + (8 + 4 + 20 * l).toFixed(1) + 'px rgba(255,122,102,' + (0.22 + 0.6 * l).toFixed(2) + '),0 24px 50px rgba(10,10,40,.45)';
    $('mic').style.transform = 'scale(' + mk + ')';
    $('mic').style.opacity = Math.min(1, mk);
  }
  const cap = $('cap');
  if (st.caption) {
    const c = st.caption, k = ease(Math.min(c.in, 1)), o = 1;
    const text = c.kind === 'clock' || c.kind === 'ugc' ? c.text : c.text.replace(/([.?!])$/, '<span class="p">$1</span>');
    const ff = '<svg width="58" height="40" viewBox="0 0 29 20"><path d="M1 1l12 9-12 9zM15 1l12 9-12 9z" fill="#FF7A66"/></svg>';
    cap.className = 'cap ' + c.kind;
    cap.innerHTML = c.kind === 'flow' || c.kind === 'ugc' ? '<span class="t">' + text + '</span>'
      : c.kind === 'clock' ? '<span class="t">' + ff + text + '</span>' : text;
    cap.style.opacity = Math.min(k, o);
    cap.style.transform = 'translateY(' + (16 * (1 - k)) + 'px)';
    cap.style.display = '';
  } else cap.style.display = 'none';
  if (st.mode === 'end') OUTRO_DRAW(st.e, OB);
};
</script></body></html>`;

const NAME = `${HOOK}${TALK_KEY && TALK_KEY !== 'F2c' ? '-' + TALK_KEY : ''}${ENDING ? '-end' + ENDING : ''}-${BED}${OUTRO === 'basic' ? '' : '-' + OUTRO}`;
const out = `${B}/compose-${NAME}`;
fs.rmSync(out, { recursive: true, force: true });
fs.mkdirSync(`${out}/frames`, { recursive: true });
fs.writeFileSync(`${out}/page.html`, html);

const browser = await chromium.launch({ args: ['--allow-file-access-from-files'] });
const page = await browser.newPage({ viewport: { width: W, height: H } });
await page.goto(abs(`${out}/page.html`), { waitUntil: 'networkidle' });
await page.evaluate(() => document.fonts.ready);
const N = Math.round(total * FPS);
for (let i = 0; i < N; i++) {
  const st = frameState(i / FPS);
  for (const k of ['src']) if (st[k]) st[k] = abs(st[k]);
  if (st.bubble) st.bubble.src = abs(st.bubble.src);
  if (st.morph) st.morph.src = abs(st.morph.src);
  await page.evaluate((s) => window.render(s), st);
  await page.screenshot({ path: `${out}/frames/${String(i).padStart(5, '0')}.jpg`, type: 'jpeg', quality: 92 });
  if (i % 90 === 0) process.stdout.write(`${i}/${N} `);
}
await browser.close();

// ---- The sound follows the same timeline.
const sfx = (type, take, extra = {}) => {
  const at = tlOf(take);
  return at == null ? [] : [{ type, at, ...extra }];
};
const timeline = {
  total, T0, fps: FPS,
  // B: Mama's voice note plays out under the app opening; the music dips under it.
  // B3: the hook's own jeepney sound, low, and Mama's line over it as the call
  // (earpiece band, see mix.py).
  // F: no hook sound of its own; her clip's sound (the voice bus) runs from the first frame.
  hook: TALK ? null : SPEAK
    // The jeepney under her shot (Whisper hears no speech in it after 4.3 s).
    ? { src: CLIPS.S, from: S_IN, len: T0 + 0.2, fout: 0.3, duck: false, lvl: -28 }
    : B3
    // Only 4.3–8.0 s of its sound: before that it carries her shouting (cut from the picture).
    ? { src: CLIPS.B, from: 4.3, len: T0 + 0.2, fout: 0.3, duck: false, lvl: -28 }
    : HOOK === 'B'
      ? { src: 'docs/launch-video/flow/hooks/B-voice-note-720p.mp4', from: 0, len: 5.9, fout: 0.4, duck: true }
      : { src: 'docs/launch-video/flow/hooks/C-sticky-storm-720p.mp4', from: 0.2, len: T0 + 0.3, fout: 0.3, duck: false },
  // "Anak," + "yung Meralco ha, bukas na yung due." (pause tightened), done before the cut.
  mama: B3 ? { src: MAMA, parts: [[0, 0.56], [1.42, 4.18]], gap: 0.1, at: 0.05 } : null,
  music: { file: `docs/launch-video/audio/${beats.file}`, from: beats.beat, at: T0, spliceAt, tailStart, end: beats.end },
  // B: her clip's own sound from its start (the jeepney under her shot), so it
  // crossfades with the end of Mama's note instead of cutting in.
  voice: TALK
    ? { src: CLIPS.F2, from: F_IN, to: 5.95, at: 0, fin: 0.03, fout: 0.5 }
    : HOOK === 'B' && !B3
    ? { src: 'docs/launch-video/flow/shots/F2-say-it-720p.mp4', from: 0, to: 5.95, at: VOICE0, fin: 0.45, fout: 0.5 }
    : { src: 'docs/launch-video/flow/shots/F2-say-it-720p.mp4', from: 0.35, to: 5.95, at: VOICE0 + 0.35, fin: 0.2, fout: 0.5 },
  // The café sound leads the cut a little and trails under the card.
  f3: ENDING ? null : { src: 'docs/launch-video/flow/shots/F3-carinderia-720p.mp4', from: 0.0, at: appEnd - 0.3, len: cardAt - appEnd + 0.9, fin: 0.3, fout: 0.6 },
  sfx: [
    ...sfx('tap', tapCreate.t),
    ...sfx('hold', tapCreate.t, { dur: tapCreate.up - tapCreate.t }),
    ...sfx('whoosh', label('Dialog') - 0.05),
    ...sfx('pop', label('Pay'), { n: 0 }),
    ...sfx('pop', label('Text'), { n: 1 }),
    ...sfx('pop', label('Lunch'), { n: 2 }),
    ...sfx('tap', tapCheck.t),
    ...sfx('whoosh', label('Save to') - 0.05, { soft: true }),
    ...sfx('tap', tapSave.t),
    ...sfx('drop', tapSave.t + 0.05),
    ...sfx('pop', label('List saved · ₱250.00 logged') + 0.55, { n: 1 }),
    ...DONES.flatMap(([tp]) => [...sfx('tap', tp.t), ...sfx('check', tp.t + 0.04)]),
    ...JUMPS.flatMap((j) => [{ type: 'ticks', at: j - ROLL }, { type: 'whoosh', at: j - 0.2, soft: true }]),
    ...O.sfx(CB).map((x) => ({ ...x, at: +(cardAt + x.at).toFixed(4) })),
  ],
};
fs.writeFileSync(`${out}/timeline.json`, JSON.stringify(timeline, null, 1));
const mix = spawnSync('python', ['tool/launch_video/mix.py', `${out}/timeline.json`, `${out}/mix.wav`], { stdio: 'inherit' });
if (mix.status !== 0) process.exit(1);

const dest = `docs/launch-video/renders/v2/${ENDING ? 'endings/' : ''}typed-ugc-${NAME}.mp4`;
fs.mkdirSync(path.dirname(dest), { recursive: true });
const enc = spawnSync('ffmpeg', ['-hide_banner', '-loglevel', 'error', '-y', '-framerate', String(FPS), '-i', `${out}/frames/%05d.jpg`, '-i', `${out}/mix.wav`,
  '-c:v', 'libx264', '-preset', 'slow', '-crf', '17', '-pix_fmt', 'yuv420p', '-r', String(FPS),
  '-c:a', 'aac', '-b:a', '192k', '-shortest', '-movflags', '+faststart', dest], { stdio: 'inherit' });
if (enc.status !== 0) process.exit(1);
console.log(`\n${dest} (${total.toFixed(2)} s; cuts ${segs.map((g) => g.a.toFixed(2)).join(' ')}; ${beats.bpm} bpm)`);
