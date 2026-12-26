# Runbook: the "loops" set (product-motion loops for social media)

**Owner:** Opus plans, reviews and talks to the user. Four Sonnet 5.5 agents (medium effort) do the work, one role each.

**Reference:** a 6 s square loop by @tobiadonadon_ on X. One phone on a plain light ground. Loose UI chips (avatars, a "19 min" pill, a file chip) float around the phone and snap into one sentence on the screen. The camera pushes in slowly and back out, then the chips scatter back and the loop repeats seamlessly. There is no text overlay, no hands and no voice.

**What we make:** three loops that show Typed the same way:

| Loop | Idea | Screen | Bed |
|---|---|---|---|
| **L1 say-it** | Lit words from a voice memo float as chips, then snap into the real result cards (2 expenses and 1 task) | Voice sheet | Top Three |
| **L2 per-day** | The money-line facts float as chips and snap into Home's "₱… a day" line | Home | All Done |
| **L3 rich-note** | Raw note markers ("# ", "- ", "[ ] ") float as chips and snap onto a formatted rich note | Note editor | Checked Off |

**Decisions the user made (2026-12-20):**
- The snapping chips are designed flair, not something the app literally does. That is allowed. The screen inside the phone must be the real app.
- Build the 9:16 master (1080×1920) first, then crop a 1:1 square (1080×1080) for X.
- White ground (#FFFFFF). This set is for social clout, not ads, so the paper-grid rule does not apply here.
- Quiet Checked Off-style music plus soft snap sounds. No voice.
- This is a new set. Nothing in the formats, reels or money ad changes.

**Global rules for every agent:**
- Never commit, stage or push. Never run `git add`, `git commit`, `git stash` or `git checkout` in `C:/Users/shahe/personal-projects/typed`.
- The user is editing the app right now on branch `rich-notes`. Never edit anything under `lib/`, `test/`, `pubspec.*`, `android/` or `ios/` in the repo.
- Write only to the paths your role names.
- If a step fails twice with the same error, STOP. Report the command, the full error and what you tried. Do not invent other approaches.
- Never change existing behaviour in shared scripts. Additions must be new modes, new files or new functions; existing modes must render exactly as before.
- When you finish, report: the files you wrote, every number you measured, and anything skipped or failed.

Paths used below:
- `REPO` = `C:/Users/shahe/personal-projects/typed`
- `SNAP` = `C:/Users/shahe/personal-projects/typed-loops-snap`
- `LB` = `REPO/build/launch_video/loops`

---

## Shared spec (every agent reads this)

### Canvas and crop

- **Master:** 1080×1920, 30 fps, white `#FFFFFF`.
- **Square:** `crop=1080:1080:0:420`, the central square (y 420–1500).
- **Safe area for chips:** every chip's box must stay inside x 60–1020 and y 460–1460 in every frame, after the camera transform. The phone may run past the square's top and bottom edges.

### Phone

- Reuse the store phone from `tool/launch_video/formats.mjs`: its `.ph` markup and CSS, built on `docs/store-screenshots/device/s23_frame.png` and `s23.json`, and its screen-fit logic. **Copy** that code into the new file; do not import or edit `formats.mjs`.
- Phone outer width: 600 px. Centred: x centre 540, y centre 960.
- Shadow: `0 40px 90px rgba(26,36,46,.14)`.
- The screen shows one image per frame from a take (see "Takes" below), fitted the same way `formats.mjs` fits screens.

### Chips (they mimic the app's own capsules, from `docs/VISUAL-IDENTITY.md`)

**Shape:**
- Font DM Sans 600, 40 px. The ₱ glyph uses Roboto, as `formats.mjs` does with `<span style="font-family:Roboto">₱</span>`.
- Height 76 px, padding 0 28 px, radius 999 px.
- Background `#232629`. Shadow `0 14px 34px rgba(0,0,0,.20)`.

**Text colour by kind:**

| Kind | Colour |
|---|---|
| money | `#3CA06B` (green) |
| task | `#7C7CE8` (accent) |
| date "bukas" or "tomorrow" | `#181B1E` on a `#E8B451` background |
| neutral or note marker | `#E8EAEC` |

**Floating while scattered:** each chip i drifts with `y += 6·sin(2π·t/(LOOP/3) + i)`. Because the period divides the loop length, the loop stays seamless.

**Motion:**
- **Snap** (scatter → target): a damped spring with damping ratio 0.8 and stiffness 380, mass 1. This is the app's "default spatial" token.
  - Integrate it per frame with 20 substeps of dt = 1/600 s.
  - It moves x, y, rotation and scale together.
  - Chips leave in the stagger order listed for each loop.
- **Land:** at its target, the chip's scale becomes target text height ÷ 40. Its opacity goes 1 → 0 over 150 ms with ease-out `cubic-bezier(0.23,1,0.32,1)`, starting the frame the spring is within 2 px of the target.
- **Scatter back** (target → scatter): first the chip fades 0 → 1 over 120 ms at its target, then a spring with ratio 0.9 and stiffness 800 takes it to its scatter position. Use the reverse stagger order with a 50 ms step. Exits are quicker than entrances.
- Nothing scales from 0. The minimum scale is 0.9 of its own rest scale, except the landing scale above.

### Camera

The whole stage (phone and chips) is scaled about a focus point F, given per loop. The transform is `translate(F) scale(s) translate(-F)`.

- s goes from 1.00 to 1.10 and back to 1.00 with ease-in-out `cubic-bezier(0.65,0,0.35,1)`, on the beats listed per loop.
- F must be chosen so that at s = 1.10 every chip still meets the safe area.

### Loops and beats

Each loop's length is a whole number of beats of its bed. Beat times use `period` from `build/launch_video/beats.json`.

| Loop | Bed key | bpm | Beats | Length |
|---|---|---|---|---|
| L1 | top-three | 112.35 | 16 | 8.545 s |
| L2 | all-done | 73.85 | 8 | 6.500 s |
| L3 | checked-off | 104.95 | 12 | 6.860 s |

Use the measured `period` × beats for the exact length. The frame count is round(length × 30), and frame N−1 must flow into frame 0.

### Outputs

**Folder:** `REPO/docs/launch-video/renders/v2/loops/`

**Files:**
- `typed-loop-L1-say-it-916.mp4`
- `typed-loop-L1-say-it-11.mp4`
- and the same pair for `L2-per-day` and `L3-rich-note`.

**Encoding:**
- Video: libx264 `-preset slow -crf 17`, yuv420p, 30 fps.
- Audio: AAC 192k, with `-movflags +faststart`.
- The 1:1 file is the 9:16 master cropped with the same audio.

---

## Role 1: Recorder (Phase 1, runs alongside Role 2)

**Goal:** real takes of the current app (the user's working tree, uncommitted changes included) for L1, L2 and L3, plus `take.json` files with timings and on-screen text boxes.

**Writes only to:**
- `SNAP`;
- `REPO/tool/launch_video/demo_main.dart` and `REPO/tool/launch_video/record.mjs`, additive new scenes only;
- `LB/take-*`.

### 1.1 Snapshot

Copy the repo working tree to SNAP:

```sh
robocopy C:/Users/shahe/personal-projects/typed C:/Users/shahe/personal-projects/typed-loops-snap /E /XD build .dart_tool .git docs node_modules Pods .gradle /NFL /NDL
```

robocopy exit codes 0–7 mean success. If `flutter build web` later reports a missing asset folder, copy just that folder from REPO, then retry. Write `SNAP/SNAPSHOT.txt` containing the time and the output of `git -C REPO status --short`.

### 1.2 Scenes (edit the REPO copies, then copy both files to `SNAP/tool/launch_video/`)

Read the existing `?scene=money` code in `demo_main.dart` and the money mode in `record.mjs`, then mirror them. Existing scenes must not change.

**a. `?scene=loopsay` and record mode `loopsay`.** Same set-up as money: dark theme and the pinned demo day.
- Hold +, so the voice sheet listens.
- Speak with `typedSay` the memo `Grab 180, lunch 250, tawagan si Ate Joy bukas`, word by word, at the money mode's word pace.
- Stop when the result cards have popped in and settled, plus 1.0 s. **Do not tap Log.**
- Check the result shows exactly 2 expense cards (₱180 and ₱250) and 1 task card whose date reads tomorrow. If it doesn't, try memo B, `Grab 180, lunch 250, call Ate Joy bukas`, then memo C, `Call Ate Joy at 4, then 180 for Grab`. Use the first that gives at least 1 expense card and 1 task card. If none does, STOP and report each memo's on-screen result.

**b. Mode `money` as it is.** Re-record the existing money take against SNAP into `LB/take-money`. L2 uses its Home part, where the per-day figure rolls.
- If record.mjs fails on a label the app no longer shows (for example "UNTIL PAYDAY"), do not patch around it. Instead use `PROBE` mode to screenshot Home at 6:09 PM on the demo day (read record.mjs to see how PROBE's `d:h:m` values map to days) into `LB/take-home/`, and report that L2 will have no roll.

**c. `?scene=loopnote&raw=0|1` and record mode `loopnote`.** Read `lib/models/note_doc.dart`, `lib/widgets/rich_body.dart` and `lib/models/note.dart` in SNAP to learn how a rich note is stored. Seed one note titled `Groceries` and open it in the editor (dark theme).
- **raw=0, the formatted note:** a heading "Groceries"; bullets "eggs" and "gatas"; a checkbox "bayad Meralco", unchecked; the word "sale" highlighted in the line "pandesal, sale today".
- **raw=1, the same note as plain text lines:** `# Groceries`, `- eggs`, `- gatas`, `[ ] bayad Meralco`, `pandesal, sale today`.
- If raw=1 turns its markers into formatting on load, make the raw version a plain-text body that shows the markers literally. If that's impossible, STOP and report.
- Record 2.0 s of each into `LB/take-note-rich` and `LB/take-note-raw`.

### 1.3 Build, serve, record

```sh
cd SNAP && flutter build web --release -t tool/launch_video/demo_main.dart -o build/launch_video_web
python -m http.server 8766 -d SNAP/build/launch_video_web   # in the background
node REPO/tool/launch_video/record.mjs http://localhost:8766/ <LB/take-...> <mode>
```

Use port 8766, never 8765.

### 1.4 `take.json`, one per take folder

```json
{
  "fps": 30, "frames": N, "viewport": [412, 876], "dpr": 3,
  "memo": "...",
  "labels": [{ "text": "...", "first_frame": n, "box": [x, y, w, h] }],
  "marks": { "lit_done": n, "cards_settled": n, "roll_start": n, "roll_end": n }
}
```

- `labels` covers every semantics label with its first frame and its box in CSS px, using the record.mjs semantics lookup.
- `marks`:
  - `lit_done`: the last memo word is lit;
  - `cards_settled`: the result cards stop moving (no pixel change above 0.5% between consecutive frames for 6 frames);
  - `roll_start` and `roll_end`: the money take only.
- For L1, also list the boxes of the visible texts the chips will land on: each amount, each expense label, the task title and the task's date text. If semantics don't give a box, measure it from the frame pixels and mark it `"measured": true`.

### 1.5 Report

For each take: the folder, the frame count, the memo used, `marks`, the landing-text boxes, and one representative frame path.

---

## Role 2: Motion (Phase 1 engine with placeholders, then Phase 2 with the real takes)

**Goal:** `REPO/tool/launch_video/loops.mjs`, which renders a loop's frames and writes an events file.

**Writes only to:** `REPO/tool/launch_video/loops.mjs` and `LB/L1|L2|L3/`.

### 2.1 Interface

```
node tool/launch_video/loops.mjs <L1|L2|L3>              # all frames -> LB/<L>/frames/%05d.jpg, then a silent LB/<L>/video.mp4
ONLY=0,1.5,3 node tool/launch_video/loops.mjs <L>        # those seconds only -> LB/<L>/stills/
```

- Rendering uses Playwright and Chromium as `formats.mjs` does: a page at 1080×1920 with a `window.render(state)` function, one JPEG per frame, quality 92.
- **Also write:**
  - `LB/<L>/events.json`: `{"loop": L, "length": s, "frames": N, "snaps": [{"chip": i, "text": "...", "land": t}], "scatter": [{"chip": i, "leave": t}]}`, with times in seconds;
  - `LB/<L>/chips.jsonl`: one line per frame, `{"f": n, "boxes": [[x, y, w, h], ...]}`, giving each chip's box after the camera transform.

### 2.2 Screen layer

The screen shows a frame from the loop's take, chosen by the loop's time map below. Fit it with the `formats.mjs` logic.
- **Phase 1:** placeholders stand in for the takes:
  - L1: `docs/store-screenshots/screens/f2_listening_money.png`;
  - L2: `docs/store-screenshots/screens/home_609pm.png`;
  - L3: `docs/store-screenshots/screens/n_review.png`.
- Placeholder chip targets are the screen centre ± 120 px. Mark everything in the code with `// PLACEHOLDER`.
- **Phase 2:** use `LB/take-*` and the landing boxes from `take.json`. Map a box from CSS px to canvas coordinates through the same fit transform the screen image uses.

### 2.3 Per-loop scripts

Times are given in beats, b = the bed's `period` from `beats.json`.

#### L1 say-it (top-three, 16 beats)

**Chips** (stagger order 1→6, 70 ms apart):

| # | Text | Kind | Scatter centre (x, y) | Rotation | Lands on |
|---|---|---|---|---|---|
| 1 | `Grab` | neutral | 300, 640 | −6° | the ₱180 card's label |
| 2 | `₱180` | money | 770, 600 | 5° | the ₱180 card's amount |
| 3 | `lunch` | neutral | 250, 900 | 4° | the ₱250 card's label |
| 4 | `₱250` | money | 830, 870 | −5° | the ₱250 card's amount |
| 5 | `tawagan si Ate Joy` | task | 400, 1190 | −3° | the task title |
| 6 | `bukas` | date | 800, 1270 | 6° | the task's date text |

If Role 1 used memo B or C, the chip texts become the exact on-screen words of that memo's result. Chip text must always equal text the screen shows.

**Screen time map:**

| Beats | Screen shows |
|---|---|
| 0–3 | frame `lit_done`, held |
| 3–5 | take frames `lit_done`…`cards_settled`, linearly retimed |
| 5–11 | `cards_settled`, held |
| 11 | crossfade 0.3 s back to `lit_done` |
| 11–16 | `lit_done`, held |

**Events:**
- Snap starts at beat 3.
- Scatter back starts at beat 11.
- Camera: s = 1.00 at beat 4, 1.10 at beat 8, held to beat 10, 1.00 at beat 13.
- F = the centre of the union of all landing boxes, in canvas coordinates.

#### L2 per-day (all-done, 8 beats)

**Chips** (stagger order 1→3, 90 ms apart). Their texts are the exact strings of Home's money line in the take; read them from `take.json` labels.

| # | Text | Kind | Scatter centre (x, y) | Rotation | Lands on |
|---|---|---|---|---|---|
| 1 | the per-day figure, e.g. `₱1,228 a day` | money | 300, 700 | −5° | the per-day figure |
| 2 | the days-to-payday text, e.g. `4 days to payday` | neutral | 790, 760 | 4° | that text |
| 3 | the left amount, e.g. `₱4,910 left` | money | 760, 1200 | −4° | that text |

**Screen time map:**

| Beats | Screen shows |
|---|---|
| 0–2 | `roll_start`, held |
| 2–4 | `roll_start`…`roll_end`, retimed |
| 4–6 | `roll_end`, held |
| 6 | crossfade 0.3 s back to `roll_start` |
| 6–8 | `roll_start`, held |

If the take has no roll (PROBE fallback), hold the single Home frame all the way through.

**Events:**
- Snap at beat 2.
- Scatter back at beat 6.
- Camera: 1.00 at beat 2.5, 1.10 at beat 4.5, held to 5.5, 1.00 at beat 7.
- F = the money line's box centre.

#### L3 rich-note (checked-off, 12 beats)

**Chips** (stagger order 1→4, 80 ms apart):

| # | Text | Kind | Scatter centre (x, y) | Rotation | Lands on |
|---|---|---|---|---|---|
| 1 | `# Groceries` | neutral | 330, 620 | −5° | the heading |
| 2 | `- eggs` | neutral | 800, 720 | 5° | the "eggs" bullet |
| 3 | `- gatas` | neutral | 260, 1080 | 3° | the "gatas" bullet |
| 4 | `[ ] bayad Meralco` | task | 760, 1250 | −4° | the checkbox line |

**Screen time map:**

| Beats | Screen shows |
|---|---|
| 0–4 | the raw take, held |
| 4 | crossfade raw → rich over 0.25 s |
| 4–9 | the rich take |
| 9 | crossfade rich → raw over 0.25 s |
| 9–12 | the raw take, held |

**Events:**
- Snap at beat 3.
- Scatter back at beat 9.
- Camera: 1.00 at beat 4, 1.10 at beat 7, held to 8, 1.00 at beat 10.5.
- F = the centre of the union of the landing boxes.

### 2.4 Phase 1 deliverable

Placeholder stills only, then STOP:
- run `ONLY=` at beats 0, 3.2, 4, 8 and 12 (in seconds) for L1;
- and at 0, 2.3, 4.5 and 7 for L2 and L3.

Report the still paths and the maximum chip excursion outside the safe area, which must be 0.

### 2.5 Phase 2

Wait until Opus says "Phase 2". Then:
1. swap in the real takes and boxes;
2. run the same stills and STOP for review;
3. after "render", run full renders for all three loops (silent `video.mp4`).

---

## Role 3: Sound (Phase 3, after the full renders)

**Goal:** `REPO/tool/launch_video/loop_sound.py <L>`, which builds the loop's audio and the final 9:16 and 1:1 MP4s.

**Writes only to:** `loop_sound.py`, `LB/<L>/audio*`, `LB/<L>/timeline.json` and the outputs folder.

### Music

Take a segment of exactly the loop's beats from the bed WAV:
1. start at `beat + k·period`, where k is in [16, 32, 48, 64];
2. pick the k whose segment has the lowest standard deviation of 0.5 s RMS, and which has no stop-time, meaning no 0.5 s window more than 12 dB below the segment median;
3. report the k you chose.

Level: the music's RMS sits at −21 dB before mastering. Apply a 20 ms fade-in at the start and a 20 ms fade-out at the end so the loop seam doesn't click.

### Sound effects

From `docs/launch-video/audio/sfx/`:

| Event | Sample | Level | Notes |
|---|---|---|---|
| Each `snaps[i].land` | `pop-1` | −16 dB | rate cycles 0.96, 1.00, 1.04, 1.08; pan (x − 540) / 540 × 0.4 |
| L1 and L2: the first `scatter` time | `whoosh-soft` | −22 dB | |
| L3: the raw → rich crossfade time | `swish` | −22 dB | |

### Mixing

- Reuse `tool/launch_video/mix.py` functions by importing them if it has a reusable sample loader and master function. Otherwise write a numpy mixer here, with pyloudnorm for loudness.
- Master to −14 LUFS integrated and −1.5 dBTP.
- Also write the stems `LB/<L>/audio.music.wav` and `LB/<L>/audio.sfx.wav`, and a `timeline.json` whose `sfx` entries use the `{type:'sample', name, at, db}` shape. That makes `cue_check.py` work:

  ```
  python -E tool/launch_video/cue_check.py LB/<L>/timeline.json LB/<L>/audio.wav
  ```

- Any MASKED pop: raise it 3 dB, up to −12 dB, and re-check. Report what's left.

### Muxing

Combine `LB/<L>/video.mp4` with `audio.wav` into the 9:16 output, then crop the 1:1 output with `crop=1080:1080:0:420`, using the encoding settings from the shared spec.

### Report

For each loop: k, LUFS, true peak, the cue_check summary and the two output paths.

---

## Role 4: QA (Phase 3, read-only, after Role 3)

**Writes only to:** `LB/qa/` (a report and contact sheets). Change nothing else.

Check each loop:
1. **Length:** frames = round(length × 30). The duration of both MP4s matches to within 1 frame.
2. **Seam:** the mean absolute pixel difference between the last frame and frame 0 must be ≤ 2 × the median difference between consecutive frames.
3. **Safe area:** every box in `chips.jsonl` sits within x 60–1020 and y 460–1460.
4. **Text truth:** every chip text in `events.json` equals a label text in that loop's `take.json`, or for L3 a raw-note line.
5. **Square:** decode the 1:1 file and confirm it is 1080×1080. Spot-check that the chips are not cut, using 6 frames per loop.
6. **Audio:**
   - integrated −14 ± 0.5 LUFS;
   - true peak ≤ −1.0;
   - the sample jump at the loop seam (last sample vs first) < 0.05 full scale;
   - cue_check shows no MASKED cue.
7. **Contact sheets:** one per loop, at 2 fps, for 9:16 and for 1:1: `LB/qa/<L>-916.jpg` and `LB/qa/<L>-11.jpg`.

Report every number, and PASS or FAIL per check.

---

## Order and gates (Opus)

1. **Phase 1:** Roles 1 and 2 run in parallel. Gate 1: Opus reviews the takes, the `take.json` files and the placeholder stills.
2. **Phase 2:** Role 2 swaps in the real takes and renders stills. Gate 2: Opus reviews, then **shows the user the stills** before any full render.
3. **Phase 2b:** Role 2 renders all frames.
4. **Phase 3:** Role 3 makes the sound and the outputs, then Role 4 runs QA. Gate 3: Opus reviews the QA report and the contact sheets, then publishes a phone artifact "Typed loops" with the six MP4s.

---

## Agent names

| Role | Name |
|---|---|
| Role 1, Recorder | **Rhea** |
| Role 2, Motion | **Milo** |
| Role 3, Sound | **Sonny** |
| Role 4, QA | **Quinn** |

## Revision 1 (2026-12-20, after Gate 2; approved by the user)

### R1.1 Rhea (Recorder)

Rhea writes only to `LB/take-*`, `demo_main.dart`, `record.mjs` and SNAP, the same as before.

**L1.** In `LB/take-say`, find the **earliest frame showing Home with no dim and no sheet**, before + is held. Report it as `home_clean`. Add it to `take.json` `marks`.

**L2.** In `LB/take-money`, find the **earliest clean Home frame before the memo**: no dim and no sheet. The money line should read about "₱1,370 a day" and the spent line "₱160 spent · Coffee". Add it to `marks` as `home_before`.

Measure these boxes in CSS px (semantics, or pixels with `"measured": true`) in **both** `home_before` and frame 300:
- the money line's per-day figure;
- the money line's second line;
- the spent line, "₱… spent · …".

Write them to `take.json` as `l2_boxes: {before: {...}, after: {...}}`.

**L3.** Re-seed the `loopnote` note so it fills about 70% of the screen, then re-record `take-note-rich` and `take-note-raw` (2.0 s each). The rich version:

```
# Groceries
- eggs
- gatas
- pandesal
- kape
pandesal, sale today        ("sale" highlighted)
# Bayarin
[ ] bayad Meralco
[x] load ni Mama            (checked)
[ ] tuition, due Friday
```

The raw version is the same lines as plain text with their markers literally, using `[ ]` and `[x]`.

Update `take.json` with the semantics box and ink box of every line, in both takes. Report the representative frames.

### R1.2 Milo (Motion), after Rhea

**L1.**
- The screen holds `home_clean` from beat 0 to the first chip landing.
- Then it crossfades over 0.2 s to frame 170. At beat 11 it crossfades back to `home_clean`.
- The chips and their targets are unchanged.

**L2.** The new script:

| # | Text | Kind | Scatter centre (x, y) | Rotation | Lands on |
|---|---|---|---|---|---|
| 1 | `₱180 Grab` | money | 300, 640 | −5° | the after-frame spent line |
| 2 | `₱250 Lunch` | money | 790, 700 | 4° | the after-frame spent line |
| 3 | `₱140 Kape` | money | 330, 1230 | −4° | the after-frame per-day figure |

- Stagger 1→3, 90 ms apart.
- Screen:
  - hold `home_before` from beat 0 to the first landing;
  - crossfade over 0.25 s to frame 300;
  - hold to beat 6;
  - crossfade back to `home_before`.
- Camera: 1.00 at beat 2.5, 1.10 at beat 4.5, held to 5.5, 1.00 at beat 7. F = the after-frame money line centre.
- The landing scale is set by width, as now.
- Text truth for L2: every word and number in a chip must appear in `take-money` labels, which include the memo transcript "Paid 180 for Grab, then lunch 250, then kape 140".

**L3.** Use the new takes and the new chips:

| # | Text | Kind | Scatter centre (x, y) | Rotation | Lands on |
|---|---|---|---|---|---|
| 1 | `# Groceries` | neutral | 320, 600 | −5° | the Groceries heading |
| 2 | `- pandesal` | neutral | 800, 700 | 5° | the pandesal bullet |
| 3 | `# Bayarin` | neutral | 270, 1100 | 3° | the Bayarin heading |
| 4 | `[x] load ni Mama` | task | 760, 1250 | −4° | the checked line |

- Stagger 1→4, 80 ms apart.
- Camera F = the centre of the union of the landing boxes.

**Then, for all three loops:**
1. Run the stills (L1: 0, 1.9, 2.4, 4.3, 7.0; L2: 0, 1.8, 2.4, 3.6, 5.5; L3: 0, 2.0, 2.6, 4.6). Excursion must be 0.
2. Write `stills/sheet.jpg` per loop.
3. Then full-render all three: frames and the silent `video.mp4`.
4. Report.

### R1.3 Sonny (Sound), then Quinn (QA)

These run as Role 3 and Role 4 above, unchanged. Quinn's text-truth check uses the L2 rule from R1.2.

## Revision 2 (2026-12-20; approved by the user): Checked Off on all three, "typed." logo at both ends

Global rules, paths (`B`, `LB`, `OUTD`) and the shared spec above still apply unless this section says otherwise. `b` below = one beat of Checked Off = `BEATS['checked-off'].period` (0.57170 s, 104.95 bpm). Every loop is now **16 beats = 9.147 s → N = Math.round(16·b·30) = 274 frames**.

### R2.1 Milo (Motion): `tool/launch_video/loops.mjs` only

1. **Bed and length.** In `DEF`, set `bed: 'checked-off'` and `beats: 16` for L1, L2 and L3. `P`, `LEN`, `N`, `FLOAT_P` keep being derived exactly as now.
2. **One shared beat timeline** for all three loops (replace each loop's values):
   - `snapB: 3.5`, `scatterB: 11`, `cam: [[4.5, 1], [8, 1.1], [10, 1.1], [12.5, 1]]`.
   - Chips, stagger, targets, kinds, rotations, F: unchanged.
   - Screens: L1 crossfades back at `11*b` (as now); **L2 changes from `6*b` to `11*b`**; L3 keeps `ev.firstLeave - 0.12`.
3. **Logo layer.** Add `<div id="logo">` as a sibling **after** `#stage` (not inside it, so the camera never moves it): absolutely centred on (540, 960), text `typed<span>.</span>`, `font: 600 200px/1 Outfit, sans-serif`, `letter-spacing: -.02em`, colour `#1A242E`, the span `#CC4D3C`. Add Outfit 600 to the Google Fonts link. No icon, no tagline, no CTA, no Gamatek. Centre it by its ink: measure the rendered box once after fonts load and place it so the box centre is (540, 960) ± 2 px.
4. **Intro/outro wrapper.** Wrap `#stage` in `<div id="intro">` with `transform-origin: 540px 960px`, `transform: scale(si)`, `opacity: oi`. The camera transform stays on `#stage`.
5. **Curves** (t in seconds, `u(t, a, d) = clamp((t - a)/d)`):

   | Range | Logo | Phone + chips (`#intro`) |
   |---|---|---|
   | 0 → 0.5b | opacity 1, scale 1 | opacity 0 |
   | 0.5b → 1.0b | opacity `1 - easeIO(u(t, .5b, .5b))`, scale `1 - 0.04*easeIO(...)` | — |
   | 0.7b → 1.5b | — | opacity `easeOut(u(t, .7b, .8b))`, scale `0.94 + 0.06*easeOut(...)` |
   | 1.5b → 14.5b | opacity 0 | opacity 1, scale 1 |
   | 14.5b → 15.2b | — | opacity `1 - easeIO(u(t, 14.5b, .7b))`, scale `1 - 0.06*easeIO(...)` |
   | 14.9b → end | opacity `easeOut(u(t, 14.9b, 0.2))`; scale = a spring (`SPRING.snap`, z 0.8, k 380, stepped with the existing `stepSpring`) from 1.06 at 14.9b toward 1, held at 1 before 14.9b | — |
   | end | opacity 1, scale 1 (the spring must be within 0.002 of 1 by frame N−1; assert it) | opacity 0 |

   Frame 0 and frame N−1 must both show only the logo on white. Assert: at frames 0 and N−1, `oi === 0`, logo opacity 1, logo scale 1 ± 0.002.
6. **chips.jsonl boxes** must include the `#intro` scale: a point p after the camera becomes `540 + si*(p.x - 540)`, `960 + si*(p.y - 960)`. Keep `pageVsAnalyticBoxDiffPx` ≤ 1 (the page check already compares; use the composed transform in both). Chip opacity in the frame is chip `o` × `oi` (the wrapper does it; nothing to change in the chip state).
7. **events.json**: add `"logo": {"outStart": 0.5b, "outEnd": 1.0b, "phoneIn": [0.7b, 1.5b], "phoneOut": [14.5b, 15.2b], "inStart": 14.9b}` in seconds (4 decimals), plus `"firstLand"` and `"firstLeave"`.
8. **Run.** Stills for each loop at `0, 0.45, 0.75, 1.2, 2.3, 5.0, 8.3, 8.6, 9.1` s (`ONLY=…`), check the sheet, excursion must be 0. Then full renders of L1, L2, L3. Report per loop: frames (must be 274), firstLand, snaps, scatter, logo times, maxExcursion, pageVsAnalyticBoxDiffPx, and the sheet paths.

### R2.2 Sonny (Sound): `tool/launch_video/loop_sound.py` only, after Milo

1. `KEY` = `'checked-off'` for all three.
2. **Exact 16 beats.** Load the segment with duration `16*period` (not `LEN`), then resample it to exactly `N` samples with `np.interp` per channel (a 0.15 % stretch, inaudible). k stays chosen from 16/32/48/64 by the existing rule.
3. Pops: start every `pop-1` at `duck: 4` (all loops; the bed is plucked strings and woodblock in the same band). The existing masking loop may raise it to 8.
4. Transition cues (replace the current whoosh/swish lines):
   - L1, L2: `whoosh-soft` at `min(leave) - 0.12`, −22 dB (as now).
   - L3: `swish` at `events.firstLand`, −22 dB (was a hard-coded 1.9).
   - All: `swoosh-in` at `events.logo.inStart - 0.05`, −24 dB. If the sample runs past `LEN`, trim it with a 30 ms fade-out ending at `LEN`; report its length.
5. Master as now (−14 LUFS, TP ≤ −1.5, 10 ms edge fades). Write the same six outputs to `OUTD` with the same names (overwrite). Report per loop: k, music start, LUFS, TP, masked count, seam jump, MP4 durations.

### R2.3 Quinn (QA): read-only, after Sonny

Re-run `LB/qa/qa.py` for L1, L2, L3 with these changes (edit only files in `LB/qa/`):
- Length: expect 274 frames, 9.133 s ± 0.04 in both MP4s.
- Seam: last vs first frame must be ≤ 2 × median (now strict; the logo bookends should make it ≈ 0).
- New check **Logo**: in frames 0 and 273 the only non-white pixels are inside a box centred on (540, 960) no wider than 800 px and no taller than 260 px; it contains `#CC4D3C`-ish pixels (R > 180, G < 110, B < 100) to the right of the darker ink.
- Safe area, text truth, square crop, loudness, cue_check as before.
- Rebuild the contact sheets and `report.md`. Report PASS/FAIL per check per loop, with numbers.

### R2.4 Pia (Page): the "Typed loops" artifact, after Quinn

- Artifact slug `8c67123c-3bfa-4ec1-8115-a5aca7768201`, read mode `owner`. Source folder: the session scratchpad `loops-page/` (index.html, v/*.mp4, v/*.jpg posters).
- Copy the six new MP4s from `OUTD` into `loops-page/v/` (same names). Posters `v/<L>-<name>.jpg`: the 9:16 frame at 5.0 s, 540 px wide.
- index.html text: every length reads `9.1 s`; the intro says each loop opens and closes on the **typed.** wordmark; the notes say the music is *Checked Off* on all three and each loop is exactly four bars (16 beats). Change nothing else on the page.
- Check the live version with get_artifact first (an earlier publish may have half-run). Then publish_files with every changed file, `base_version` = the live version. Report the new version id.

## Revision 3 (2026-12-20; asked by the user): the song's ending under the outro

Measured on `Checked Off.wav` (b = 0.57170 s, grid beat 0 = 9.1103 s): the song's **final chord hits at 62.90 s = grid beat 94** (+0.05 s late on the grid), sustains ~1 s, and decays below −40 dB by ~64.3 s; silence after 65.1 s. Goal: that final chord lands as the logo settles and rings under the logo hold; the loop restarts after it. Still 16 beats, 274 frames, all three loops.

### R3.1 Milo: `loops.mjs` only
Move only the outro (the intro, snaps, scatter, camera and screens are unchanged):
- `#intro` phone out: **13.5b → 14.2b** (was 14.5b → 15.2b), same curve.
- Logo in: `inStart` = **13.85b** (was 14.9b), same opacity fade (0.2 s) and spring; it holds at opacity 1, scale 1 from there to the end.
- Update `events.json` `logo` accordingly. Same assertions as R2 (frames 0 and N−1 logo-only, scale 1 ± 0.002, N = 274, excursion 0).
- Stills at `0, 0.75, 5.0, 7.4, 7.8, 8.05, 8.6, 9.1` s per loop; then full renders of L1, L2, L3.

### R3.2 Sonny: `loop_sound.py` only, after Milo
- Music segment: **fixed k = 80** (start = `beat + 80*period` ≈ 54.846 s), 16 beats to grid beat 96 (≈ 63.993 s); no k search. The final chord then lands at ≈ 14b + 0.05 s ≈ 8.05 s. Keep the exact-16-beats resample.
- Edge fades on the music: 20 ms fade-in (as now); **fade-out over the last 0.30 s** (it is the chord's ring-out; replaces the 20 ms fade-out).
- Remove the `swoosh-in` cue (the final chord is the logo's sound). Keep pops (duck 4 start) and the whoosh-soft / swish cues.
- Report the music level in the last 0.30 s before the fade, the measured onset of the final chord in the loop (seconds), LUFS, TP, masked count, seam jump, MP4 durations. If grid beat 80 starts in a stop-time or a quiet gap (0.5 s RMS > 12 dB below the segment median), STOP and report.

### R3.3 Quinn: rerun R2.3's checks unchanged; add one line per loop with the final chord's onset (from audio.music.wav, largest energy rise in 7.5–8.6 s) and the logo opacity at that frame (from events.json timing).

### R3.4 Pia: republish as R2.4 (copy the six MP4s and posters again; the page text gains one sentence in the notes: "The loop ends on the song's final chord as the wordmark lands."). Label "Song ending on the outro".
