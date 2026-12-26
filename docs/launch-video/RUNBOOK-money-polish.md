# Runbook: "Saan napunta?" polish pass

Written 2026-12-13 for Sonnet 5.5 (medium effort). Do the steps in order, and use the code given here exactly; nothing in this pass is a design decision for you. If a step fails twice, stop and report: the command, its output, and the frame path.

The video: `tool/launch_video/compose_money.mjs`. Its current render is `docs/launch-video/renders/v2/concept/typed-saan-napunta-checked-off-novoice.mp4` (22.6 s).

## What the user decided (do not revisit)

1. **Highlights.** The feature in each app scene gets the coral outline ring from the other cut (`#hl` in `tool/launch_video/compose.mjs`, seen in `renders/v2/endings/typed-ugc-B-endA-checked-off.mp4` at 12.5–14 s). The ring *replaces* the "lift" (the card copied out of the screen, tilted, with the screen dimmed behind it). After this pass there is no lift and no dim anywhere.
2. **Outro.** The end card is the Checklist outro from `tool/launch_video/outros.mjs` (`checklist`): "Notes", "Tasks", "Money" tick off on three beats, then gather into a chip row under the logo. The wordmark reads **typed.**: lowercase t, the period in coral #FF7A66. **No tagline:** the card shows only the icon with "typed.", the chips, and "Link in bio". "Make your sahod last.", "Just say it." and "Free · Your voice stays on your phone" are all gone, and so are the slips flying back and folding into +.
3. **Backgrounds.** Build two variants, chosen by an env var, so the user can pick one:
   - `BG=gradient`: indigo with slowly drifting soft light and fine film grain.
   - `BG=paper`: the current indigo ground with a crumpled-paper texture blended in (`docs/launch-video/bg/paper-crumple.jpg`, CC0, already prepared; see `docs/launch-video/bg/CREDITS.md`).

   Both variants drop the giant faint "t." watermark.
4. **Timing.** So each ring plays its full 1.9 s before the cut, three scenes get longer: Home by 0.4 s, Top categories by 0.9 s and Budgets by 0.35 s. The video grows from 22.6 s to about 24 s.

## Hard rules

- Run everything from the repo root, `c:\Users\shahe\personal-projects\typed`. Never `cd` into `build/` or `docs/`: the script deletes its output folder, and Windows refuses (EPERM) while a shell sits inside it.
- Edit **only** `tool/launch_video/compose_money.mjs`. Don't touch outros.mjs, compose.mjs, mix.py, record.mjs, demo_main.dart, anything in `lib/`, the SFX files or the texture.
- No `git add`, commit or push. No package installs, no downloads, no Flow/Veo. Everything you need is already on disk.
- Run Python that imports numpy, scipy or PIL with `python -E` (never `-I`, which hides the user-site packages).
- The page's code lives inside a Node template literal (`const html = \`...\``). Never put a backtick or `${` in page code, except the Node interpolations this runbook gives you.
- Leave unchanged: the hook, the caption texts, the camera shots (`SHOT`, `moves`), the say-it sound cues, and the music settings.
- When a check fails, say so plainly and give the frame path. Never describe a failed check as fine.

## Step 0: precheck

```bash
ls docs/launch-video/audio/voice/ 2>/dev/null
ls build/launch_video/take-money/events.json build/launch_video/beats.json docs/launch-video/bg/paper-crumple.jpg tool/launch_video/cue_check.py design/branding/icon-1024.png
ls build/launch_video/take-money/*.jpg | wc -l
```

- If `docs/launch-video/audio/voice/` contains a `money-memo.*` file, STOP and report. A voice memo needs a re-recorded take, which is out of scope here.
- All five files must exist, and the take must have 549 frames (`f00000.jpg` to `f00548.jpg`, so 18.30 s). Otherwise STOP and report.

## Step 1: the BG switch and the outro import (top of compose_money.mjs)

1a. After the line `import { pathToFileURL } from 'url';`, add:

```js
import { OUTROS, OUTRO_HELPERS } from './outros.mjs';
```

1b. After the line that starts with `const VOICE = ['wav', 'm4a', 'mp3']`, add:

```js
// The ground behind everything: BG=gradient (indigo with slowly drifting light and
// film grain) or BG=paper (the indigo ground with a crumpled-paper texture, see
// docs/launch-video/bg/CREDITS.md). The user picks one of the two.
const BG = process.env.BG || 'gradient';
if (!['gradient', 'paper'].includes(BG)) throw new Error(`BG must be gradient or paper, not ${BG}`);
// The end card: the Checklist outro (Notes, Tasks, Money tick off on the beats).
const O = OUTROS.checklist;
```

1c. In the header comment at the top of the file, make these changes:

- Replace `//   node tool/launch_video/compose_money.mjs [bed]` with `//   BG=gradient|paper node tool/launch_video/compose_money.mjs [bed]`.
- Replace the scene lines 3–6 with:

```js
//   3 today  Home: the per-day figure rolls down; a coral ring around the money line
//   4 where  Finance, Advanced: a coral ring around Top categories
//   5 left   Budgets: a coral ring around the Food budget
//   6 card   the Checklist outro (outros.mjs): Notes, Tasks, Money tick off on the
//            beats and gather under the "typed." lockup with Link in bio
```

## Step 2: longer scenes (the `segs` block)

Make these three replacements inside the block that fills `segs`:

| Find (exact) | Replace with |
|---|---|
| `const aEnd = homeAt + 2.1; // take time` | `const aEnd = homeAt + 2.5; // take time` |
| `const b0 = tapFin.t - 0.15, b1 = swipes[0].t + 2.05;` | `const b0 = tapFin.t - 0.15, b1 = swipes[0].t + 2.95;` |
| `const c0 = swipes[1].t - 0.15, c1 = swipes[1].t + 2.6;` | `const c0 = swipes[1].t - 0.15, c1 = swipes[1].t + 2.95;` |

Then, directly after the line `const [A, SB, SC] = segs;`, add:

```js
// Each scene is long enough for its ring (1.9 s), and never runs into the next tap or past the take.
if (homeAt + 2.5 > tapFin.t - 0.3) throw new Error('Home scene would run into the Finance tap');
if (swipes[0].t + 2.95 > swipes[1].t - 0.03) throw new Error('Top categories scene would run into the second swipe');
if (swipes[1].t + 2.95 > takeLen - 0.03) throw new Error('Budgets scene would run past the take');
```

For reference, the take's own times are: Home appears at 7.93, the Finance tap is at 10.90, the swipes are at 12.30 and 15.30, and the take ends at 18.30 s (549 frames). All three checks pass with these numbers: the Budgets scene ends at 18.25, under the 18.27 limit.

## Step 3: the card length

Replace:

```js
const total = +(cardAt + CB[4] + 1.3).toFixed(3);
```

with:

```js
const total = +(cardAt + O.len(CB)).toFixed(3);
```

## Step 4: rings replace lifts (Node side)

4a. Replace the whole `LIFTS` definition: the comment line `// What lifts out of the screen, and when (take seconds; regions as fractions of the screen).` and the `const LIFTS = [ ... ];` array (three entries). Use:

```js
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
```

4b. In the SHOT comment, replace these two lines:

```js
  // Home and Finance a little wider than the full-bleed zoom, so a lifted card
  // (up to 1.16x) stays inside the frame.
```

with:

```js
  // Home and Finance a little wider than the full-bleed zoom, so the ring around
  // a card sits clear of the frame's edges.
```

4c. In `frameState`, replace the whole loop that starts with `for (const L of LIFTS) {` and ends with its closing `}`. The loop holds the comment `// Only the lift that belongs to this segment...` and the line `st.lift = ...`. Use:

```js
    for (const R of RINGS) {
      // Only the ring that belongs to this scene.
      const k = (take - R.a) / RING_DUR, at = tlOf(R.a);
      if (k >= 0 && k < 1 && at != null && at >= g.a && at < g.b) st.hl = { ...R.r, k };
    }
```

## Step 5: the page (CSS and HTML inside `const html`)

5a. Before the line `const html = \`<!DOCTYPE html>...`, after the line that defines `slipHtml`, add:

```js
// The ground's layers (drawn every frame by drawGround in the page). The same ground
// goes inside the caption scrim, so the scrim shows the background, not a flat band.
const GROUND = BG === 'gradient'
  ? '<div class="ground"><div class="gb"></div><div class="gb"></div><div class="gb"></div><div class="gb"></div><div class="grain"></div></div>'
  : '<div class="ground"><div class="paper"></div></div>';
// The Checklist end card, with the wordmark as the brand writes it ("typed.").
const END_SRC = O.html.replace('ICON', abs('design/branding/icon-1024.png'));
if (!END_SRC.includes('T<span>y</span>ped')) throw new Error('outros.mjs checklist wordmark markup changed');
const END_HTML = END_SRC.replace('T<span>y</span>ped', 'typed<span>.</span>');
```

5b. CSS, ground. Replace these two lines:

```css
.ground{position:absolute;inset:0;background:radial-gradient(120% 80% at 80% 10%,#6B6BE0 0%,#5B5BD6 45%,#4646B8 100%)}
.ground:after{content:'t.';position:absolute;left:-140px;top:560px;font:700 1500px/1 "JetBrains Mono",monospace;color:#ffffff0b;letter-spacing:-.06em}
```

with:

```css
.ground{position:absolute;left:0;top:0;width:${W}px;height:${H}px;overflow:hidden;isolation:isolate}
.bg-gradient .ground{background:linear-gradient(180deg,#5B5BD6 0%,#4646B8 100%)}
.gb{position:absolute;border-radius:50%}
.grain{position:absolute;inset:0;mix-blend-mode:overlay;opacity:.07;background-size:256px 256px}
.bg-paper .ground{background:radial-gradient(120% 80% at 80% 10%,#6B6BE0 0%,#5B5BD6 45%,#4646B8 100%)}
.paper{position:absolute;left:-420px;top:0;width:1920px;height:1920px;background:url(${abs('docs/launch-video/bg/paper-crumple.jpg')}) center/cover;mix-blend-mode:overlay;opacity:.5;transform-origin:50% 50%}
```

5c. CSS, lift and dim out, ring in. Delete these three lines:

```css
#dim{position:absolute;inset:0;background:#0b0b18}
#lift{position:absolute;overflow:hidden;box-shadow:0 40px 80px rgba(8,8,30,.6),0 0 0 2px #ffffff14}
#lift img{position:absolute;left:0;top:0}
```

and add this line in their place:

```css
#hl{position:absolute;border-radius:28px;border:5px solid #FF7A66;box-shadow:0 0 0 0 #FF7A6688,0 0 40px #FF7A6655}
```

5d. CSS, scrim. Replace:

```css
#scrim{position:absolute;left:0;right:0;top:0;height:470px;background:linear-gradient(#5555cf 0%,#5555cfee 45%,#5555cf00 100%)}
```

with:

```css
#scrim{position:absolute;left:0;right:0;top:0;height:470px;overflow:hidden}
```

5e. CSS, old end card out, Checklist in:

- Delete the comment line `/* Stacked on the end card: name and amount on the top line, so the next slip covers only the category. */`.
- Delete the two lines that start with `.slip.e`.
- Delete every line that starts with `#end`. There are 10, from `#end{position:absolute;inset:0;overflow:hidden}` to `#end .cta{...}`.
- In their place, add:

```
${O.css.trim()}
#end .lock .tag{display:none}
```

5f. HTML. Make these replacements:

| Find (exact) | Replace with |
|---|---|
| `</style></head><body>` | `</style></head><body class="bg-${BG}">` |
| `<div class="ground"></div>` | `${GROUND}` |
| `<div id="phone"><img id="screen"><div id="dim"></div><div id="touch"></div></div>` | `<div id="phone"><img id="screen"><div id="hl"></div><div id="touch"></div></div>` |
| ` <div id="lift"><img id="limg"></div>` (its own line) | delete the line |
| `<div id="scrim"></div>` | `<div id="scrim">${GROUND}</div>` |

Then replace the whole `<div id="end"> ... </div>` block: from the line `<div id="end">` through the `</div>` that closes it, just before `<div id="cap" class="cap"></div>`. The block holds `<div id="stack">`, `<div class="plus" id="eplus">` and the old `.lock`. Replace it with:

```html
<div id="end">${END_HTML}</div>
```

## Step 6: the page (script inside `const html`)

6a. After the line `const clamp = (x) => Math.max(0, Math.min(1, x));`, add:

```js
const OB = ${JSON.stringify({ beats: CB })};
${OUTRO_HELPERS.map((f) => f.toString()).join(String.fromCharCode(10))}
const OUTRO_DRAW = function ${O.draw.toString()};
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
  } else {
    // A slow push-in over the whole video.
    g.querySelector('.paper').style.transform = 'scale(' + (1 + 0.04 * t / TOTAL) + ')';
  }
}
```

6b. Delete the whole page function `function endDraw(e) { ... }`: from that line through the `}` just before `const lerp = (a, b, k) => a + (b - a) * k;`. Keep the `lerp` line.

6c. In `window.render`, make the first line inside the function body (right after `window.render = async (st) => {`):

```js
  document.querySelectorAll('.ground').forEach((g) => drawGround(g, st.t));
```

6d. In `window.render`, replace the scrim block:

```js
    { const sc = st.cam.sc, f = 1 - 0.72 * sc / 440;
      Object.assign($('scrim').style, { height: (sc + 470 * f) + 'px', background: 'linear-gradient(#5555cf ' + sc + 'px,#5555cfee ' + (sc + 211 * f) + 'px,#5555cf00 ' + (sc + 470 * f) + 'px)' }); }
```

with this (same profile; the scrim now masks its own copy of the ground instead of painting flat indigo):

```js
    { const sc = st.cam.sc, f = 1 - 0.72 * sc / 440;
      const m = 'linear-gradient(#000 ' + sc + 'px,rgba(0,0,0,.93) ' + (sc + 211 * f) + 'px,transparent ' + (sc + 470 * f) + 'px)';
      Object.assign($('scrim').style, { height: (sc + 470 * f) + 'px', webkitMaskImage: m, maskImage: m }); }
```

Keep the line above it, `$('scrim').style.opacity = ...`, unchanged.

6e. In `window.render`, replace the whole lift block: from `const L = st.lift, li = $('lift');` through `} else { li.style.display = 'none'; $('dim').style.opacity = 0; }`. Use this (copied from compose.mjs):

```js
    const hl = $('hl');
    if (st.hl) {
      const k = st.hl.k, a = Math.min(1, k / 0.12, (1 - k) / 0.2), pulse = 1 + 0.03 * Math.sin(k * Math.PI * 3);
      Object.assign(hl.style, { display: '', left: st.hl.x0 * Wd + 'px', top: st.hl.y0 * S + 'px', width: (st.hl.x1 - st.hl.x0) * Wd + 'px',
        height: (st.hl.y1 - st.hl.y0) * S + 'px', opacity: a, transform: 'scale(' + (pulse + 0.08 * (1 - ease(k / 0.2))) + ')' });
    } else hl.style.display = 'none';
```

6f. In `window.render`, replace `if (st.e != null) endDraw(st.e);` with:

```js
  if (st.e != null) OUTRO_DRAW(st.e, OB);
```

## Step 7: output names and check times (Node side, after the page)

7a. Replace `const NAME = \`saan-napunta-${BED}\`;` with:

```js
const NAME = `saan-napunta-${BED}-bg-${BG}`;
```

The frames now go to `build/launch_video/compose-saan-napunta-checked-off-bg-<BG>/`, and the video to `docs/launch-video/renders/v2/concept/typed-saan-napunta-checked-off-bg-<BG>-novoice.mp4`.

7b. Directly before the line `const browser = await chromium.launch(...)`, add:

```js
console.log('check times ' + JSON.stringify({
  rings: RINGS.map((R) => +(tlOf(R.a) + 0.5).toFixed(2)),
  card: [+(cardAt + CB[1] + 0.1).toFixed(2), +(cardAt + CB[3] + 0.6).toFixed(2), +(total - 0.1).toFixed(2)],
  total,
}));
```

## Step 8: sounds

8a. Delete the `liftSfx` definition: the comment line `// b: dB up for a lift over a busier stretch...` and the line `const liftSfx = ...`.

8b. In the `sfx` array, make these replacements:

| Find (exact) | Replace with |
|---|---|
| `  // Today: the digits roll; the money line lifts.` | `  // Today: the digits roll; the money line gets its ring (a pop, as in the other cut).` |
| `  ...liftSfx(LIFTS[0]),` | `  ...s('pop-1', tl(RINGS[0].a), -18),` |
| `  ...liftSfx(LIFTS[1], 10),` | `  ...s('pop-1', tl(RINGS[1].a), -16, { duck: 4 }),` |
| `  ...liftSfx(LIFTS[2], 9),` | `  ...s('pop-1', tl(RINGS[2].a), -16, { duck: 4 }),` |

8c. Replace the end-card cues: from the line `  // The card: slips fly in, fold into +, the logo lands, the CTA pops.` through `  ...s('pop-1', cardAt + CB[3], -16),`, eight lines in all. Use:

```js
  // The card: Notes, Tasks, Money tick off on three beats (a click and a pop, a little
  // higher each time), the list gathers, the lockup lands (lockIn starts at CB[3] + 0.06),
  // Link in bio pops. swoosh-in peaks 0.137 s in; boom is low end (earbuds), place is what a phone plays.
  ...s('whoosh-long', cardAt - 0.2, -22),
  ...[0, 1, 2].flatMap((i) => [...s('click', cardAt + CB[i] + 0.02, -17), ...s('pop-2', cardAt + CB[i] + 0.02, -21, { rate: [1, 1.06, 1.12][i] })]),
  ...s('whoosh-soft', cardAt + CB[3] - 0.3, -22),
  ...s('swoosh-in', cardAt + CB[3] + 0.12 - 0.137, -19, { duck: 3 }),
  ...s('boom', cardAt + CB[3] + 0.12, -17),
  ...s('place', cardAt + CB[3] + 0.12, -20),
  ...s('pop-1', cardAt + CB[3] + 0.45, -16),
```

8d. Check that no trace of the lift remains:

```bash
grep -n -i "lift\|endDraw\|#dim\|'dim'\|eplus\|slip.e\|stack" tool/launch_video/compose_money.mjs
```

The only allowed hits are comments that mention nothing removed. Fix any code hit. ("slips" in the hook's comments is fine; `#stack` and `slipHtml('e')` must be gone.)

## Step 9: test stills for both backgrounds

9a. Run the gradient variant once with a single still, just to get the check times:

```bash
BG=gradient ONLY=0.6 node tool/launch_video/compose_money.mjs
```

It prints `check times {"rings":[r1,r2,r3],"card":[c1,c2,c3],"total":...}`. If it throws instead, fix the error (it will be a typo against this runbook) and rerun. Two failures on the same step: stop and report.

9b. Render the eight stills, using the times printed in 9a: 0.6 and 1.6 (the hook), r1, r2 and r3 (each ring, 0.5 s in), and c1, c2 and c3 (the card). Do it for both backgrounds:

```bash
BG=gradient ONLY=0.6,1.6,<r1>,<r2>,<r3>,<c1>,<c2>,<c3> node tool/launch_video/compose_money.mjs
BG=paper    ONLY=0.6,1.6,<r1>,<r2>,<r3>,<c1>,<c2>,<c3> node tool/launch_video/compose_money.mjs
```

Each still is saved as `frames/NNNNN.jpg`, where NNNNN is round(seconds × 30) padded to 5 digits.

9c. Build the comparison sheet. The top row is gradient and the bottom row paper, in the same order:

```bash
python -E - build/launch_video/compose-saan-napunta-checked-off-bg-gradient/frames build/launch_video/compose-saan-napunta-checked-off-bg-paper/frames docs/launch-video/renders/v2/concept/bg-options.jpg <<'EOF'
import os, sys
from PIL import Image, ImageDraw
g, p, out = sys.argv[1:4]
names = sorted(f for f in os.listdir(g) if f.endswith('.jpg'))
assert names == sorted(f for f in os.listdir(p) if f.endswith('.jpg')), 'both folders need the same stills'
w, h, pad = 270, 480, 40
sheet = Image.new('RGB', (w * len(names), 2 * (h + pad)), '#111111')
d = ImageDraw.Draw(sheet)
for r, (label, folder) in enumerate([('BG=gradient', g), ('BG=paper', p)]):
    y = r * (h + pad)
    d.text((10, y + 14), label, fill='#ffffff')
    for i, n in enumerate(names):
        sheet.paste(Image.open(os.path.join(folder, n)).resize((w, h)), (i * w, y + pad))
sheet.save(out, quality=90)
print(out, sheet.size)
EOF
```

9d. Open `docs/launch-video/renders/v2/concept/bg-options.jpg` with the Read tool. Also open every full-size still from both frame folders. Check each item below for **both** rows, writing PASS or FAIL with the frame path:

| # | Check |
|---|---|
| V1 | No lifted or tilted copy of a card and no dimmed screen in any ring still (r1–r3). |
| V2 | In r1, r2 and r3, a coral outline encloses its card: the ₱1,228-a-day card, the Top categories card, the Food budget card. The outline doesn't cut through any text, and the gap between outline and card edge is under about 15 px. |
| V3 | In r2 and r3, the band above the phone (under the caption) shows the same background as the rest of the frame, gradient light or paper creases, with no flat indigo band and no visible seam where the band fades out. The caption is readable. |
| V4 | The card stills show only: the app icon tile, the wordmark **typed.** (lowercase t, coral period), the chips "Notes · Tasks · Money" (in c1 the big list is mid-tick instead), and the white "Link in bio" pill (c2, c3). None of these may appear: "Typed" with a capital T or a coral y, "Make your sahod last", "Just say it", "Free", "Your voice stays on your phone", expense slips, a + key. |
| V5 | On the card, nothing sits below y = 1560 px (TikTok and Reels cover the bottom of the screen). |
| V6 | No giant faint "t." watermark anywhere in the ground. |
| V7 | Hook stills (0.6, 1.6): the counter, the "SPENT SINCE SAHOD" label, the white POV caption and the slips are all readable on both grounds. |

If V2 fails only because a box is offset, you may move that ring's `r` values in `RINGS` by at most ±0.02, re-render that one still, and re-check. Any other failure: stop after the full report in Step 12, and don't try a different design.

9e. Motion check, gradient only: the ground must visibly drift. Compare the empty band at the bottom of the card frames c2 and c3:

```bash
python -E - build/launch_video/compose-saan-napunta-checked-off-bg-gradient/frames/<round(c2*30)>.jpg build/launch_video/compose-saan-napunta-checked-off-bg-gradient/frames/<round(c3*30)>.jpg <<'EOF'
import sys
import numpy as np
from PIL import Image
a, b = (np.asarray(Image.open(p).convert('L').crop((0, 1600, 1080, 1920)).resize((27, 8), Image.BOX), float) for p in sys.argv[1:3])
print('ground motion (mean abs diff of block means):', round(float(np.abs(a - b).mean()), 2))
EOF
```

PASS if the value is at least 0.5. Report the number either way.

## Step 10: full render of the gradient variant, with stems, then the sound checks

```bash
BG=gradient STEMS=1 node tool/launch_video/compose_money.mjs
python -E tool/launch_video/cue_check.py build/launch_video/compose-saan-napunta-checked-off-bg-gradient/timeline.json build/launch_video/compose-saan-napunta-checked-off-bg-gradient/mix.wav
ffmpeg -hide_banner -nostats -i docs/launch-video/renders/v2/concept/typed-saan-napunta-checked-off-bg-gradient-novoice.mp4 -af ebur128=peak=true -f null - 2>&1 | grep -A12 Summary | grep -E "I:|Peak:"
```

Pass criteria:

- **A1.** Each cue added in this pass reads "on top" or "blended" in cue_check: the three ring `pop-1`s, the three `click`s and three `pop-2`s, the `whoosh-soft`, the `swoosh-in`, the `place` and the CTA `pop-1`. `boom` is judged in the low band, and "blended" is fine for it too.
- **A2.** Integrated loudness is between −14.5 and −13.3 LUFS, and true peak is at or below −1.0 dBFS.

If a cue from A1 is MASKED, raise its level by 3 dB (never above −12) and add `duck: 2` to it (if it already ducks, add 2 more, up to 6). Re-run this step. At most 2 rounds; then report what is still masked. Don't change any cue that wasn't added in this pass.

## Step 11: full render of the paper variant

```bash
BG=paper node tool/launch_video/compose_money.mjs
```

The sound is identical to the gradient variant (same timeline), so don't re-check it. Confirm the file exists and its duration matches the gradient one to within 0.05 s:

```bash
for b in gradient paper; do ffprobe -v error -show_entries format=duration -of csv=p=0 docs/launch-video/renders/v2/concept/typed-saan-napunta-checked-off-bg-$b-novoice.mp4; done
```

## Step 12: the report (your final message)

1. **Files changed:** this should be compose_money.mjs only. If anything else changed, say what and why.
2. **Outputs:** the two MP4 paths with their durations, and `docs/launch-video/renders/v2/concept/bg-options.jpg`.
3. **Visual checks V1–V7 for both backgrounds,** PASS or FAIL each, with frame paths, plus the V2 ring offsets if you used the ±0.02 allowance.
4. **The motion value from 9e.**
5. **Sound:** the cue_check lines for the A1 cues, any level changes from Step 10, and the loudness numbers.
6. **Deviations from this runbook,** each with its reason. "None" if none.

Don't write anything else, such as suggestions or next steps.

## Addendum (2026-12-13): four existing cues that the longer scenes pushed under the music

The longer Home scene moved the cut into Finance onto a busier stretch of the track. These four cues used to be heard and now measure MASKED. The values below come from each cue's measured deficit: the raise plus the music dip aims at about -1 to -3 dB.

| Cue (find, exact) | Replace with | Was |
|---|---|---|
| `  ...s('whoosh-long', SB.a - 0.15, -21),` | `  ...s('whoosh-long', SB.a - 0.15, -17, { duck: 2 }),` | -7.0 dB |
| `  ...s('tap', tl(tapFin.t), -21),` | `  ...s('tap', tl(tapFin.t), -13, { duck: 4 }),` | -14.9 dB |
| `  ...s('whoosh-long', SC.a - 0.15, -27),` | `  ...s('whoosh-long', SC.a - 0.15, -19),` | -9.2 dB |
| `  ...s('swipe', tl(swipes[1].t) + 0.05, -18, { rate: 1.06, duck: 5 }),` | `  ...s('swish', tl(swipes[1].t) + 0.05, -14, { duck: 6 }),` | -14.7 dB |

The second swipe changes sound: `swish` (2.5 kHz centroid) carries through the dense stretch better than `swipe` (1.8 kHz). Raising `swipe` to the -12 cap would still leave it masked.

Then re-run Step 10, rendering and checking once, and Step 11.

- Pass: all four cues read "blended" or "on top", every A1 cue still passes, and A2 passes.
- If any of the four is still MASKED after this one render, don't adjust further. Report the numbers.

Report: the cue_check lines for these four and for the A1 cues, the loudness, and both MP4 durations.
