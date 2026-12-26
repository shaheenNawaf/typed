# Runbook: X (Twitter) loops, and L5 "on-device"

**Asked for (2026-12-23):** (1) another set of the looped videos with no soundtrack and "typed." at the top centre, made for X; (2) a new video about the on-device LLM that needs no internet.

**Owner:** Opus plans and reviews. Sonnet agents do the work. The global rules in RUNBOOK-loops.md apply: no git add, commit, stash or checkout; no edits in `lib/`, `test/`, `integration_test/` or `docs/store-screenshots/`; existing scripts and modes must render exactly as before; stop after the same error twice.

Paths: `REPO` = `C:/Users/shahe/personal-projects/typed`, `SNAP` = `C:/Users/shahe/personal-projects/typed-loops-snap`, `LB` = `REPO/build/launch_video/loops`.

---

## X1. The X set (Milo)

Remake L1, L2, L3 and L4 for X. Same takes, same chips and card lifts, new framing and timing. L5 joins later.

**Canvas:** 1080×1080, 30 fps, white, composed for the square (not a crop of the 9:16). No audio track at all.

**Wordmark:** "typed." in every frame, never moving or fading. Outfit 600, 64 px, letter-spacing -.02em, `#1A242E` with the period in `#CC4D3C`. Its ink is centred at x 540, y 92. The big centre logo at the start and end is gone, because this replaces it.

**Nothing touches the wordmark.** Keep y 0–160 clear of phone, chips and lifted cards, camera move included.
- **L2 and L3:** the action is in the phone's upper half. The phone's top edge sits below y 170, and its lower part runs off the bottom of the canvas.
- **L1 and L4:** the action is in the sheet at the bottom of the phone. The phone's bottom edge is visible, and its upper part fades to white between about y 160 and y 250. The fade must look clean, with no muddy grey band and no hard line. The sheet, its words and its cards sit fully below the fade.

**Size:** text that carries the story (typed words, card titles, amounts, chips) is at least 30 px tall type on the 1080 canvas, so it reads on a phone. Zoom in further if needed; the phone's sides may run past the canvas, but nothing that carries the story may be cut.

**Loop:** the last frame flows into the first with no blank and no logo moment. Frame 0 is what people see before it plays, so it must already show the phone and be worth looking at.
- **L1 to L3:** chips floating → snap → result holds → scatter back to the frame 0 positions. About 7 s. The first snap starts within 1.0 s. The settled result holds at least 2.0 s.
- **L4:** four typed lines, cut to cut, with the camera still. Line 4 cuts straight to line 1. Each settled result holds at least 0.9 s, and line 4 at least 1.4 s. Do not enter take 4's save. For frame 0, use the first line partly typed or line 4's finished result, whichever loops cleanly.

There is no music, so no beat grid: choose the timing for reading.

**Script:** new file `REPO/tool/launch_video/x_loops.mjs <L1|L2|L3|L4>`, copying what it needs from `loops.mjs` and `loop_sheet.mjs`. Support `ONLY=` stills as they do. Work folder `LB/x/<L>/`.

**Gate:** do stills first. For each loop, make frame 0, mid-snap or mid-typing, settled, and the last frame, and put all four loops on one sheet `LB/x/stills.jpg`. Stop and report. Full renders come after Opus reviews them.

**Final files:** `REPO/docs/launch-video/renders/v3/x/typed-x-{L1-say-it,L2-per-day,L3-rich-note,L4-type-anything}.mp4`, libx264 `-preset slow -crf 17`, yuv420p, `+faststart`, `-an`.

### X1.1 Decisions after the stills (2026-12-23). These replace X1 where they differ.

- **No fade anywhere.** L1 and L4 end the phone with the rounded cut at y 186, as in Milo's `CUT=1` stills. Make it the default for them.
- **L1:** the 2.0x framing. The sheet's button row may run off the canvas.
- **L4:** as in the cut stills, starting on line 4's finished result.
- **L2 and L3:** show the phone's real top edge, as in the `-alt` stills. Text there may go down to 24 px.
  - **L2:** about 1.8x, so the "₱730 spent" line has at least 60 px of phone below it. When the result settles, lift the "₱1,228 a day" card the way L4 lifts its cards (1.07), so the change is easy to notice. It goes back down before the chips scatter.
  - **L3:** as in its `-alt` still, 1.65x to 1.7x.
- Floating chips stay clear of the wordmark and inside the canvas. Where a chip would sit on the phone's edge, move it fully on or clearly off.

Then do the full renders of all four into the final paths, plus `events.json` for each.

---

## L5. On-device model, no internet

### Facts, checked 2026-12-23. Claim nothing beyond these.

- "Smarter voice memos" is an optional setting. It downloads a 444 MB model once; after that it runs on the phone's own processor. Android only.
- The words are heard by the phone's own speech recogniser, on the device. The app refuses to use a cloud one.
- The model shapes tasks and notes. It does not handle money or typed lines.
- **Never say or imply:** that it is fast or instant, that it works with no download, that it handles expenses, or that it works on every phone.

### The memo and the real output

Memo: `we're out of cat food, I still haven't booked the flight home, probably do that tonight, and the sink is leaking again`

- **Without the model** (the app's rules) it is one note holding the whole sentence.
- **With the model** it is a to-do list: `Buy cat food`, `Book the flight home` (tonight), `Fix the leaking sink`.

The model's raw answer, from the shipped file `voice-shaper-v3.gguf` with the app's own prompt and grammar, greedy:

```json
{"kind": "todo", "title": "To-do", "tasks": [{"text": "Buy cat food", "when": ""}, {"text": "Book the flight home", "when": "tonight"}, {"text": "Fix the leaking sink", "when": ""}], "note": ""}
```

The browser build cannot run the model, so the demo replays this answer through the app's own `draftFromModelJson`. Never change a word of it.

### L5.1 Rhea: the take

1. Check that `SNAP/lib` still matches `REPO/lib`. If not, sync it and say what changed.
2. In the REPO copy of `demo_main.dart`, add `?scene=loopllm`: the same set-up as `loopsay`, plus `VoiceMemo.refine` set to wait 1.4 s and then return `draftFromModelJson(<the JSON above>, transcript, now: <the pinned demo time>)`. Add a comment saying the answer is the shipped model's real output, replayed. In `record.mjs`, add mode `loopllm`: open the voice sheet, say the memo word by word at the `loopsay` pace, stop, and record through the rules draft with "Refining…", the change to three tasks with "Shaped on this device", and 2.0 s after it settles. Do not save. Copy both files to SNAP.
3. Build and record into `LB/take-llm/`, with `take.json` marks: first word, last word, review opens, refining seen, refined, settled. Boxes, in css px: the sheet, the words, the note block before, each task row after, "Refining…", "Shaped on this device", the "On this phone" badge.
4. Make a contact sheet `LB/sheet-llm.jpg` with one clear frame per state.

Report what the screen really shows in each state, word for word, including anything ugly (a cut-off title, an odd date). If the three tasks or "Shaped on this device" don't appear, stop and say so.

### L5.2 Milo: composition (stills first)

New script `tool/launch_video/loop_llm.mjs`, from `loop_sheet.mjs`. Work folder `LB/L5/`. Take: `LB/take-llm/` (Rhea's marks: first word f59, last word f270, review f305, refined f345, settled f359, end f418).

**Length:** 20 beats of Checked Off (b = 0.57170 s), N = 343 frames, 11.43 s. Logo at both ends as in L1 to L4; the end logo returns at beat 17.85, the same distance from the end as in the 16-beat loops.

| Beats | What is on screen |
|---|---|
| 0.7 to 1.5 | The phone comes in on the listening sheet. The status bar shows the airplane icon in place of the signal bars, for the whole reel. |
| 1.0 | The pill "Airplane mode: On" pops in above the sheet (white pill, `airplanemode_active` icon, same style as format E's). It must sit clear of all app text. It leaves at beat 8.5. |
| 1.5 to 7 | The memo is spoken: take frames 59 to 270, sped up evenly to fit. |
| 7 to 8.5 | The full sentence holds. The app's own "On this phone" badge lifts, the way the cards lift in L4. |
| 8.5 | Hard cut to the draft, at a take frame after 310 (f304 to f309 show two screens on top of each other: never use them). |
| 8.5 to 11 | The draft: one block of text, with "Refining…" turning. |
| 11 | The model's result, from take f346 at 1x, so the rows pop in as they do in the app. Do not show f345, the empty tall sheet. |
| 11.9 to 17.3 | The three tasks hold. "Shaped on this device" lifts once they have settled. |
| 17.3 | Pull back and leave, as in the other loops. |

**Framing:** the sheet grows a lot between the states, so aim the camera per state: the words, then the block with "Refining…", then the tabs row down to the third task. The bottom of the result sheet (Add a task, Save to, the buttons) may leave the frame. Move the camera with the state changes, never while the user needs to read. Every story text must be inside the 1:1 crop (y 420 to 1500). Rhea's box for the result sheet's top is wrong; it is near css y 244.

**The one text cut-off on screen**, the draft's title ("…haven't boc"), is how the app looks. Keep it on screen, but don't lift or highlight it.

**No other text.** No speed claim, no "instant", no timer.

**X version:** the same story in `x_loops.mjs L5`, under X1's rules (square, silent, fixed wordmark, no logo ends, last frame flows into the first). Final file `typed-x-L5-on-device.mp4`.

**Gate:** stills of both versions on one sheet, `LB/L5/stills.jpg`: airplane pill with a few words spoken, full sentence with the badge lifted, draft refining, tasks popping in, settled result. Then stop and report. The user sees these before the full build.

### L5.3 Milo: full build

The stills are accepted, with these changes:

- **The airplane pill stays to the end.** It is the point of the video, so it must be on screen with the result. It moves with the state changes (same spring as the lifts), never during a hold.
  - 9:16: above the sheet in every state, clear of the app's text in the sheet and inside the 1:1 crop. On the result, that is over the dimmed Home just above the sheet. It leaves with the phone.
  - X square: on the result there is no room above the sheet, so it sits at the bottom centre and covers the half-cut "Add a task" row completely. It is there on frame 0 too.
- "Shaped on this device", once lifted, turns from grey to the app's light text colour (`#E8EAEC`), so it can be read at phone size. Same words, same font.
- Everything else as in the stills, including the lift sizes, take frames 59 to 278 for the speech, and the 9.2 s X version.

Output: `LB/L5/video.mp4` (9:16, silent, 343 frames) with `events.json` (cuts, lifts, pill moves, first and last word), and `docs/launch-video/renders/v3/x/typed-x-L5-on-device.mp4`.

### L5.3b Milo: the X square, one fix (2026-12-23)

The 9:16 is accepted as rendered. In the X square only:

- **The pill never travels over text.** It changes place exactly on each cut, in one frame, with no slide. A small settle (scale 1.04 to 1.00) after the cut is fine.
- **On the result, the pill sits on the title row**, in the empty space to the right of "To-do — Dec 11", its right edge level with the task cards' right edge, at its normal width. The wide bar at the bottom goes. It must not touch the title, "Shaped on this device" (lifted) or the first task card.
- **Result framing:** move the view up so the canvas ends just below the third task card (about css y 668). Then the "Add a task" row is outside the frame, and a little of the dimmed Home may show above the sheet.
- Frame 0 and the last frame keep matching.

### L5.4 Sonny: sound for the 9:16

New `tool/launch_video/loop_llm_sound.py`, from `loop_sheet_sound.py`. Checked Off, 20 beats, with the final chord landing with the end logo as in L1 to L4. `pop-1` when the pill arrives, when each of the three tasks pops in, and when each of the two labels lifts; ducks at most 6 dB, and at most 4 dB for pops closer than 0.4 s. No voice and no typing sounds. -14 LUFS, true peak at most -1.0 on the MP4s. Files: `docs/launch-video/renders/v3/loops/typed-loop-L5-on-device-{916,11}.mp4`.

### L5.5 Quinn

T4-style checks on all three L5 files, plus: every word of the memo and the three tasks matches the L5 spec exactly; the airplane pill is on screen whenever a result or draft is; no frame from f304 to f309 or f345 of the take is used; nothing claims speed, expenses, or "no download".

### Q-X Quinn: the X set

On the four finished files in `docs/launch-video/renders/v3/x/`: 1080x1080, 30 fps, no audio stream; the wordmark identical in every frame and nothing within 40 px of it; the loop seam (last frame into first) not visible; settled holds as in X1; spelling, amounts and dates right; no doubled text during holds; chips never cut by the canvas; the phone's rounded cut clean at both corners.

### Library (Pia)

QA passed on 2026-12-23. Accepted as is: on the 9:16, the pill starts moving 7 frames before each cut (it touches no text).

In the "Typed video library" artifact (slug `5f0854e7-53b2-4f00-a876-293e1d38164a`, expected live version `1797996481-c9bf`, owner-only):

1. **Phase 5:** add card `p5-5`, "On-device" , after L4, with the 9:16 and 1:1 `typed-loop-L5-on-device-*` files. Description: `Said in airplane mode. The model on the phone turns it into three tasks.` Status: `New · Dec 23`. Poster at 8.5 s.
2. **New last phase, "For X":** summary `Silent, square, and looping, with typed. at the top.` Cards `x-1` to `x-5`: "Say it", "Per day", "Rich note", "Type anything", "On-device", from `renders/v3/x/typed-x-L1` to `L5`. Square only, so no 9:16 switch. They have no sound, so any label or control on the card must not suggest there is some. Poster: frame 0.
3. Correct what is out of date on the page: Phase 5's summary says chips snap into the app, which is not true of L4 and L5. Use: `Short loops with the real app, set to Checked Off.` The heading date becomes Dec 23.
4. Existing cards, their ids and the user's saved picks stay untouched.

---

## X2. The X set in 9:16 (user, 2026-12-23: "For X: keep a 9:16 version")

The square set stays. Make a 9:16 version of all five: L1 to L5, 1080×1920, silent, no audio track, same stories, takes, timings, frame counts and loop as the square ones. Composed for the tall canvas, not the square with white bars.

- **Wordmark:** the same "typed.", fixed in every frame, ink centred at x 540, y 210, 84 px. It sits lower than in the square because the app's own buttons cover the top of a full-screen video. Nothing comes within 50 px of it.
- **Phone:** starts below y 320 and is at least 2.0x (sheet text at least 30 px). Use the extra height to show more of the phone, not to leave empty white.
  - **L1, L4, L5:** the rounded cut at the top (as in the square), and the phone's real bottom edge visible at about y 1800.
  - **L2, L3:** the phone's real top edge, with its lower part running off the bottom of the canvas.
- **Keep the story out of the player's way:** no typed words, cards, chips, pill or lifted labels below y 1600. Where a sheet's button row falls lower than that, it is fine.
- **L5:** the airplane pill is above the sheet in every state, clear of all app text, and changes place only on the cuts. Zoom out as far as needed so the result fits with the pill above it, but keep task titles at 30 px or more.
- **Chips at rest** (L1, L2, L3): the same rule as the square's fix. They cover nothing people read on frame 0.

Script: extend `x_loops.mjs` and `loop_llm.mjs` with a `TALL=1` switch. Without it, both must render exactly as now. Work folders `LB/x916/<L>/`.

Files: `docs/launch-video/renders/v3/x/typed-x-{L1-say-it,L2-per-day,L3-rich-note,L4-type-anything,L5-on-device}-916.mp4`. The square files keep their names and are not re-rendered.

**Gate:** stills of all five on one sheet, `LB/x916/stills.jpg` (frame 0, mid, settled). Then stop for Opus.

### X2.1 After QA (2026-12-23)

L1 to L4 vertical passed. L5's top cut sliced the date strip on frame 0. It is re-rendered at about 2.2x with the cut just above the result sheet, and the pill on the title row as in the square.

### X2.2 Library (Pia)

On the library page, cards `x-1` to `x-5` get the vertical file next to the square one, using the page's own 9:16 / 1:1 switch, with 9:16 shown first as on the other cards. Still silent. Phase summary: `Silent and looping, with typed. at the top. Vertical and square.`

