// Trial reels: six hooks x four bodies x two end cards, in the style of the "Saan napunta?" money reel
// (compose_money.mjs, BG=grid, which this started as a copy of and leaves untouched). No voice.
//
//   node tool/launch_video/reel.mjs <hook> <body> [outro]
//     hook   h1 petsa de peligro | h2 three in one | h3 instant demo (money only) | h4 the number
//            | h5 taglish | h6 offline
//     body   money | day | notes | tour
//     outro  checklist (default) | sayit
//   ONLY=<secs,...>  renders those stills only (build/launch_video/reel-<hook>-<body>-<outro>/frames)
//   STEMS=1          passes through to mix.py
//
// The runbook is docs/launch-video/RUNBOOK-reels.md. Every sound is a recorded CC0 effect.

import { createRequire } from 'module';
import { spawnSync } from 'child_process';
import fs from 'fs';
import path from 'path';
import { pathToFileURL } from 'url';
import { OUTROS, OUTRO_HELPERS } from './outros.mjs';
import { CAPTIONS } from './captions.mjs';
import { ASPECT, NOTES, TOUR, H5 } from './reel_beats.mjs';

const require = createRequire(import.meta.url);
const { chromium } = require(process.env.APPDATA + '/npm/node_modules/playwright');

const [HOOK, BODY, OUTRO = 'checklist'] = process.argv.slice(2);
if (!['h1', 'h2', 'h3', 'h4', 'h5', 'h6'].includes(HOOK)) throw new Error(`hook must be h1..h6, not ${HOOK}`);
if (!['money', 'day', 'notes', 'tour'].includes(BODY)) throw new Error(`body must be money, day, notes or tour, not ${BODY}`);
if (!['checklist', 'sayit'].includes(OUTRO)) throw new Error(`outro must be checklist or sayit, not ${OUTRO}`);
if (HOOK === 'h3' && BODY !== 'money') throw new Error('h3 only works with money');
// h4 reads the money take's per-day figure (₱1,228); the day body's screen says ₱1,233.
if (HOOK === 'h4' && BODY !== 'money') throw new Error('h4 only works with money (its number is the money take\'s)');

const BED = 'checked-off';
const B = 'build/launch_video';
// overrides (refresh runbook): TAKE_MONEY, TAKE_DAY, SCREENS, OUT_ROOT
const MONEY = process.env.TAKE_MONEY || `${B}/take-money`;
const TAKE = BODY === 'day' ? (process.env.TAKE_DAY || `${B}/take4`) : MONEY;
const SCREENS = process.env.SCREENS || 'docs/store-screenshots/screens';
const OUT_ROOT = process.env.OUT_ROOT || 'docs/launch-video/renders/v2';
const FPS = 30;
const W = 1080, H = 1920;
const GAP = 12; // px between a ring's inner edge and the element it encloses (the check wants 8 to 20)

const readEv = (dir) => JSON.parse(fs.readFileSync(`${dir}/events.json`, 'utf8'));
const moneyEv = readEv(MONEY);
const isTake = BODY === 'money' || BODY === 'day';
const ev = isTake ? readEv(TAKE) : null;
const beats = JSON.parse(fs.readFileSync(`${B}/beats.json`, 'utf8'))[BED];
if (!beats) throw new Error(`unknown bed ${BED}`);
const takeLen = isTake ? fs.readdirSync(TAKE).filter((f) => f.endsWith('.jpg')).length / FPS : 0;
const label = (l) => { const t = ev.labels[l]; if (t == null) throw new Error(`label not seen: ${l}`); return t; };
const taps = isTake ? ev.taps.filter((t) => t.type === 'down').map((d) => ({ ...d, up: ev.taps.find((u) => u.type === 'up' && u.t >= d.t).t })) : [];
const swipes = isTake ? ev.taps.filter((t) => t.type === 'swipe') : [];
const view = (ev || moneyEv).view;

const abs = (p) => pathToFileURL(path.resolve(p)).href;
const clamp = (x) => Math.max(0, Math.min(1, x));
const ease = (x) => (x <= 0 ? 0 : x >= 1 ? 1 : x < 0.5 ? 4 * x * x * x : 1 - (-2 * x + 2) ** 3 / 2);
const outC = (x) => 1 - (1 - clamp(x)) ** 3;
const lerp = (a, b, k) => a + (b - a) * k;

// ---- Timeline (seconds). Drawn hooks run 2.4 s and whip away in 0.3 s; h3 has no opening.
const DRAWN = HOOK !== 'h3';
const T0 = DRAWN ? 2.4 : 0;
const WHIP = DRAWN ? 0.3 : 0;
const O = OUTROS[OUTRO];

// The coral ring's own animation (see drawHl in the page): its box scales about its middle.
const RING_DUR = 1.9;
const pulse = (k) => 1 + 0.03 * Math.sin(k * Math.PI * 3) + 0.08 * (1 - outC(k / 0.2));
// A ring box around a tight element box: pads it so that at ring-progress k, with the screen S px
// tall, the ring's inner edge (5 px border inside the box) sits GAP px outside the element.
function ringFrac(b, S, k) {
  const Wd = S * ASPECT, sc = pulse(k);
  const pad = (dim) => (GAP + 5 + dim / 2) / sc - dim / 2;
  const px = pad((b.x1 - b.x0) * Wd), py = pad((b.y1 - b.y0) * S);
  return { x0: b.x0 - px / Wd, x1: b.x1 + px / Wd, y0: b.y0 - py / S, y1: b.y1 + py / S };
}

// ---- Bodies. Each returns { cardAt, CAPS, RINGS, segs?, JUMPS?, still?, camera?, ..., sfx(s, tl) }.
let tlOf = () => null; // take time -> timeline time (take bodies); set below
const body = (() => {
  if (BODY === 'money') return moneyBody();
  if (BODY === 'day') return dayBody();
  return stillBody();
})();
const { cardAt } = body;

function moneyBody() {
  const [tapCreate, tapDone, tapLog, tapFin] = taps;
  const PRESS = tapCreate.t + 0.05; // the take's moment on screen when the whip lands
  // h3: no opening. The take starts at the sheet (or 0.35 s before her first word, if later).
  const START = label('Listening…') + 0.4; // h3: the sheet is fully open on frame 0
  const first = HOOK === 'h3' ? START : PRESS;
  const homeAt = label('3 entries logged · ₱570.00');
  const segs = [];
  {
    const offA = T0 + WHIP - first;
    const aEnd = homeAt + 2.5; // take time
    segs.push({ a: T0, b: aEnd + offA, off: offA });
    const b0 = tapFin.t - 0.15, b1 = swipes[0].t + 2.95;
    segs.push({ a: segs[0].b, b: segs[0].b + b1 - b0, off: segs[0].b - b0, punch: true });
    const c0 = swipes[1].t - 0.15, c1 = swipes[1].t + 2.95;
    segs.push({ a: segs[1].b, b: segs[1].b + c1 - c0, off: segs[1].b - c0, punch: true });
  }
  const [A, SB, SC] = segs;
  if (homeAt + 2.5 > tapFin.t - 0.3) throw new Error('Home scene would run into the Finance tap');
  if (swipes[0].t + 2.95 > swipes[1].t - 0.03) throw new Error('Top categories scene would run into the second swipe');
  if (swipes[1].t + 2.95 > takeLen - 0.03) throw new Error('Budgets scene would run past the take');
  tlOf = (take) => {
    for (const g of segs) if (take + g.off >= g.a - 1e-6 && take + g.off < g.b) return take + g.off;
    return null;
  };
  // h3's caption counts the seconds from her first word to the third amount.
  const N = Math.ceil(label('₱140') - ev.speechAt);
  if (HOOK === 'h3' && N > 5) throw new Error(`STOP: h3's N is ${N} (more than 5)`);
  const CAPS = [
    [HOOK === 'h3' ? `Log 3 gastos in ${N} seconds.` : 'Just say what you spent.', HOOK === 'h3' ? 0 : T0 + WHIP + 0.1, tlOf(tapLog.t), HOOK === 'h3' ? { instant: true } : undefined],
    ['Your ₱ for today, until payday.', tlOf(homeAt + 0.1), A.b],
    ['Saan napunta? Now you know.', SB.a + 0.1, SB.b],
    ["Know before it's gone.", SC.a + 0.1, SC.b],
  ];
  const SHOT = {
    wide: { S: 1440, ay: 0, py: 410, sc: 0 },
    sheet: { S: 2480, ay: 0.43, py: 440, sc: 0 },
    home: { S: 2000, ay: 0.115, py: 470, sc: 330 },
    cats: { S: 2150, ay: 0.5, py: 640, sc: 440 },
    budget: { S: 2150, ay: 0.5, py: 560, sc: 440 },
  };
  const moves = [
    [0, 'wide', 0],
    [label('Dialog') - 0.05, 'sheet', 0.65],
    [tapLog.t + 0.1, 'wide', 0.45],
    [homeAt + 0.05, 'home', 0.7],
    [tapFin.t - 0.2, 'wide', 0],
    [swipes[0].t + 0.55, 'cats', 0.6],
    [swipes[1].t, 'budget', 0.6],
  ];
  if (HOOK === 'h3') { moves.splice(0, 2, [0, 'sheet', 0]); } // fully on the sheet from the first frame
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
  // h3's timer pill: 0.0 at her first word, the take time of the third amount at the end.
  const timer = HOOK === 'h3' ? { from: ev.speechAt, to: label('₱140'), until: tlOf(tapLog.t) } : null;
  return {
    cardAt: SC.b, segs, JUMPS: [], CAPS, SHOT, moves, RINGS, timer, startTake: first,
    punch: true,
    sfx: (s, tl) => [
      // Say it: the sheet opens, a card pops in for each amount, Done, Log (the cards drop).
      ...s('swish', tl(label('Dialog')) - 0.05, -17, { duck: 4 }),
      ...s('pop-1', tl(label('₱180')), -15),
      ...s('pop-2', tl(label('₱250')), -23),
      ...s('pop-3', tl(label('₱140')), -20),
      ...s('tap', tl(tapDone.t), -21),
      ...s('whoosh-soft', tl(label('Note')) - 0.02, -26),
      ...s('click', tl(tapLog.t), -19),
      ...s('whoosh-soft', tl(tapLog.t + 0.1), -26),
      ...s('thud', tl(tapLog.t + 0.55), -22),
      ...s('slip-2', tl(tapLog.t + 0.55), -22),
      ...s('ratchet', tl(homeAt), -27),
      ...s('pop-1', tl(RINGS[0].a), -18),
      ...s('whoosh-long', SB.a - 0.15, -17, { duck: 2 }),
      ...s('tap', tl(tapFin.t), -13, { duck: 4 }),
      ...s('swipe', tl(swipes[0].t) + 0.05, -14, { duck: 6 }),
      ...s('pop-1', tl(RINGS[1].a), -16, { duck: 4 }),
      ...s('whoosh-long', SC.a - 0.15, -19),
      ...s('swish', tl(swipes[1].t) + 0.05, -14, { duck: 6 }),
      ...s('pop-1', tl(RINGS[2].a), -16, { duck: 4 }),
      // h3: the timer stops on the third amount.
      ...(timer ? s('pop-2', tl(timer.to), -16, { duck: 3 }) : []),
    ],
  };
}

function dayBody() {
  const [tapCreate, tapCheck, tapSave, tapDone, tapMia, tapMama, tapKids] = taps;
  const clocks = ev.taps.filter((t) => t.type === 'clock');
  const swipe = swipes[0];
  const PRESS = tapCreate.t + 0.05;
  const off = T0 + WHIP - PRESS;
  const segs = [{ a: T0, b: swipe.t + swipe.dur + 1.7 + off, off }];
  const g = segs[0];
  tlOf = (take) => (take + g.off >= g.a - 1e-6 && take + g.off < g.b ? take + g.off : null);
  const JUMPS = [clocks[0].t + off, clocks[1].t + off];
  const ROLL = 0.35;
  const MIN = (d, h, m) => d * 1440 + h * 60 + m;
  const clockMin = clocks.map((c) => MIN(c.d, c.h, c.m));
  const falls = tlOf(swipe.t);
  const textAt = tlOf(label('Text'));
  const CAPS = [
    [CAPTIONS.taglish, T0 + WHIP + 0.1, textAt + 0.25],
    [CAPTIONS.sorts, textAt + 0.25, tlOf(tapSave.t)],
    [CAPTIONS.peso, tlOf(label('List saved · ₱250.00 logged')) + 0.15, tlOf(tapDone.t)],
    [CAPTIONS.tidy, tlOf(tapDone.t), JUMPS[0] - ROLL],
    // The clock pill rolls from one time to the next as the screen jumps (minutes from the demo day's midnight).
    [null, JUMPS[0] - ROLL, JUMPS[1] - ROLL, { kind: 'clock', from: 760, to: clockMin[0], at: JUMPS[0], roll: ROLL }],
    [null, JUMPS[1] - ROLL, falls, { kind: 'clock', from: clockMin[0], to: clockMin[1], at: JUMPS[1], roll: ROLL, stay: true }],
    [CAPTIONS.falls, falls, g.b],
  ];
  const SHOT = {
    wide: { S: 1440, ay: 0, py: 410, sc: 0 },
    sheet: { S: 2480, ay: 0.43, py: 440, sc: 0 },
    home: { S: 2300, ay: 0.115, py: 440, sc: 330 },
    day: { S: 2300, ay: 0, py: 40, sc: 330 },
  };
  const moves = [
    [0, 'wide', 0],
    [label('Dialog') - 0.05, 'sheet', 0.65],
    [label('Save to') - 0.02, 'wide', 0.45],
    [label('List saved · ₱250.00 logged') + 0.05, 'home', 0.7],
    [clocks[0].t - 0.2, 'day', 0.45],
  ];
  const UPNEXT = { x0: 0.045, x1: 0.955, y0: 0.495, y1: 0.655 };
  const row = (tp) => ({ x0: 0.03, x1: 0.97, y0: tp.y - 0.031, y1: tp.y + 0.031 });
  // Each ring ends 0.2 s before the next time jump (the jump blur starts 0.2 s before it) (take time).
  const RINGS = [
    { a: tapDone.t + 0.1, r: UPNEXT },
    { a: tapMama.t + 0.1, r: row(tapMama) },
  ];
  for (const R of RINGS) {
    const nj = clocks.map((c) => c.t).filter((t) => t > R.a).sort((a, b) => a - b)[0];
    R.dur = nj == null ? RING_DUR : Math.min(RING_DUR, nj - R.a - 0.2);
    if (R.dur < 0.5) throw new Error('a ring would be too short before its jump');
    const t1 = tlOf(R.a + R.dur - 0.001);
    if (tlOf(R.a) == null || t1 == null || t1 >= g.b) throw new Error('a ring does not fit inside its scene');
  }
  return {
    cardAt: g.b, segs, JUMPS, ROLL, CAPS, SHOT, moves, RINGS, clockMin, startTake: PRESS,
    punch: false,
    sfx: (s, tl) => [
      ...s('tap', tl(PRESS), -15, { duck: 2 }), // B1: was -18
      ...s('swish', tl(label('Dialog')) - 0.05, -17, { duck: 4 }),
      ...s('pop-1', tl(label('TASK')), -15),
      ...s('pop-2', tl(label('Text')), -19),
      ...s('pop-3', tl(label('₱250')), -15, { duck: 2 }), // B1: was -18
      ...s('tap', tl(tapCheck.t), -16),
      ...s('click', tl(tapSave.t), -17),
      ...s('tap', tl(tapDone.t), -16),
      ...s('whoosh-soft', tl(label('List saved · ₱250.00 logged')), -18, { duck: 4 }), // B1: was -24 (round 2)
      ...JUMPS.flatMap((j) => s('whoosh-long', j, -20)),
      ...[tapMia, tapMama, tapKids].flatMap((tp) => [...s('click', tl(tp.t), -15), ...s('pop-2', tl(tp.t), -19)]),
      ...s('swish', tl(swipe.t) + 0.05, -14, { duck: 6 }),
      ...RINGS.flatMap((R) => s('pop-1', tl(R.a), -13, { duck: 6 })), // B1: was -16 duck 4
    ],
  };
}

function stillBody() {
  const def = BODY === 'notes' ? NOTES : TOUR;
  const bs0 = T0 + WHIP; // the first beat is in place when the hook has gone
  const DUR = def.dur;
  const RDUR = Math.min(1.6, DUR - 0.45);
  const cardAt = bs0 + def.beats.length * DUR;
  const BEATS = def.beats.map((b, i) => {
    // The ring's box: the element's tight box padded for the 12 px gap at its check frame (ring start + 0.5 s).
    const tChk = 0.35 + 0.5, S = b.S * (1 + 0.04 * (tChk / DUR));
    return { ...b, i, start: bs0 + i * DUR, src: `${SCREENS}/${b.screen}.png`, ring: ringFrac(b.tight, S, 0.5 / RDUR) };
  });
  const CAPS = BEATS.map((b) => [b.cap, b.start + 0.1, b.start + DUR]);
  return {
    cardAt, BEATS, DUR, RDUR, bs0, CAPS, RINGS: [], JUMPS: [],
    sfx: (s) => BEATS.flatMap((b) => [
      ...(b.i > 0 ? s('whoosh-soft', b.start - 0.05, BODY === 'notes' ? -18 : -21, BODY === 'notes' ? { duck: 2 } : {}) : []), // B1: notes only, was -21
      ...s('pop-1', b.start + 0.35, -16, { duck: 3 }),
    ]),
  };
}

// ---- The card's beats (from its first frame; the first at least 0.25 s in).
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

// ---- Hooks. Each: { caps: [{text, t0, t1?}], html, sfx(s) }. Captions are the standard .cap, inside the hook layer.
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
const LAND = [0.1, 0.36, 0.58, 0.77, 0.93, 1.07, 1.19, 1.3, 1.4, 1.49, 1.57, 1.64];
const POS = [[-120, 1640, -9], [130, 1585, 7], [-60, 1515, 4], [110, 1455, -11], [-140, 1395, 10], [60, 1340, -5],
  [-90, 1280, 13], [120, 1225, -8], [-30, 1170, 6], [140, 1115, -13], [-130, 1065, 9], [20, 1015, -4]];
const slipHtml = (cls) => SLIPS.map(([name, cat, amt, icon], i) =>
  `<div class="slip ${cls}" data-i="${i}"><span class="k"><span class="i">${icon}</span></span><span class="n"><b>${name}</b><small>${cat}</small></span><em>−₱${amt.toLocaleString('en-US')}</em></div>`).join('');

// The ground, shared by the page and the caption scrims: exactly compose_money.mjs's BG=grid.
const GROUND = '<div class="ground"><div class="mark">t.</div></div>';
const scrimHtml = (id) => `<div class="scrim" id="${id}">${GROUND}</div>`;
const phoneHtml = (id, cls, src) => `<div class="ph ${cls}" id="${id}"><img src="${abs(src)}"><div class="hl"></div></div>`;
const icon = (n) => `<span class="i">${n}</span>`;

const H2_CARDS = [
  ['sticky_note_2', 'Notes', 'for ideas'],
  ['checklist', 'To-do list', 'for errands'],
  ['table_chart', 'Gastos sheet', 'for every ₱'],
];
const perDay = (() => {
  const k = Object.keys(moneyEv.labels).find((l) => /^₱([\d,]+) a day/.test(l));
  if (!k) throw new Error('the money take has no "₱… a day" label');
  return k.match(/^₱([\d,]+) a day/)[1];
})();
if (HOOK === 'h4' && perDay !== '1,228') throw new Error(`STOP: h4's per-day figure is ${perDay}, not 1,228`);

const H5R = HOOK === 'h5' ? (() => {
  // The ring's check frame is the hook still at 2.2 s, with the ring at full opacity.
  const S = H5.S * (1 + 0.05 * (2.2 / 2.4));
  return ringFrac(H5.tight, S, (2.2 - H5.ringAt) / H5.ringDur);
})() : null;

const HOOKS = {
  h1: {
    caps: [],
    html: `<div class="lab">SPENT SINCE SAHOD</div>
 <div class="num"><span class="peso">₱</span><span id="count">0</span></div>
 <div class="ugc"><span>POV: petsa de peligro<br>saan napunta yung sahod ko</span></div>
 <div id="pile">${slipHtml('h')}</div>
 <div class="plus" id="hplus"><span class="i">add</span></div>
 <div id="press"></div>`,
    sfx: (s) => [
      ...s('paper-fall', 0.0, -22),
      ...s('receipt', 0.05, -21),
      ...LAND.flatMap((t, i) => s(`slip-${(i % 6) + 1}`, t - 0.01, -14 - (i % 3), { pan: Math.max(-0.5, Math.min(0.5, POS[i][0] / 300)), rate: +(0.95 + 0.1 * ((i * 37) % 10) / 10).toFixed(3) })),
      ...s('chips', LAND.at(-1) + 0.03, -18),
      ...s('whoosh-soft', 1.82, -22),
      ...s('tap', 2.12, -18),
    ],
  },
  h2: {
    caps: [{ text: '3 apps para sa notes, to-do at gastos?', t0: 0.1, t1: 1.5 }, { text: 'Isa lang.', t0: 1.5 }],
    html: `${H2_CARDS.map(([ic, title, line]) => `<div class="h2c"><span class="k">${icon(ic)}</span><span><b>${title}</b><small>${line}</small></span></div>`).join('')}
 <img id="h2icon" src="${abs('design/branding/icon-1024.png')}">`,
    sfx: (s) => [...s('slip-1', 0.0, -16), ...s('slip-3', 0.22, -16), ...s('slip-5', 0.44, -16), ...s('whoosh-soft', 1.45, -20), ...s('pop-1', 1.70, -16)],
  },
  h3: { caps: [], html: '', sfx: () => [] },
  h4: {
    caps: [],
    html: `<div class="lab4">SAFE TO SPEND TODAY</div>
 <div class="num4"><span class="peso">₱</span><span id="n4">0</span></div>
 <div class="line4" id="l4">a day, until sahod<span class="p">.</span></div>`,
    sfx: (s) => [...s('ratchet', 0.1, -20), ...s('pop-1', 1.0, -16)],
  },
  h5: {
    caps: [{ text: 'Taglish? Gets niya.', t0: 0.1 }],
    html: `${phoneHtml('hphone', 'hp', `${SCREENS}/${H5.screen}.png`)}${scrimHtml('hscrim')}`,
    sfx: (s) => [...s('swish', 0.0, -18), ...s('pop-1', 1.0, -16)],
  },
  h6: {
    caps: [{ text: 'Naka-airplane mode? Gumagana pa rin.', t0: 0.1 }],
    html: `<div id="tile"><span id="tcirc">${icon('flight')}</span><span class="tx"><b>Airplane mode</b><small id="tstate">Off</small></span></div>
 <div id="tpress"></div>
 <div id="vpill"><i></i>Your voice stays on your phone</div>`,
    sfx: (s) => [...s('click', 0.55, -15), ...s('pop-1', 1.2, -17)],
  },
};
const hook = HOOKS[HOOK];

// ---- Camera: the screen is S px tall on the canvas; its point at fraction ay of its height sits at canvas y py.
const SHOT = body.SHOT, moves = body.moves;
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
  if (DRAWN && t < T0 + WHIP) st.hook = { t, whip: t < T0 ? 0 : ease((t - T0) / WHIP) };
  if (isTake) {
    const g = body.segs.find((s) => t >= s.a && t < s.b);
    if (g) {
      const take = t - g.off;
      st.src = `${TAKE}/f${String(Math.min(Math.round(take * FPS), Math.round(takeLen * FPS) - 1)).padStart(5, '0')}.jpg`;
      const cam = camera(take);
      const punch = g.punch ? 1 + 0.05 * (1 - ease((t - g.a) / 0.3)) : 1;
      st.cam = { S: cam.S * punch, top: cam.top - (punch - 1) * 300, sc: cam.sc };
      // A time jump: the screen blurs through it and the camera breathes out.
      for (const j of body.JUMPS) {
        const d = Math.abs(t - j);
        if (d < 0.2) {
          const k = 1 - d / 0.2;
          st.blur = 9 * k * k;
          const br = 1 - 0.03 * k, cy = st.cam.top + 0.45 * st.cam.S;
          st.cam = { ...st.cam, S: st.cam.S * br, top: cy - (cy - st.cam.top) * br };
        }
      }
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
      for (const R of body.RINGS) {
        const k = (take - R.a) / (R.dur || RING_DUR), at = tlOf(R.a);
        if (k >= 0 && k < 1 && at != null && at >= g.a && at < g.b) st.hl = { ...R.r, k };
      }
      if (body.timer) {
        const T = body.timer, v = Math.min(take - T.from, T.to - T.from);
        st.timer = { v: Math.max(0, v), done: clamp((take - T.to) / 0.15), end: T.until };
      }
    }
  } else if (t >= T0 && t < cardAt) {
    const { BEATS, DUR, RDUR, bs0 } = body;
    const n = BEATS.length;
    const i = Math.max(0, Math.min(n - 1, Math.floor((t - bs0) / DUR + 1e-9)));
    const mk = (j, offY) => {
      const b = BEATS[j];
      const S = b.S * (1 + 0.04 * clamp((t - b.start) / DUR)), Wd = S * ASPECT;
      return { j, S, top: b.py - b.ay * S + offY, left: b.px - b.ax * Wd };
    };
    const cur = BEATS[i];
    let slide = 0;
    if (i === 0 && t < bs0) slide = H * (1 - ease((t - T0) / WHIP));
    else if (i > 0 && t < cur.start + 0.28) slide = H * (1 - outC((t - cur.start) / 0.28));
    const phones = [];
    if (i > 0 && t < cur.start + 0.28) phones.push(mk(i - 1, 0));
    const p = mk(i, slide);
    const k = (t - (cur.start + 0.35)) / RDUR;
    if (k >= 0 && k < 1) p.hl = { ...cur.ring, k };
    phones.push(p);
    st.phones = phones;
    st.sc = cur.sc;
  }
  if (t >= cardAt) st.e = t - cardAt;
  for (const [text, s, e, o] of body.CAPS) {
    if (!(t >= s && t < e)) continue;
    if (o && o.kind === 'clock') {
      const k = ease((t - (o.at - o.roll)) / o.roll), m = lerp(o.from, o.to, k);
      st.cap = { text: clockText(m), kind: 'clock', in: o.stay ? 9 : (t - s) / 0.12 };
    } else st.cap = { text, in: o && o.instant ? 9 : (t - s) / 0.12 };
  }
  return st;
}
const clockText = (m) => {
  const d = Math.floor(m / 1440), h = Math.floor(m / 60) % 24, mm = Math.floor(m % 60);
  return `${d ? 'Sat ' : ''}${h % 12 || 12}:${String(mm).padStart(2, '0')} ${h < 12 ? 'AM' : 'PM'}`;
};

// ---- The end card. checklist: as compose_money.mjs on the grid. sayit: adapted to the grid the same way.
let END_SRC = O.html.replace('ICON', abs('design/branding/icon-1024.png'));
// The brand writes the wordmark "typed." (lowercase, coral period).
const END_HTML = END_SRC.replace('T<span>y</span>ped', 'typed<span>.</span>');
if (OUTRO === 'checklist' && END_HTML === END_SRC) throw new Error('outros.mjs checklist wordmark markup changed');
let DRAW_SRC = O.draw.toString();
const swap = (pairs) => {
  for (const [a, b] of pairs) {
    if (DRAW_SRC.split(a).length !== 2) throw new Error(`outros.mjs ${OUTRO} draw code changed: ${a}`);
    DRAW_SRC = DRAW_SRC.replace(a, b);
  }
};
if (OUTRO === 'checklist') {
  // The draw code's white ring and white/mint dots would vanish on the grid.
  swap([
    ["'inset 0 0 0 11px #ffffff70'", "'inset 0 0 0 11px #1A242E33'"],
    ["j % 3 === 0 ? '#FF7A66' : j % 3 === 1 ? '#7DE3A1' : '#ffffff'", "j % 3 === 0 ? '#CC4D3C' : j % 3 === 1 ? '#3CA06B' : '#1A242E'"],
  ]);
} else {
  swap([
    // The wordmark is "typed." (no capital T, no coloured y): the line types "It’s typed." with a coral period only.
    ["const LINE2 = 'It’s Typed.';", "const LINE2 = 'It’s typed.';"],
    ["(i === 6 || i === 10 ? ' p' : '')", "(i === 10 ? ' p' : '')"],
    // The bar morphs into the caret in coral: the brand red on the grid.
    ["mix(31, 255) + ',' + mix(31, 122) + ',' + mix(41, 102)", "mix(31, 204) + ',' + mix(31, 77) + ',' + mix(41, 60)"],
  ]);
}

const PAPER = '0 26px 50px #1A242E33,0 0 0 2px #1A242E10';
const html = `<!DOCTYPE html><html><head><meta charset="utf-8">
<link href="https://fonts.googleapis.com/css2?family=Outfit:wght@400;600;700&family=Roboto:wght@400;700&family=TikTok+Sans:wght@600&family=JetBrains+Mono:wght@700&family=Material+Icons+Round&display=block" rel="stylesheet">
<style>
*{margin:0;box-sizing:border-box}
html,body{width:${W}px;height:${H}px;overflow:hidden;background:#4646B8;font-family:Outfit,Roboto,sans-serif}
.i{font-family:"Material Icons Round";font-weight:normal;font-style:normal;line-height:1;display:inline-block;white-space:nowrap;font-feature-settings:'liga'}
.ground{position:absolute;left:0;top:0;width:${W}px;height:${H}px;overflow:hidden;isolation:isolate}
#app{position:absolute;inset:0}
#phone,.ph{position:absolute;transform-origin:0 0;border-radius:64px;overflow:hidden;
  box-shadow:0 0 0 14px #0d0d16,0 0 0 16px #ffffff22,0 60px 120px rgba(10,10,40,.55)}
#phone{left:50%}
#phone img,.ph img{display:block;width:100%;height:100%}
#touch{position:absolute;border-radius:50%;pointer-events:none}
.hl{position:absolute;border-radius:28px;border:5px solid #FF7A66;box-shadow:0 0 0 0 #FF7A6688,0 0 40px #FF7A6655;display:none}
.scrim{position:absolute;left:0;right:0;top:0;height:470px;overflow:hidden}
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
/* The store screenshots' paper grid (docs/store-screenshots/build.py): cream #F3F1EC with a 56 px grid,
   charcoal ink, the #CC4D3C period, soft charcoal shadows. The ring stays coral: it sits on the dark screens. */
.bg-grid .ground{background-color:#F3F1EC;background-image:linear-gradient(#1A242E0f 1.5px,transparent 1.5px),linear-gradient(90deg,#1A242E0f 1.5px,transparent 1.5px);background-size:56px 56px}
.ground .mark{position:absolute;left:-140px;top:560px;font:700 1500px/1 "JetBrains Mono",monospace;color:#1A242E0a;letter-spacing:-.06em}
.bg-grid .cap{left:90px;text-align:center;text-wrap:balance;color:#1A242E}
.bg-grid .p{color:#CC4D3C}
.bg-grid #hook .lab{color:#6C7883}
.bg-grid #hook .num{color:#1A242E}
.bg-grid .slip{box-shadow:0 22px 44px #1A242E33,0 0 0 2px #1A242E10}
.bg-grid .plus{box-shadow:0 26px 50px #1A242E33}
.bg-grid #phone,.bg-grid .ph{box-shadow:0 0 0 14px #0d0d16,0 0 0 16px #1A242E14,0 60px 120px #1A242E59}
.bg-grid #end .it b{color:#1A242E}
.bg-grid #end .wm{color:#1A242E}
.bg-grid #end .wm span,.bg-grid #end .p{color:#CC4D3C}
.bg-grid #end .icon{box-shadow:0 26px 50px #1A242E33}
.bg-grid #end .cta{background:#fff;color:#1A242E;box-shadow:0 26px 50px #1A242E33,0 0 0 2px #1A242E10}
/* sayit on the grid: ground text charcoal, ground accents brand red, the dark bar keeps its app colours. */
.bg-grid #end .l1,.bg-grid #end .l2{color:#1A242E}
.bg-grid #end .caret{background:#CC4D3C}
.bg-grid #end .bar{box-shadow:${PAPER}}
/* h2: three apps */
.h2c{position:absolute;left:160px;top:0;width:760px;height:170px;display:flex;align-items:center;gap:30px;padding:0 44px 0 33px;background:#fff;border-radius:34px;box-shadow:${PAPER};transform-origin:50% 50%}
.h2c .k{width:104px;height:104px;border-radius:50%;background:#E8E6E1;display:grid;place-items:center;flex:none}
.h2c .k .i{font-size:58px;color:#1A242E}
.h2c b{display:block;font:600 54px/1.1 Outfit,Roboto,sans-serif;color:#1A242E;white-space:nowrap}
.h2c small{display:block;font:400 38px/1.2 Outfit,Roboto,sans-serif;color:#6C7883;white-space:nowrap}
#h2icon{position:absolute;left:420px;top:910px;width:240px;height:240px;border-radius:54px;box-shadow:0 26px 50px #1A242E33;display:none}
/* h4: the number */
.lab4{position:absolute;left:0;right:0;top:600px;text-align:center;font:700 38px/1 "JetBrains Mono",monospace;color:#6C7883;letter-spacing:.06em}
.num4{position:absolute;left:0;right:0;top:680px;text-align:center;font:700 230px/1 Outfit,Roboto,sans-serif;color:#1A242E;letter-spacing:-.03em}
.num4 .peso{font-family:Roboto,sans-serif;font-weight:700;font-size:150px;margin-right:6px}
.line4{position:absolute;left:0;right:0;top:960px;text-align:center;font:600 62px/1.1 Outfit,Roboto,sans-serif;color:#1A242E}
/* h6: offline */
#tile{position:absolute;left:220px;top:800px;width:640px;height:200px;border-radius:100px;display:flex;align-items:center;gap:28px;padding:0 30px;background:#fff;box-shadow:${PAPER}}
#tcirc{width:140px;height:140px;border-radius:50%;background:#E8E6E1;display:grid;place-items:center;flex:none}
#tcirc .i{font-size:70px;color:#1A242E}
#tile .tx b{display:block;font:600 58px/1.1 Outfit,Roboto,sans-serif;color:#1A242E;white-space:nowrap}
#tile .tx small{display:block;font:400 40px/1.2 Outfit,Roboto,sans-serif;color:#6C7883}
#tpress{position:absolute;left:260px;top:840px;width:120px;height:120px;border-radius:50%;background:#1A242E33;display:none}
#vpill{position:absolute;left:540px;top:1140px;display:flex;align-items:center;gap:20px;padding:30px 40px;border-radius:999px;background:#fff;box-shadow:${PAPER};
  font:600 46px/1 Outfit,Roboto,sans-serif;color:#1A242E;white-space:nowrap;transform:translate(-50%,-50%) scale(0);display:none}
#vpill i{width:22px;height:22px;border-radius:50%;background:#3CA06B;display:block;flex:none}
/* h3: the timer pill */
#timer{position:absolute;left:540px;top:290px;transform:translateX(-50%);padding:14px 34px;border-radius:999px;background:#fff;color:#1A242E;box-shadow:${PAPER};
  font:700 52px/1.2 "JetBrains Mono",monospace;white-space:nowrap;display:none}
.cap.clock{left:70px;width:auto;text-align:left}
.cap.clock span.t{display:inline-flex;align-items:center;gap:22px;background:#fff;color:#1A242E;border-radius:999px;padding:20px 40px 22px 30px;
  font:700 76px/1 "JetBrains Mono",monospace;letter-spacing:-.04em;box-shadow:${PAPER}}
.cap.clock svg{flex:none}
</style></head><body class="bg-grid">
${GROUND}
<div id="app">
 ${body.BEATS ? body.BEATS.map((b) => phoneHtml('ph' + b.i, 'sp', b.src)).join('\n ') : ''}
 <div id="phone"><img id="screen"><div class="hl" id="hl"></div><div id="touch"></div></div>
 ${scrimHtml('scrim')}
</div>
<div id="hook">
 ${hook.html}
 ${hook.caps.map((c, i) => `<div class="cap" id="hc${i}" style="display:none"></div>`).join('\n ')}
</div>
<div id="end">${END_HTML}</div>
<div id="timer"></div>
<div id="cap" class="cap"></div>
<script>
const $ = (id) => document.getElementById(id);
const D = ${JSON.stringify({ LAND, POS, AMT: SLIPS.map((s) => s[2]), CB, view, asp: ASPECT, hook: HOOK, hcaps: hook.caps, perDay, h5: { ...H5, ring: H5R } })};
const ease = (x) => (x <= 0 ? 0 : x >= 1 ? 1 : 1 - (1 - x) ** 3);
const easeIn = (x) => (x <= 0 ? 0 : x >= 1 ? 1 : x * x * x);
const back = (x) => { if (x >= 1) return 1; if (x <= 0) return 0; const c = 1.7; return 1 + (c + 1) * (x - 1) ** 3 + c * (x - 1) ** 2; };
const clamp = (x) => Math.max(0, Math.min(1, x));
const OB = ${JSON.stringify({ beats: CB })};
${OUTRO_HELPERS.map((f) => f.toString()).join(String.fromCharCode(10))}
const OUTRO_DRAW = function ${DRAW_SRC};
const lerp = (a, b, k) => a + (b - a) * k;
function scrim(el, sc, op) {
  const f = 1 - 0.72 * sc / 440;
  const m = 'linear-gradient(#000 ' + sc + 'px,rgba(0,0,0,.93) ' + (sc + 211 * f) + 'px,transparent ' + (sc + 470 * f) + 'px)';
  Object.assign(el.style, { opacity: op, height: (sc + 470 * f) + 'px', webkitMaskImage: m, maskImage: m });
}
// The coral ring: pops in, pulses, fades within its run (hold: stays at full opacity).
function drawHl(hl, r, Wd, S) {
  const k = r.k, a = r.hold ? Math.min(1, k / 0.12) : Math.min(1, k / 0.12, (1 - k) / 0.2), pulse = 1 + 0.03 * Math.sin(k * Math.PI * 3);
  Object.assign(hl.style, { display: 'block', left: r.x0 * Wd + 'px', top: r.y0 * S + 'px', width: (r.x1 - r.x0) * Wd + 'px',
    height: (r.y1 - r.y0) * S + 'px', opacity: a, transform: 'scale(' + (pulse + 0.08 * (1 - ease(k / 0.2))) + ')' });
}
const capHtml = (text) => text.replace(/₱/g, '<span style="font-family:Roboto">₱</span>').replace(/([.?!])$/, '<span class="p">$1</span>');
async function load(img, src) {
  if (!src || img.dataset.src === src) return;
  img.dataset.src = src; img.src = src; await img.decode();
}
const mixc = (a, b, k) => 'rgba(' + a.map((v, i) => Math.round(lerp(v, b[i], k))).join(',') + ')';
function hookH1(t) {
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
function hookH2(t) {
  const L = [0, 0.22, 0.44], CY = [820, 1030, 1240], R = [-6, 4, -3];
  const out = easeIn((t - 1.45) / 0.4);
  document.querySelectorAll('.h2c').forEach((el, i) => {
    const f = (t - L[i]) / 0.22;
    if (f < 0 || out >= 1) { el.style.display = 'none'; return; }
    el.style.display = '';
    const k = ease(f), after = t - L[i] - 0.22, sq = after > 0 ? 1 + 0.04 * Math.max(0, 1 - after / 0.12) : 1;
    const cy = CY[i] + (1030 - CY[i]) * out, sc = (1 + 0.15 * (1 - k)) * (1 - 0.75 * out);
    el.style.top = (cy - 85 - 120 * (1 - k)) + 'px';
    el.style.opacity = k * (1 - out);
    el.style.transform = 'rotate(' + R[i] + 'deg) scale(' + (sc * sq) + ',' + (sc * (2 - sq)) + ')';
  });
  const ic = $('h2icon'), k = back(clamp((t - 1.7) / 0.42));
  ic.style.display = t >= 1.7 ? 'block' : 'none';
  ic.style.transform = 'scale(' + k + ')';
}
function hookH4(t) {
  const k = ease(clamp((t - 0.1) / 0.9));
  $('n4').textContent = Math.round(1228 * k).toLocaleString('en-US');
  const lk = ease(clamp((t - 0.95) / 0.3));
  $('l4').style.opacity = lk; $('l4').style.transform = 'translateY(' + (30 * (1 - lk)) + 'px)';
}
function hookH5(t) {
  const h = D.h5, S = h.S * (1 + 0.05 * clamp(t / 2.4)), Wd = S * D.asp;
  Object.assign($('hphone').style, { width: Wd + 'px', height: S + 'px', left: (540 - Wd / 2) + 'px', top: (h.py - h.ay * S) + 'px', borderRadius: (64 * S / 1440) + 'px' });
  scrim($('hscrim'), h.sc, 1);
  const hl = $('hphone').querySelector('.hl'), k = (t - h.ringAt) / h.ringDur;
  if (k >= 0) drawHl(hl, { ...h.ring, k: Math.min(1, k), hold: true }, Wd, S); else hl.style.display = 'none';
}
function hookH6(t) {
  const on = ease(clamp((t - 0.55) / 0.2));
  const tile = $('tile'), circ = $('tcirc');
  tile.style.background = mixc([255, 255, 255, 1], [26, 36, 46, 1], on);
  circ.style.background = mixc([232, 230, 225, 1], [204, 77, 60, 1], on);
  circ.firstChild.style.color = mixc([26, 36, 46, 1], [255, 255, 255, 1], on);
  tile.querySelector('b').style.color = mixc([26, 36, 46, 1], [255, 255, 255, 1], on);
  const sm = $('tstate');
  sm.textContent = on < 0.5 ? 'Off' : 'On';
  sm.style.color = mixc([108, 120, 131, 1], [255, 255, 255, 0.7], on);
  const pr = $('tpress'), p = t - 0.45;
  if (p >= 0 && t < 0.75) {
    pr.style.display = 'block';
    pr.style.transform = 'scale(' + (0.85 + 0.15 * ease(p / 0.12)) + ')';
    pr.style.opacity = t > 0.65 ? 1 - (t - 0.65) / 0.1 : 1;
  } else pr.style.display = 'none';
  const vp = $('vpill'), k = back(clamp((t - 1.2) / 0.42));
  vp.style.display = t >= 1.2 ? 'flex' : 'none';
  vp.style.transform = 'translate(-50%,-50%) scale(' + k + ')';
}
const HK = { h1: hookH1, h2: hookH2, h3: () => {}, h4: hookH4, h5: hookH5, h6: hookH6 };
window.render = async (st) => {
  const show = (id, on) => { $(id).style.display = on ? '' : 'none'; };
  show('hook', !!st.hook); show('app', !!(st.src || st.phones)); show('end', st.e != null);
  if (st.hook) {
    $('hook').style.transform = 'translateY(' + (-${H} * st.hook.whip) + 'px)';
    HK[D.hook](st.hook.t);
    D.hcaps.forEach((c, i) => {
      const el = $('hc' + i), t = st.hook.t;
      if (t < c.t0) { el.style.display = 'none'; return; }
      const k = ease((t - c.t0) / 0.12), o = k * (c.t1 == null ? 1 : 1 - clamp((t - c.t1) / 0.12));
      if (o <= 0) { el.style.display = 'none'; return; }
      el.innerHTML = capHtml(c.text);
      Object.assign(el.style, { display: '', opacity: o, transform: 'translateY(' + (16 * (1 - k)) + 'px)' });
    });
  }
  show('phone', !!st.src);
  document.querySelectorAll('.ph.sp').forEach((el) => { el.style.display = 'none'; });
  if (st.src) {
    await load($('screen'), st.src);
    $('screen').style.filter = st.blur ? 'blur(' + st.blur.toFixed(2) + 'px)' : '';
    const S = st.cam.S, Wd = S * D.view.width / D.view.height, top = st.cam.top + st.slide;
    Object.assign($('phone').style, { width: Wd + 'px', height: S + 'px', top: top + 'px', marginLeft: (-Wd / 2) + 'px', borderRadius: (64 * S / 1440) + 'px' });
    scrim($('scrim'), st.cam.sc, Math.min(1, Math.max(0, (S - 1440) / 500)));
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
    if (st.hl) drawHl(hl, st.hl, Wd, S); else hl.style.display = 'none';
  }
  if (st.phones) {
    st.phones.forEach((p, z) => {
      const el = $('ph' + p.j), Wd = p.S * D.asp;
      Object.assign(el.style, { display: '', width: Wd + 'px', height: p.S + 'px', left: p.left + 'px', top: p.top + 'px', borderRadius: (64 * p.S / 1440) + 'px', zIndex: z });
      const hl = el.querySelector('.hl');
      if (p.hl) drawHl(hl, p.hl, Wd, p.S); else hl.style.display = 'none';
    });
    scrim($('scrim'), st.sc, 1);
  }
  const tm = $('timer');
  if (st.timer) {
    tm.style.display = 'block';
    tm.textContent = st.timer.v.toFixed(1) + ' s';
    const k = st.timer.done;
    tm.style.background = mixc([255, 255, 255, 1], [60, 160, 107, 1], k);
    tm.style.color = mixc([26, 36, 46, 1], [255, 255, 255, 1], k);
  } else tm.style.display = 'none';
  if (st.e != null) OUTRO_DRAW(st.e, OB);
  const cap = $('cap');
  if (st.cap) {
    const k = ease(Math.min(st.cap.in, 1));
    if (st.cap.kind === 'clock') {
      const ff = '<svg width="58" height="40" viewBox="0 0 29 20"><path d="M1 1l12 9-12 9zM15 1l12 9-12 9z" fill="#CC4D3C"/></svg>';
      cap.className = 'cap clock';
      cap.innerHTML = '<span class="t">' + ff + st.cap.text + '</span>';
    } else { cap.className = 'cap'; cap.innerHTML = capHtml(st.cap.text); }
    cap.style.opacity = k; cap.style.transform = 'translateY(' + (16 * (1 - k)) + 'px)'; cap.style.display = '';
    if (st.timer) tm.style.opacity = 1;
  } else cap.style.display = 'none';
  if (st.timer) tm.style.opacity = st.cap ? Math.min(1, ease(st.cap.in), clamp((st.timer.end - st.t) / 0.15)) : 0;
};
</script></body></html>`;

const NAME = `${HOOK}-${BODY}-${OUTRO}`;
const out = `${B}/reel-${NAME}`;
fs.rmSync(out, { recursive: true, force: true });
fs.mkdirSync(`${out}/frames`, { recursive: true });
fs.writeFileSync(`${out}/page.html`, html);

const ONLY = process.env.ONLY ? process.env.ONLY.split(',').map(Number) : null; // seconds to render as stills, for checks
const r2 = (x) => +x.toFixed(2);
console.log('check times ' + JSON.stringify({
  hook: DRAWN ? [0.4, 1.2, 2.2] : [],
  rings: body.BEATS
    ? body.BEATS.map((b) => r2(b.start + 0.35 + 0.5))
    : body.RINGS.map((R) => r2(tlOf(R.a) + 0.5)),
  beats: body.BEATS ? body.BEATS.map((b) => r2(b.start + 0.5)) : [],
  card: [r2(cardAt + CB[1] + 0.1), r2(cardAt + CB[3] + 0.6), r2(total - 0.1)],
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

// ---- The sound, on the same timeline. Recorded effects only; a cue before the first frame is dropped.
const s = (name, at, db, extra = {}) => (at == null || at < 0 ? [] : [{ type: 'sample', name, at: +at.toFixed(4), db, ...extra }]);
const tl = (take) => (isTake ? tlOf(take) : null);
const sayitSfx = () => [
  // "Say" lands, the tap on the check, "typed." lands (a click and a pop, a little higher each time, as the checklist ticks).
  ...[0, 1, 2].flatMap((i) => {
    const at = cardAt + [CB[0] + 0.02, CB[1] - 0.02, CB[2]][i];
    return [...s('click', at, [-14, -12, -17][i], i < 2 ? { duck: [2, 4][i] } : {}), ...s('pop-2', at, [-18, -15, -21][i], { rate: [1, 1.06, 1.12][i], ...(i < 2 ? { duck: [2, 4][i] } : {}) })];
  }),
  // The lockup (the icon springs in on the fourth beat), then Link in bio.
  ...s('whoosh-soft', cardAt + CB[3] - 0.3, -19, { duck: 2 }),
  ...s('swoosh-in', cardAt + CB[3] + 0.06 - 0.137, -19, { duck: 3 }),
  ...s('boom', cardAt + CB[3] + 0.06, -17),
  ...s('place', cardAt + CB[3] + 0.06, -20),
  ...s('pop-1', cardAt + CB[3] + 0.35, -16),
];
const checklistSfx = () => [
  ...[0, 1, 2].flatMap((i) => [...s('click', cardAt + CB[i] + 0.02, [-14, -12, -17][i], i < 2 ? { duck: [2, 4][i] } : {}), ...s('pop-2', cardAt + CB[i] + 0.02, [-18, -15, -21][i], { rate: [1, 1.06, 1.12][i], ...(i < 2 ? { duck: [2, 4][i] } : {}) })]),
  ...s('whoosh-soft', cardAt + CB[3] - 0.3, -19, { duck: 2 }),
  ...s('swoosh-in', cardAt + CB[3] + 0.12 - 0.137, -19, { duck: 3 }),
  ...s('boom', cardAt + CB[3] + 0.12, -17),
  ...s('place', cardAt + CB[3] + 0.12, -20),
  ...s('pop-1', cardAt + CB[3] + 0.45, -16),
];
const sfx = [
  ...hook.sfx(s),
  ...(DRAWN ? s('whoosh-long', T0 - 0.12, -20) : []),
  ...body.sfx(s, tl),
  ...(BODY === 'day' ? s('whoosh-long', cardAt - 0.2, -19, { duck: 2 }) : s('whoosh-long', cardAt - 0.2, -22)), // B1: day was -22
  ...(OUTRO === 'sayit' ? sayitSfx() : checklistSfx()),
];
const timeline = {
  total, T0, fps: FPS,
  hook: null,
  mama: null,
  // pre: the track runs muffled under a drawn hook and opens on the whip; h3 has no opening, so no pre.
  music: { file: `docs/launch-video/audio/${beats.file}`, from: beats.beat, at: T0, ...(DRAWN ? { pre: T0, preDb: 4 } : {}), lvl: -21, spliceAt, tailStart: beats.tail_beat, end: beats.end },
  voice: null, // no voice in any reel
  f3: null,
  sfx,
};
fs.writeFileSync(`${out}/timeline.json`, JSON.stringify(timeline, null, 1));
const mix = spawnSync('python', ['-E', 'tool/launch_video/mix.py', `${out}/timeline.json`, `${out}/mix.wav`], { stdio: 'inherit' });
if (mix.status !== 0) process.exit(1);

const dest = `${OUT_ROOT}/reels/typed-reel-${NAME}-novoice.mp4`;
fs.mkdirSync(path.dirname(dest), { recursive: true });
const enc = spawnSync('ffmpeg', ['-hide_banner', '-loglevel', 'error', '-y', '-framerate', String(FPS), '-i', `${out}/frames/%05d.jpg`, '-i', `${out}/mix.wav`,
  '-c:v', 'libx264', '-preset', 'slow', '-crf', '17', '-pix_fmt', 'yuv420p', '-r', String(FPS),
  '-c:a', 'aac', '-b:a', '192k', '-shortest', '-movflags', '+faststart', dest], { stdio: 'inherit' });
if (enc.status !== 0) process.exit(1);
console.log(`\n${dest} (${total.toFixed(2)} s; card ${cardAt.toFixed(2)}; ${beats.bpm} bpm)`);
