// Loop L4 "type anything" (RUNBOOK-type.md, T2): three typed lines from the real app; the last one's words lift off as chips
// and snap onto the preview. Borrows from loops.mjs (logo, #intro, chips, springs) and talk_app.mjs (a take playing, chips over words).
//
//   node tool/launch_video/loop_type.mjs                all frames -> build/launch_video/loops/L4/frames, then a silent video.mp4
//   ONLY=0,1.5,3 node tool/launch_video/loop_type.mjs   those seconds only -> build/launch_video/loops/L4/stills + sheet.jpg
//
// Also writes L4/events.json and L4/chips.jsonl (every frame, boxes after the camera transform).

import { spawnSync } from 'child_process';
import fs from 'fs';
import { chromium, FPS, W, H, abs, clamp, uu, easeOut, easeIO, FR, K, PH_T, boxToCanvas, SPRING, stepSpring, logoCurves, boxOf, excess, CSS_PHONE, SCRIPT_COLOURS, scriptLogo, CSS_PAGE, SCRIPT_CHIPS, SCRIPT_CHIP_DRAW, encodeFrames } from './loop_common.mjs';

const L = 'L4';
const B = 'build/launch_video';
const LB = `${B}/loops`;
const OUT = `${LB}/${L}`;
const BEATS = JSON.parse(fs.readFileSync(`${B}/beats.json`, 'utf8'));
const P = BEATS['checked-off'].period;
const LEN = P * 16, N = Math.round(LEN * FPS), LOOPF = N / FPS;
const FLOAT_P = LOOPF / 3;
const beatF = (b) => Math.round(b * P * FPS);

// ---- the takes (T1). Each cut puts the take's first character on the beat; the take then plays at 1:1.
const TAKES = [1, 2, 3].map((i) => ({ dir: `${LB}/take-type-${i}`, j: JSON.parse(fs.readFileSync(`${LB}/take-type-${i}/take.json`, 'utf8')) }));
const START = [beatF(2), beatF(4), beatF(7)];                                 // film frame of each take's first character
const LASTF = [TAKES[0].j.frames - 1, TAKES[1].j.frames - 1, 152];            // take 3: the save starts at 153
const RATE = [1, 1, 1.25];
const settleAfter = (i) => Math.ceil((TAKES[i].j.marks.settled - TAKES[i].j.marks.first_char) / RATE[i]);   // film frames from first letter to settled
const takeAt = (f) => {
  const i = f >= START[2] ? 2 : f >= START[1] ? 1 : 0;
  const { first_char: first, settled } = TAKES[i].j.marks, d = f - START[i];
  // R2.1: up to its settled frame the take plays at RATE (nearest take frame); from there on at 1x
  const n = d < settleAfter(i) ? first + Math.min(settled - first, Math.round(d * RATE[i])) : settled + d - settleAfter(i);
  return { i, n: Math.max(0, Math.min(LASTF[i], n)) };
};
const takeFrame = (dir, n) => abs(`${dir}/f${String(n).padStart(5, '0')}.jpg`);
const settledAt = (i) => (START[i] + settleAfter(i)) / FPS;
const KIND = { money: '#3CA06B', task: '#7C7CE8', date: '#181B1E', neutral: '#E8EAEC' };
const CSS = 3;
const cssBox = ([x, y, w, h]) => boxToCanvas([x * CSS, y * CSS, w * CSS, h * CSS]);

// ---- camera: one fixed focus for all three takes (R1.1). At full push, css x 206 (the sheet's middle) sits at canvas x 540 and
// the phone's outer bottom edge sits at canvas y 1400: F + CAM * (Q - F) = target. The edge is the frame png's last opaque row, 1904 of 1909.
const CAM = 2.0, FX_AT = 546;                         // 6 px right of centre: else the chips' padding lands 5 px left of the safe area
const Q = { cx: cssBox([206, 0, 0, 0]).cx, cy: PH_T + K * (FR.t + (FR.h * 1904) / 1909) };
const F = { x: (CAM * Q.cx - FX_AT) / (CAM - 1), y: (CAM * Q.cy - 1400) / (CAM - 1) };

// ---- chips: from the typed word's ink box, float above the sheet (canvas spots, FLOAT_S = on-canvas scale), snap to the preview's ink
const INK = TAKES[2].j.ink;
const FLOAT_S = 1.45;
const stageOf = ([x, y]) => [F.x + (x - F.x) / CAM, F.y + (y - F.y) / CAM];
const CHIPS = [
  { text: '\u20b1250', kind: 'money', word: '250', target: '\u20b1250', spot: [270, 732], rot: -4, snapB: 11 },
  { text: 'Call mama', kind: 'task', word: 'call mama', target: 'Call mama', spot: [540, 560], rot: 3, snapB: 10.5 },
  { text: 'tomorrow', kind: 'date', word: 'tomorrow', target: 'Sat, Dec 12', spot: [805, 732], rot: -3, snapB: 10.75 },
].map((c) => ({ ...c, at: stageOf(c.spot), from: cssBox(INK[c.word]), to: cssBox(INK[c.target]) }));
const NC = CHIPS.length;
const HOLD = 3;                                      // frames a chip rests on its word before it lifts

// ---- result badges (R1.1): takes 1 and 2. Out of the selected choice pill (css box from loop.json) when the preview settles; gone at the cut.
const BADGE_S = 1.8;
const BADGES = [
  { text: 'Money', kind: 'money', take: 0, rot: -4, pill: cssBox([76.5, 798, 71.3, 37]) },
  { text: 'Task', kind: 'task', take: 1, rot: 4, pill: cssBox([16, 798, 56.5, 37]) },
  // R2.1: the third line's payoff, after the last chip has gone; it leaves with the phone (no cut)
  { text: 'Task and money', html: `<span style="color:${KIND.task}">Task</span> and <span style="color:${KIND.money}">money</span>`,
    kind: 'neutral', take: 2, atB: 12, rot: -3, pill: cssBox([16, 779, 132.4, 37]) },
].map((b) => ({ ...b, at: stageOf([540, 700]) }));

// ---- the page
const html = `<!DOCTYPE html><html><head><meta charset="utf-8">
<link href="https://fonts.googleapis.com/css2?family=DM+Sans:opsz,wght@9..40,400;9..40,600&family=Outfit:wght@600&family=Roboto:wght@400;700&family=Material+Icons+Round&display=block" rel="stylesheet">
<style>
${CSS_PAGE}
${CSS_PHONE}
</style></head><body>
<div id="intro"><div id="stage"><div id="pw"><div class="phone"><div class="scr">
<div class="lay"><img></div>
<div class="sb" id="sb"><span>12:40</span><span class="r"><span class="i">signal_cellular_alt</span><span class="i">battery_full</span></span></div>
</div></div></div><div id="chips"></div></div></div>
<div id="logo">typed<span>.</span></div>
<script>
const $ = (id) => document.getElementById(id);
const peso = (t) => t.replace(/₱/g, '<span style="font-family:Roboto">₱</span>');
${SCRIPT_COLOURS}
${SCRIPT_CHIPS}
${scriptLogo()}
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
${SCRIPT_CHIP_DRAW}
};
</script></body></html>`;

// ---- simulation (Node; the page only draws)
SPRING.land = { z: 1, k: 380 };                       // land: the chips' snap, no overshoot
// how far a chip is from its target, canvas px: its centre, and its text's worst edge (adds the size and tilt still to go)
function offBy(S, to, wi) {
  const centre = Math.hypot(S.x.p - to.x, S.y.p - to.y) * CAM;
  return { centre, edge: centre + (wi / 2) * CAM * (Math.abs(S.s.p - to.s) + to.s * Math.abs(S.r.p * Math.PI / 180)) };
}
function simulate(w) {
  const fl = (i, t) => 6 * Math.sin((2 * Math.PI * t) / FLOAT_P + i);
  const out = [], lifts = [], snaps = [], badges = [];
  CHIPS.forEach((c, i) => {
    const wi = w[i] - 56;                              // the chip's text width
    const to = { x: c.to.cx, y: c.to.cy, r: 0, s: c.to.w / wi };
    const spawnF = Math.ceil((settledAt(2) + i * 0.1) * FPS - 1e-9), snapF = Math.ceil(c.snapB * P * FPS - 1e-9);
    const S = { x: { p: c.from.cx, v: 0 }, y: { p: c.from.cy, v: 0 }, r: { p: 0, v: 0 }, s: { p: c.from.w / wi, v: 0 } };
    let arrF = null, floatF = null;                      // floatF: first frame of the final run within 10 px of the float spot
    const after = { centre: 0, edge: 0 };
    out.push([]);
    for (let f = 0; f < N; f++) {
      const t = f / FPS;
      let o = 1;
      if (f < spawnF) o = 0;
      else if (f < spawnF + HOLD) {}                  // sits on its typed word first, so the lift starts visibly there
      else if (f < snapF) {
        stepSpring(S, 'x', c.at[0], SPRING.snap); stepSpring(S, 'y', c.at[1] + fl(i + 1, t), SPRING.snap);
        stepSpring(S, 'r', c.rot, SPRING.snap); stepSpring(S, 's', FLOAT_S / CAM, SPRING.snap);
        if (Math.hypot(S.x.p - c.at[0], S.y.p - c.at[1] - fl(i + 1, t)) * CAM <= 10) floatF ??= f; else floatF = null;
      } else {
        for (const k of ['x', 'y', 'r', 's']) stepSpring(S, k, to[k], SPRING.land);
        const off = offBy(S, to, wi);
        if (arrF == null && off.edge <= 3) arrF = f;
        if (arrF != null) { after.centre = Math.max(after.centre, off.centre); after.edge = Math.max(after.edge, off.edge); }
        o = arrF == null ? 1 : 1 - easeOut((t - arrF / FPS) / 0.08);
      }
      out[i].push({ x: S.x.p, y: S.y.p, r: S.r.p, s: S.s.p, o: clamp(o) });
    }
    if (arrF == null) throw new Error(`chip ${i + 1} never lands`);
    lifts.push({ chip: i + 1, text: c.text, word: c.word, t: +(spawnF / FPS).toFixed(4) });
    snaps.push({ chip: i + 1, text: c.text, target: c.target, start: +(snapF / FPS).toFixed(4), land: +(arrF / FPS).toFixed(4),
      atFloatSpot: floatF == null ? null : +(floatF / FPS).toFixed(4), floatLead: floatF == null ? null : +((snapF - floatF) / FPS).toFixed(4),
      maxAfterLandPx: { centre: +after.centre.toFixed(2), textEdge: +after.edge.toFixed(2) }, gone: +(Math.ceil((arrF / FPS + 0.08) * FPS - 1e-9) / FPS).toFixed(4) });
  });
  BADGES.forEach((b, j) => {                           // w holds the chips' widths first, then the badges'
    const startF = b.atB ? beatF(b.atB) : Math.round(settledAt(b.take) * FPS), cutF = START[b.take + 1] ?? N;
    const S = { x: { p: b.pill.cx, v: 0 }, y: { p: b.pill.cy, v: 0 }, r: { p: 0, v: 0 }, s: { p: b.atB ? b.pill.w / w[NC + j] : b.pill.h / 76, v: 0 } };   // the long third badge starts as wide as its pill, to stay on screen
    out.push([]);
    for (let f = 0; f < N; f++) {
      const on = f >= startF && f < cutF;
      if (f > startF && on) {
        stepSpring(S, 'x', b.at[0], SPRING.snap); stepSpring(S, 'y', b.at[1], SPRING.snap);
        stepSpring(S, 'r', b.rot, SPRING.snap); stepSpring(S, 's', BADGE_S / CAM, SPRING.snap);
      }
      out[NC + j].push({ x: S.x.p, y: S.y.p, r: S.r.p, s: S.s.p, o: on ? easeOut(clamp((f - startF) / FPS / 0.12)) : 0 });
    }
    badges.push({ text: b.text, at: +(startF / FPS).toFixed(4) });
  });
  return { traj: out, lifts, snaps, badges };
}

// ---- camera
const camS = (t) => {
  if (t <= 13.3 * P) return 1 + (CAM - 1) * easeIO(uu(t, 1.2 * P, 1.2 * P));
  return CAM + (1 - CAM) * easeIO(uu(t, 13.3 * P, 0.9 * P));
};
const { introAt, logoAt, assertLogoOnly } = logoCurves(P, N, 13.5);

// ---- run
fs.mkdirSync(OUT, { recursive: true });
const ONLY = process.env.ONLY ? process.env.ONLY.split(',').map(Number) : null;
const browser = await chromium.launch({ args: ['--allow-file-access-from-files'] });
const page = await browser.newPage({ viewport: { width: W, height: H } });
fs.writeFileSync(`${OUT}/page.html`, html);
await page.goto(abs(`${OUT}/page.html`), { waitUntil: 'networkidle' });
await page.evaluate(() => document.fonts.ready);
const ITEMS = [...CHIPS, ...BADGES];
const initArgs = [ITEMS.map(({ text, html, kind }) => ({ text: html ?? text, kind })), KIND];
await page.evaluate(([c, k]) => window.init(c, k), initArgs);
await page.evaluate(() => document.fonts.ready);   // the Roboto peso glyph loads only once a chip uses it
await page.waitForTimeout(500);
await page.evaluate(() => window.initLogo());
await page.evaluate(() => document.fonts.ready);
const sizes = await page.evaluate(([c, k]) => window.init(c, k), initArgs);
const wh = sizes.map((s) => s[0]), hh = sizes.map((s) => s[1]);
const { traj, lifts, snaps, badges } = simulate(wh);

const stateAt = (f) => {
  const { i, n } = takeAt(f);
  return {
    cam: { s: camS(f / FPS), fx: F.x, fy: F.y }, logo: logoAt[f], intro: introAt(f / FPS),
    src: takeFrame(TAKES[i].dir, n),
    chips: ITEMS.map((_, j) => ({ ...traj[j][f], w: wh[j], h: hh[j] })),
  };
};
const boxAt = (i, f) => boxOf(traj[i][f], wh[i], hh[i], camS(f / FPS), F, introAt(f / FPS).s);

// ---- asserts and reports
const r4 = (v) => +v.toFixed(4);
const LOGO = { outStart: r4(0.5 * P), outEnd: r4(1.0 * P), phoneIn: [r4(0.7 * P), r4(1.5 * P)], phoneOut: [r4(13.5 * P), r4(14.2 * P)], inStart: r4(13.85 * P) };
if (N !== 274) throw new Error('expected 274 frames, got ' + N);
assertLogoOnly();   // frames 0 and 273 show only the logo
let maxEx = 0, floatGap = 1e9;
const boxLines = [];
for (let f = 0; f < N; f++) {
  const bx = ITEMS.map((_, i) => boxAt(i, f)), r1 = bx.map((b) => b.map((v) => +v.toFixed(1)));
  boxLines.push(JSON.stringify({ f, boxes: r1.slice(0, NC), badges: r1.slice(NC) }));
  bx.forEach((b, i) => { if (traj[i][f].o > 0.01) maxEx = Math.max(maxEx, excess(b)); });
  // floating = all three up and settled, before the first snap
  if (f / FPS >= lifts[2].t + 0.3 && f / FPS < Math.min(...snaps.map((x) => x.start))) for (let i = 0; i < NC; i++) for (let j = i + 1; j < NC; j++) {
    const a = bx[i], b = bx[j];
    floatGap = Math.min(floatGap, Math.max(b[0] - a[0] - a[2], a[0] - b[0] - b[2], b[1] - a[1] - a[3], a[1] - b[1] - b[3]));
  }
}
// R3.1: what overlaps each chip from its landing frame - 2 until it has faded; for \u20b1250 nothing may
const landingOverlaps = snaps.map((sn, i) => {
  const with_ = {};
  for (let f = Math.round(sn.land * FPS) - 2; f < N && traj[i][f].o > 0.01; f++) ITEMS.forEach((c, j) => {
    if (j === i || traj[j][f].o <= 0.01) return;
    const a = boxAt(i, f), b = boxAt(j, f);
    const w = Math.min(a[0] + a[2], b[0] + b[2]) - Math.max(a[0], b[0]), h = Math.min(a[1] + a[3], b[1] + b[3]) - Math.max(a[1], b[1]);
    if (w > 0 && h > 0) (with_[c.text] ??= []).push({ f, w: +w.toFixed(1), h: +h.toFixed(1) });
  });
  return { chip: sn.text, overlaps: with_ };
});
if (Object.keys(landingOverlaps[0].overlaps).length) throw new Error('a chip overlaps \u20b1250 as it lands: ' + JSON.stringify(landingOverlaps[0].overlaps));
const lastGone = Math.max(...snaps.map((x) => x.gone));
if (lastGone > badges[2].at) throw new Error('third badge starts before the last chip has gone');
if (snaps.some((x) => x.maxAfterLandPx.textEdge > 3)) throw new Error('a chip leaves the 3 px after landing');
if (maxEx > 0) throw new Error('chips leave the safe area by ' + maxEx.toFixed(2));
if (floatGap < 24) throw new Error('floating chips closer than 24 px, gap ' + floatGap.toFixed(2));
const cuts = [START[1] / FPS, START[2] / FPS].map(r4);
const previews = [settledAt(0), settledAt(1)].map(r4);
fs.writeFileSync(`${OUT}/chips.jsonl`, boxLines.join('\n') + '\n');
fs.writeFileSync(`${OUT}/events.json`, JSON.stringify({ loop: L, length: r4(LEN), frames: N, logo: LOGO, cuts, previews, badges, lifts, snaps }, null, 1));

const dir = ONLY ? `${OUT}/stills` : `${OUT}/frames`;
fs.rmSync(dir, { recursive: true, force: true });
fs.mkdirSync(dir, { recursive: true });
const list = ONLY ? ONLY.map((s) => Math.min(N - 1, Math.round(s * FPS))) : [...Array(N).keys()];
let pageDiff = 0;
for (let k = 0; k < list.length; k++) {
  const f = list[k], st = stateAt(f);
  const r = await page.evaluate((x) => window.render(x), st);
  r.forEach((b, i) => { if (st.chips[i].o < 0.01) return; const a = boxAt(i, f); pageDiff = Math.max(pageDiff, ...b.map((v, j) => Math.abs(v - a[j]))); });
  const name = ONLY ? `t${(f / FPS).toFixed(2)}.jpg` : `${String(f).padStart(5, '0')}.jpg`;
  await page.screenshot({ path: `${dir}/${name}`, type: 'jpeg', quality: 92 });
  if (!ONLY && f % 60 === 0) process.stdout.write(`${f}/${N} `);
}
await browser.close();
if (pageDiff > 1) throw new Error('page boxes differ from analytic by ' + pageDiff.toFixed(2));

// typed text on the canvas at full push: take css px -> canvas px
const pxPerCss = cssBox([0, 0, 1, 1]).w * CAM;
console.log(JSON.stringify({ frames: N, period: P, CAM, F: { x: r4(F.x), y: r4(F.y) }, sheetTopOnCanvas: [686, 705].map((y) => r4(F.y + CAM * (cssBox([0, y, 0, 0]).cy - F.y))), textBoxSideMarginsPx: [16, 396].map((x) => r4(F.x + CAM * (cssBox([x, 0, 0, 0]).cx - F.x))), badges, pxPerCss: r4(pxPerCss), takeStartFrames: START, cuts, previews, lifts, snaps, logo: LOGO, landingOverlaps, lastChipGone: lastGone, pullBackAt: r4(13.3 * P), stillBeforePullBack: r4(13.3 * P - lastGone), take3SettledAt: r4(settledAt(2)), maxExcursion: maxEx, minFloatGapPx: +floatGap.toFixed(1), pageVsAnalyticBoxDiffPx: +pageDiff.toFixed(2), logoEndScale: logoAt[N - 1].s }, null, 1));

if (ONLY) {
  const py = `import sys\nfrom PIL import Image, ImageDraw\nd=sys.argv[1];fs=sys.argv[2:]\nW,H,C=360,640,7\nsh=Image.new('RGB',(W*min(C,len(fs)),H*((len(fs)+C-1)//C)),'white')\nfor i,f in enumerate(fs):\n    im=Image.open(f).convert('RGB').resize((W,H),Image.LANCZOS)\n    g=ImageDraw.Draw(im)\n    g.rectangle([0,140,W-1,500],outline=(255,0,0),width=1)\n    g.text((6,6),f.split('/')[-1],fill=(255,0,0))\n    sh.paste(im,((i%C)*W,(i//C)*H))\nsh.save(d+'/sheet.jpg',quality=90)\n`;
  const r = spawnSync('python', ['-c', py, dir, ...list.map((f) => `${dir}/t${(f / FPS).toFixed(2)}.jpg`)], { stdio: 'inherit' });
  if (r.status !== 0) process.exit(1);
} else {
  encodeFrames(OUT);
}
