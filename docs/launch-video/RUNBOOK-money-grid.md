# Runbook: "Saan napunta?" on the paper grid ground

Written 2026-12-13 for Sonnet 5.5 (medium effort). This follows `RUNBOOK-money-polish.md`, which is done. Do the steps in order and use the text given here exactly; nothing in this pass is a design decision for you. If a step fails twice, stop and report the command, its output, and the frame path.

The video: `tool/launch_video/compose_money.mjs`. Its current renders are `docs/launch-video/renders/v2/concept/typed-saan-napunta-checked-off-bg-gradient-novoice.mp4` and `...-bg-paper-novoice.mp4` (23.90 s each).

## What the user decided (do not revisit)

1. The video uses the **paper grid** ground that the store screenshots now use (`docs/store-screenshots/build.py`; the App Screenshots session confirmed the values on 2026-12-13). It's a new third option, `BG=grid`, and it becomes the default. `BG=gradient` and `BG=paper` stay as they are; don't render them again.
2. The values, copied from the store screenshots:
   - **Ground:** `#F3F1EC`, with 1.5 px lines of `#1A242E0f` every 56 px in both directions, starting at the frame's top-left (0, 0). It's static, with no drift and no zoom.
   - **Ink:** `#1A242E`. **Period/accent:** `#CC4D3C`. Coral `#FF7A66` is not used on this ground.
   - **The faint "t." mark:** JetBrains Mono 700, 1500 px, at left −140 px, top 560 px, colour `#1A242E0a`.
   - **Shadows** on cards drawn over the ground: `0 26px 50px #1A242E33, 0 0 0 2px #1A242E10`.
   - **Captions (the headlines) are centred.**
3. The coral highlight ring (`#hl`) stays coral. It's drawn on the dark app screens, not on the ground.
4. The app's own elements keep the app's colours: the dark expense slips in the hook, and the lavender + button.
5. No indigo on the ground, anywhere.

Two fixes the planner settled after a dry run of this runbook; they're also not yours to change:

6. Centred captions wrap into balanced lines (`text-wrap:balance`). Otherwise "Saan napunta? Now you know." leaves "know." alone on the second line.
7. On the grid, the Home shot's caption band is solid down to y = 330 (`sc: 330`, the same mechanism the Top categories and Budgets shots use). Otherwise "until payday." sits over the dark top of the phone, and charcoal text there is hard to read.

## Hard rules

- Run everything from the repo root, `c:\Users\shahe\personal-projects\typed`. Never `cd` into `build/` or `docs/`: the script deletes its output folder, and Windows refuses (EPERM) while a shell sits inside it.
- Edit **only** `tool/launch_video/compose_money.mjs`. Don't touch outros.mjs, compose.mjs, mix.py, anything in `docs/store-screenshots/` (another session owns it), the SFX, or the textures.
- No `git add`, commit or push. No package installs or downloads.
- Run Python that imports numpy or PIL with `python -E` (never `-I`).
- The page's code lives inside a Node template literal (`const html = \`...\``). The CSS below has no backtick and no `${`; keep it that way.
- Leave unchanged: the timeline, the camera (except edit 1h), the caption texts, every sound cue, and the music settings.
- When a check fails, say so plainly and give the frame path. Never describe a failed check as fine.

## Step 0: precheck

```bash
ls build/launch_video/take-money/*.jpg | wc -l
ls build/launch_video/beats.json design/branding/icon-1024.png docs/launch-video/renders/v2/concept/typed-saan-napunta-checked-off-bg-gradient-novoice.mp4
grep -c "BG=gradient|paper node" tool/launch_video/compose_money.mjs
ls docs/launch-video/audio/voice/ 2>/dev/null
```

STOP and report if any of these is true:

- the take doesn't have exactly 549 frames;
- one of the three files is missing;
- the grep prints anything but `1`;
- `docs/launch-video/audio/voice/` holds a `money-memo.*` file.

## Step 1: the edits (all in compose_money.mjs)

Each **Find** occurs exactly once in the file. Replace it with the **Replace** text, character for character.

**1a.** Find:

```js
//   BG=gradient|paper node tool/launch_video/compose_money.mjs [bed]
```

Replace:

```js
//   BG=grid|gradient|paper node tool/launch_video/compose_money.mjs [bed]
```

**1b.** Find these five lines:

```js
// The ground behind everything: BG=gradient (indigo with slowly drifting light and
// film grain) or BG=paper (the indigo ground with a crumpled-paper texture, see
// docs/launch-video/bg/CREDITS.md). The user picks one of the two.
const BG = process.env.BG || 'gradient';
if (!['gradient', 'paper'].includes(BG)) throw new Error(`BG must be gradient or paper, not ${BG}`);
```

Replace:

```js
// The ground behind everything. BG=grid (the default) is the paper grid the store
// screenshots use (docs/store-screenshots/build.py): cream #F3F1EC with a 56 px grid,
// charcoal ink, the #CC4D3C period and the faint "t." mark, all static. The earlier
// options: BG=gradient (indigo with slowly drifting light and film grain) and BG=paper
// (indigo with a crumpled-paper texture, see docs/launch-video/bg/CREDITS.md).
const BG = process.env.BG || 'grid';
if (!['grid', 'gradient', 'paper'].includes(BG)) throw new Error(`BG must be grid, gradient or paper, not ${BG}`);
```

**1c.** Find these three lines:

```js
const GROUND = BG === 'gradient'
  ? '<div class="ground"><div class="gb"></div><div class="gb"></div><div class="gb"></div><div class="gb"></div><div class="grain"></div></div>'
  : '<div class="ground"><div class="paper"></div></div>';
```

Replace:

```js
const GROUND = BG === 'gradient'
  ? '<div class="ground"><div class="gb"></div><div class="gb"></div><div class="gb"></div><div class="gb"></div><div class="grain"></div></div>'
  : BG === 'paper'
    ? '<div class="ground"><div class="paper"></div></div>'
    : '<div class="ground"><div class="mark">t.</div></div>';
```

**1d.** Find this line:

```js
const END_HTML = END_SRC.replace('T<span>y</span>ped', 'typed<span>.</span>');
```

Leave it as it is, and add these lines directly after it:

```js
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
```

**1e.** Find this line (inside the page's `<style>`):

```css
#end .lock .tag{display:none}
```

Leave it as it is, and add these lines directly after it:

```css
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
```

(The caption keeps its 900 px width; `left:90px` puts its centre at x = 540. `text-wrap:balance` splits a two-line caption into two lines of similar length.)

**1f.** Find this line:

```js
const OUTRO_DRAW = function ${O.draw.toString()};
```

Replace:

```js
const OUTRO_DRAW = function ${DRAW_SRC};
```

**1g.** In `drawGround`, find this line (it occurs once):

```js
  } else {
```

Replace:

```js
  } else if (BG === 'paper') {
```

The grid is static, so `drawGround` does nothing for it.

**1h.** In `SHOT`, find this line:

```js
  home: { S: 2000, ay: 0.115, py: 470, sc: 0 },
```

Replace:

```js
  home: { S: 2000, ay: 0.115, py: 470, sc: BG === 'grid' ? 330 : 0 },
```

**1i.** Check that the edits are all there:

```bash
grep -c "bg-grid" tool/launch_video/compose_money.mjs
grep -c "DRAW_SRC" tool/launch_video/compose_money.mjs
grep -c "text-wrap:balance" tool/launch_video/compose_money.mjs
grep -c "sc: BG === 'grid' ? 330 : 0" tool/launch_video/compose_money.mjs
```

They must print `13`, `4`, `1` and `1`. Any other count: compare the file with 1a–1h, fix it, and run the check again.

## Step 2: test stills

2a. Get the check times:

```bash
BG=grid ONLY=0.6 node tool/launch_video/compose_money.mjs
```

It prints `check times {"rings":[r1,r2,r3],"card":[c1,c2,c3],"total":...}`. `total` must be 23.9 (± 0.02). If it throws, fix the typo against Step 1 and rerun.

2b. Render nine stills: 0.6 and 1.6 (the hook), 3.4 (the first caption), r1, r2 and r3, and c1, c2 and c3, using the numbers printed in 2a:

```bash
BG=grid ONLY=0.6,1.6,3.4,<r1>,<r2>,<r3>,<c1>,<c2>,<c3> node tool/launch_video/compose_money.mjs
```

Each still is `build/launch_video/compose-saan-napunta-checked-off-bg-grid/frames/NNNNN.jpg`, where NNNNN is round(seconds × 30) padded to 5 digits.

2c. Build the review sheet: the nine stills in time order, then the store screenshot `docs/store-screenshots/final/02_f1.png` last, as the reference.

```bash
python -E - build/launch_video/compose-saan-napunta-checked-off-bg-grid/frames docs/store-screenshots/final/02_f1.png docs/launch-video/renders/v2/concept/bg-grid-check.jpg <<'EOF'
import os, sys
from PIL import Image, ImageDraw
folder, ref, out = sys.argv[1:4]
names = sorted(f for f in os.listdir(folder) if f.endswith('.jpg'))
assert len(names) == 9, f'expected 9 stills, found {len(names)}'
w, h, pad = 270, 480, 40
sheet = Image.new('RGB', (w * 10, h + pad), '#111111')
d = ImageDraw.Draw(sheet)
for i, n in enumerate(names):
    d.text((i * w + 8, 14), f'{int(n[:5]) / 30:.2f} s', fill='#ffffff')
    sheet.paste(Image.open(os.path.join(folder, n)).convert('RGB').resize((w, h)), (i * w, pad))
d.text((9 * w + 8, 14), 'store reference', fill='#ffffff')
sheet.paste(Image.open(ref).convert('RGB').resize((w, h)), (9 * w, pad))
sheet.save(out, quality=90)
print(out, sheet.size)
EOF
```

2d. The ground pixel check, on the 0.6 s still:

```bash
python -E - build/launch_video/compose-saan-napunta-checked-off-bg-grid/frames/00018.jpg <<'EOF'
import sys
from PIL import Image
im = Image.open(sys.argv[1]).convert('RGB')
g, v, hz = im.getpixel((28, 28)), im.getpixel((56, 28)), im.getpixel((28, 56))
print('ground', g, 'vertical line', v, 'horizontal line', hz)
ok = all(abs(a - b) <= 4 for a, b in zip(g, (243, 241, 236))) and sum(g) - sum(v) >= 15 and sum(g) - sum(hz) >= 15
print('PASS' if ok else 'FAIL')
EOF
```

2e. Open `docs/launch-video/renders/v2/concept/bg-grid-check.jpg` with the Read tool, then every full-size still in the frames folder. For each check, write PASS or FAIL with the frame path:

| # | Check |
|---|---|
| G1 | Every still shows the cream ground with a faint square grid wherever the ground is visible: in the hook (0.6, 1.6), beside the phone (3.4) and on the card (c1–c3). No indigo or purple ground anywhere. The lavender + button at 1.6 is the app's own and is expected. |
| G2 | The captions (3.4, r1, r2, r3) are centred: the gaps left and right of the longest line are equal to within about 20 px. The text is charcoal, the final period is brick red (#CC4D3C, not pink-coral), and it's readable. A two-line caption has two lines of similar length, so r2 reads "Saan napunta?" over "Now you know.", with no single word alone on a line. In r1, both lines of "Your ₱ for today, until payday." sit on solid cream: the phone's dark top fades out below the text, never behind it. |
| G3 | In r2 and r3 (zoomed in), the band under the caption shows the grid, with its lines running straight on from the ground beside it. There's no shift, no flat band, and no hard edge where the band fades into the phone. |
| G4 | Hook (0.6, 1.6): "SPENT SINCE SAHOD" is grey, the ₱ counter is charcoal, the white "POV" caption box is readable, and the dark slips have soft grey shadows, with no black or purple halo. |
| G5 | Card: "Notes", "Tasks" and "Money" are charcoal. In c1, an item not yet ticked shows a visible grey ring, and a ticked one a green circle with a white tick. The wordmark reads **typed.**, charcoal with a brick-red period, beside the icon tile. In c2 and c3, "Link in bio" is a white pill with charcoal text and a soft shadow. No tagline. Nothing below y = 1560 px. |
| G6 | The coral ring in r1, r2 and r3 encloses its card (₱1,228 a day; Top categories; Food budget), as before. |
| G7 | Compared side by side with the store reference (last tile on the sheet), the ground and ink look like the same design. |

If any check fails, don't change the design. Carry on to Step 3, and report the failure in Step 4.

## Step 3: the full render

```bash
BG=grid node tool/launch_video/compose_money.mjs
for b in gradient grid; do ffprobe -v error -show_entries format=duration -of csv=p=0 docs/launch-video/renders/v2/concept/typed-saan-napunta-checked-off-bg-$b-novoice.mp4; done
ls -la docs/launch-video/renders/v2/concept/typed-saan-napunta-checked-off-bg-grid-novoice.mp4
ffmpeg -hide_banner -nostats -i docs/launch-video/renders/v2/concept/typed-saan-napunta-checked-off-bg-grid-novoice.mp4 -af ebur128=peak=true -f null - 2>&1 | grep -A12 Summary | grep -E "I:|Peak:"
```

Pass:

- the two durations agree to within 0.05 s;
- integrated loudness is between −14.5 and −13.3 LUFS;
- true peak is at or below −1.0 dBFS.

The timeline and sound didn't change, so this only confirms that.

## Step 4: the report (your final message)

1. **Files changed:** compose_money.mjs only. If anything else changed, say what and why.
2. **Outputs:**
   - the grid MP4's path, duration and size;
   - `docs/launch-video/renders/v2/concept/bg-grid-check.jpg`.
3. **2d:** the three pixel values and PASS/FAIL.
4. **G1–G7:** PASS or FAIL each, with frame paths.
5. **Step 3:** both durations, and the loudness and peak.
6. **Deviations from this runbook,** each with its reason. "None" if none.

Don't write anything else, such as suggestions or next steps.
