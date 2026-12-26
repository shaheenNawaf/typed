// Loop L4 "type anything", new typing sheet (RUNBOOK-type.md, Revision 4): four typed lines from the real app; when a line's
// result settles, the app's own card lifts off the phone. No chips, no badges. From loop_type.mjs.
//
//   node tool/launch_video/loop_sheet.mjs                all frames -> build/launch_video/loops/L4b/frames, then a silent video.mp4
//   ONLY=0,1.2,3 node tool/launch_video/loop_sheet.mjs   those seconds only -> build/launch_video/loops/L4b/stills + sheet.jpg, sheet360.jpg
//
// Also writes L4b/events.json.

import { spawnSync } from 'child_process';
import fs from 'fs';
import { chromium, FPS, W, H, abs, clamp, uu, easeIO, FR, K, PH_T, boxToCanvas, SPRING, stepSpring, logoCurves, CSS_PHONE, SCRIPT_COLOURS, scriptLogo, CSS_PAGE, encodeFrames } from './loop_common.mjs';

const L = 'L4b';
const B = 'build/launch_video';
const LB = `${B}/loops`;
const OUT = `${LB}/${L}`;
const BEATS = JSON.parse(fs.readFileSync(`${B}/beats.json`, 'utf8'));
const P = BEATS['checked-off'].period;
const LEN = P * 16, N = Math.round(LEN * FPS), LOOPF = N / FPS;
const beatF = (b) => Math.round(b * P * FPS);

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
${CSS_PAGE}
${CSS_PHONE}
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
${SCRIPT_COLOURS}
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
const traj = CARDS.map((c) => {
  const S = { s: { p: 1, v: 0 } };
  return [...Array(N).keys()].map((f) => {
    if (f > c.from && f < c.to) stepSpring(S, 's', LIFT, SPRING.snap);
    return { on: f >= c.from && f < c.to, s: S.s.p, k: clamp((S.s.p - 1) / (LIFT - 1)) };
  });
});

// ---- camera
const camS = (t) => {
  if (t <= 13.3 * P) return 1 + (CAM - 1) * easeIO(uu(t, 1.2 * P, 1.2 * P));
  return CAM + (1 - CAM) * easeIO(uu(t, 13.3 * P, 0.9 * P));
};
const { introAt, logoAt, assertLogoOnly } = logoCurves(P, N, 13.5);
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
assertLogoOnly();   // frames 0 and 273 show only the logo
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
  encodeFrames(OUT);
}
