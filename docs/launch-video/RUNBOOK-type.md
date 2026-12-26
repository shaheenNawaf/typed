# Runbook: loop L4 "type anything"

**Owner:** Opus plans and reviews. Sonnet 5.5 agents (medium effort) do the work: Rhea, then Milo, then Sonny, then Quinn, then Pia. Each starts only when Opus says the one before has passed.

**Idea:** the + → Task box sorts a typed line by itself. Three lines are typed into the real app, one after the other. The last line turns into two things at once.

**Approved by the user on 2026-12-23** ("Just do it").

## Rules for every agent

- Repo = `C:/Users/shahe/personal-projects/typed`. Snapshot (`SNAP`) = `C:/Users/shahe/personal-projects/typed-loops-snap`. Run commands from the repo unless told otherwise.
- Never run git add, commit, stash or checkout. Never edit `lib/`, `test/`, `integration_test/`, `pubspec.*`, `android/` or `ios/` in the repo. Never write to `docs/store-screenshots/`.
- Never overwrite existing takes or renders. Write only to the paths your role names. No unscoped globs over folders with finished videos.
- Don't kill processes you didn't start. Ports 4444 and 8766 are in use.
- The screen in the phone is always the real app. Chips are designed flair on top. **No "AI" claim anywhere**: typed sorting is written rules, not the model.
- If the same step fails twice, stop and report. Report exact numbers and paths, and failures as failures.

`b` = one beat of Checked Off = `beats.json['checked-off'].period` (0.57170 s). The loop is 16 beats, N = 274 frames at 30 fps, like L1–L3.

## T1. Rhea (Recorder)

**Write:** `SNAP/`, `tool/launch_video/demo_main.dart`, `tool/launch_video/record.mjs` (additive only), `build/launch_video/loops/take-type-{1,2,3}/`.

1. **Snapshot refresh.** Copy these five files from the repo's `lib/` to `SNAP/lib/`: `screens/home_screen.dart`, `voice/spend_parser.dart`, `voice/voice_shaper.dart`, `voice/typed_capture.dart` (new), `widgets/home_modules.dart`. Then `diff -rq` the two `lib/` folders: no differences may remain. Append the date and the file list to `SNAP/SNAPSHOT.txt`.
2. **Scene.** In `demo_main.dart`, add `looptype` to the list that already holds `money` and `loopsay`, so it has the same data (generic names, no shop brands). Copy the file to `SNAP`.
3. **Build** in `SNAP` to a new folder, `build/launch_video_web_type`. Serve it on port **8767**. Leave the old build and port 8766 alone.
4. **Recorder.** Add an ending `looptype` to `record.mjs`. Existing endings must behave exactly as before.
   - Env `TYPE` = the line. Env `TYPE_FRAMES` = frames per character (may be 1.5; round each character's time to the frame grid). Env `SAVE=1` = also press the arrow at the end.
   - Start: Home at rest. Tap `Create` (a short tap, not the voice hold), then `Task`, and wait until the sheet and the empty focused box are fully settled. These frames are not recorded.
   - Recorded: 15 frames of the empty box, then the characters one by one, then a 90-frame hold.
   - With `SAVE=1`: after the hold, tap the arrow (its label is `Add task and log money` for line 3) and record 75 more frames.
   - Type real characters into the focused field (for example `page.keyboard.type` one character at a time, or CDP `Input.insertText`). The virtual clock must keep driving everything.
   - Write `loop.json` as the other loop endings do.
5. **Takes** (the demo day is Fri, Dec 11, 12:40):

   | Take | TYPE | TYPE_FRAMES | SAVE | Must show |
   |---|---|---|---|---|
   | `take-type-1` | `grab 180` | 2 | – | Money selected; `₱180 · Transport` |
   | `take-type-2` | `dentist monday 2pm` | 1.5 | – | Task selected; `Dentist · Mon, Dec 14, 2 PM` |
   | `take-type-3` | `lunch 250 and call mama tomorrow` | 1.5 | 1 | Task and money selected; `₱250 · Food`, then `Call mama · Sat, Dec 12` |

   If a line sorts differently, **don't change app code**. Record what it shows, stop and report.
6. **`take.json`** in each folder: `frames`; `marks` = `first_char`, `last_char`, `settled` (first frame after the last character where the preview and row have stopped moving), and for take 3 `arrow_down` and `saved` (snackbar fully in); `boxes` in css px `[x, y, w, h]` for the sheet, the text box, the choice row and each preview line. For take 3 also give ink boxes, measured on the settled frame, of the typed words `lunch`, `250`, `call mama`, `tomorrow`, and of the preview parts `₱250`, `Food`, `Call mama`, `Sat, Dec 12`.
7. **Report:** the frame counts, marks and boxes; what each take shows, read from the frames; the exact snackbar text after saving and whether Home's figures changed; and one contact sheet at `build/launch_video/loops/type-takes.jpg` (settled frame of each take, plus take 3 after saving).

## T2. Milo (Motion)

**Write:** `tool/launch_video/loop_type.mjs` (new), `build/launch_video/loops/L4/`. Start from `talk_app.mjs` (plays a take, chips over words) and take the logo and `#intro` code from `loops.mjs`. Don't edit those two files.

**Timeline**

| Beats | What happens |
|---|---|
| 0 → 1.5b | Logo out and phone in, with exactly `loops.mjs`'s curves. The phone shows take 1's empty box. |
| 1.2b → 2.4b | Camera pushes in from 1 to `CAM` |
| 2b | Take 1's first character. Take plays at 1:1; hold on its settled frame. |
| 4b | Hard cut to take 2 with its first character on this beat; hold when settled. |
| 7b | Hard cut to take 3 with its first character on this beat. |
| about 9.9b | Take 3 settled. Three chips lift off the typed words: `₱250` (money) from `250`, `Call mama` (task) from `call mama`, `tomorrow` (date) from `tomorrow`. They spawn 0.08 s apart. |
| → 11b | Chips float above the sheet, all inside the safe area and not overlapping each other. |
| 11b, 11.25b, 11.5b | Chips start their snap, in that order, onto the preview's `₱250`, `Call mama` and `Sat, Dec 12`, then fade out on landing as in `loops.mjs`. |
| → 12.6b | Hold on the settled preview. |
| 12.6b → 13.8b | Camera back to 1. |
| 13.5b → end | Phone out and logo in, exactly as `loops.mjs` (logo `inStart` 13.85b). |

- **Camera:** the sheet is at the bottom of the phone, so aim the focus so the sheet's text box and preview sit around canvas (540, 960) at full push. `CAM` starts at 1.7. Typed text must be at least 32 px tall as font size on the 1080 canvas, and the box and preview must not be cut off at the sides or by the 1:1 crop (y 420–1500).
- **While the preview's target text would show twice** (chip and text), the chip covers it on landing. This is the same as in L1.
- Ground, phone, shadow, chip style and springs: same as `loops.mjs`.
- `events.json`: `loop: "L4"`, `frames`, `logo`, `cuts` (4b and 7b), `previews` (the time each of takes 1 and 2 first shows its settled preview), `lifts`, `snaps`. Also `chips.jsonl`, in the same format as `loops.mjs`.
- **Asserts:** N = 274; frames 0 and 273 show only the logo; safe-area excursion 0 for chips.
- **First stills** at `0, 0.75, 1.5, 2.0, 2.4, 3.2, 4.4, 5.6, 6.1, 6.5, 7.3, 8.0, 8.6, 9.1` s with a sheet, then look at them yourself. Then the full render to `L4/video.mp4`.
- **Report:** the numbers above, the final `CAM` and focus, the on-canvas font size, and the sheet path.

## T3. Sonny (Sound)

**Write:** `tool/launch_video/loop_type_sound.py` (new, from `loop_sound.py`; don't edit that file), `build/launch_video/loops/L4/`, `docs/launch-video/renders/v3/loops/`.

- **Music:** same as L1–L3 (k = 80, exact 16-beat resample, 20 ms fade-in, 0.30 s fade-out, final chord at about 8.05 s).
- **Cues:** `pop-1` −16 dB, duck 4, at each `previews` time and each `snaps` landing (rates 0.96, 1.0, 1.04, 1.08, 1.12). `swish` −22 dB at the first lift. No typing ticks and no logo sound.
- **Master:** −14 LUFS ± 0.5 measured on the **MP4**, true peak ≤ −1.0 on the MP4. Use the same masking loop.
- **Output:** `docs/launch-video/renders/v3/loops/typed-loop-L4-type-anything-{916,11}.mp4`.
- **Report:** LUFS, TP, masked cues, seam jump, chord onset, durations.

## T4. Quinn (QA, read-only outside `build/launch_video/loops/qa-L4/`)

Check the two MP4s, by frames and by numbers. PASS or FAIL for each:
1. 274 frames, 9.133 s ± 0.04, 30 fps, sound present, in both files.
2. Frame 0 and the last frame are logo only, and match (seam).
3. Every frame between 1.5b and 13.5b: the app text matches the takes. The three previews read exactly as in T1's table. No typos.
4. The typed text and preview are readable at 360 px wide (phone size), and nothing is cut off in 9:16 or 1:1.
5. Chips: never overlap each other while floating, never leave the canvas or the 1:1 crop, and land within 3 px of their target text.
6. Both cuts are clean: no blank frame, no half-typed leftover from the previous line.
7. No "AI" text, no shop brands, no old "Log ₱180" button or checkbox.
8. LUFS, TP and masked cues, measured again independently.
9. A 14-frame contact sheet for each format, and `report.md`.

Never soften a failure. List anything that looks odd, even if no check covers it.

## T5. Pia (Page)

Update the "Typed video library" artifact (slug `5f0854e7-53b2-4f00-a876-293e1d38164a`, owner-only, so don't pass `shared_live`). Source folder: `C:/Users/shahe/AppData/Local/Temp/claude/6c84088cc876c99a/f226daa7-4908-4df6-a677-d8ce9d943098/scratchpad/library-page/`.

- Check the live version first (`get_artifact`, `list_files`), and make sure the local `index.html` is the live one before editing it.
- Add one card at the end of Phase 5, with the same 9:16 / 1:1 switch as the others:
  - Title: `L4 · Type anything`
  - Description: `Type one line and the box sorts it: money, a task, or both.`
  - Status: `New · Dec 23`
- Web copies and posters as in RUNBOOK-library.md step 1 (poster at 5.4 s). Name every output file explicitly.
- Change nothing else. Existing picks must keep working (don't change any existing card's id).
- Publish only the changed files with `publish_files`. Then check the served file list and that no MP4 is zero bytes. Report the new version id.

## Revision 1 (2026-12-23, after Opus reviewed Milo's first render)

Problems seen: the preview lines (the payoff) are too small and dim at phone size; takes 1 and 2 have no moment that marks the sort; the chips float too briefly; there is too much empty white under the phone.

### R1.1 Milo: `loop_type.mjs` only

1. **Closer camera.** `CAM` = 2.0. The phone's sides may run off the canvas. The text box (css x 16–396) must keep at least 40 px to each side of the canvas.
2. **Lower aim.** Place the phone's outer bottom edge at canvas y 1400 ± 10 at full push. One focus for all three takes, still.
3. **Result badges, takes 1 and 2.** When the preview settles, a badge springs out of the selected choice pill to a spot centred above the sheet, about (540, 700), and stays until the cut on 4b / 7b, where it disappears with the cut.
   - Take 1: `Money`, chip kind money. Take 2: `Task`, chip kind task. The words are the app's own selected labels.
   - Same chip style and snap spring as the others, 1.8x on canvas, rotation −4° and +4°. It starts at the pill's place and size, with the normal 0.12 s fade-in.
4. **Take 3 chips.**
   - Float at 1.45x on canvas, in the space between y 480 and the sheet top, with at least 24 px between them.
   - Lifts 0.1 s apart, starting at the settled frame as now.
   - Snap starts 11.5b, 11.75b, 12b.
5. **Pull-back** 13b → 14b (was 12.6b → 13.8b). Phone out and logo in are unchanged.
6. `events.json`: add `badges: [{text, at}]` (the frame each starts, in seconds). Everything else and all asserts as in T2, including the safe area for badges.
7. Stills at `1.7, 2.0, 2.2, 2.4, 3.3, 3.8, 4.4, 5.5, 5.75, 6.2, 6.5, 6.75, 7.0, 7.4, 7.7` s. Look at them, then do the full render.

### R1.2 Sonny: cue changes against T3

`pop-1` at each `badges` time instead of each `previews` time. The rest of T3 is unchanged.

### R1.3 Milo: end hold (2026-12-23)

R1.1 is accepted, including the 6 px side shift. One change: snap starts move to 11.25b, 11.5b and 11.75b, so the settled two-line result holds longer before the pull-back at 13b. Everything else stays. Full render again.

### R1.4 Sonny: the lift cue (2026-12-23)

T3's pops, music and master are accepted. Replace the masked `swish` with `whoosh-soft` at first lift − 0.05 s, starting at −22 dB, the masking loop capped at −16 dB (L1 and L2 use this sample). If it is still MASKED at the cap, remove the lift cue completely: no inaudible cue stays in the mix. Rewrite the same two MP4s.

## Revision 2 (2026-12-23, after Quinn's QA)

Quinn's fails: the ₱250 chip overshoots its landing by 6.6 px, and the finished third result holds for only 0.27 s. The third line also has no badge, unlike the first two.

### R2.1 Milo: `loop_type.mjs` only

1. **Take 3 types faster.** Play take 3 at 1.25x from its first character to its settled frame (pick the nearest take frame; never go back or repeat a letter). It still cuts in on 7b, and settles at about 9.2b. Holds after that play at 1x.
2. **Lifts** start at the new settled frame, 0.1 s apart as now.
3. **Snap starts:** 10.5b, 10.75b, 11b. If a chip hasn't reached its float spot (within 10 px) at least 0.15 s before its snap, tell Opus the numbers; don't move the snaps yourself.
4. **No overshoot.** The three take 3 chips snap critically damped (z = 1.0, same k). From the landing frame on, each stays within 3 canvas px of its target. The landing fade-out is 0.08 s instead of 0.15 s.
5. **Third badge,** `Task and money`, starting at 12b, after the last chip has gone. Same style, size, spot and spring as the other badges, rotation −3°, springing from the selected pill. Colours: `Task` in the task colour, `money` in the money colour, `and` neutral. It must be clear of the sheet, and leaves with the phone.
6. **Pull-back** 13.3b → 14.2b. Phone out and logo in are unchanged.
7. Stills at `4.4, 5.2, 5.5, 5.9, 6.2, 6.35, 6.6, 6.8, 7.0, 7.3, 7.6, 7.8` s, look at them, then the full render. Report the still time between the last chip's end and the pull-back (target ≥ 0.6 s).

### R2.2 Sonny: same script, new timing

`pop-1` at the third badge as well (six pops, the sixth at rate 1.0). Everything else as accepted. Rewrite the same two MP4s and measure them again.

### R2.3 Quinn: run T4 again

Run all the checks again on the new MP4s, with the third badge included. `Grab` is accepted: it's what people type, and earlier approved videos use it.

## Revision 3 (2026-12-23, after Quinn's round 2)

### R3.1 Milo: snap order only

₱250's landing is hidden because `Call mama` passes over it. Change the take 3 snap order so the lower line lands first: `Call mama` 10.5b, `tomorrow` 10.75b, `₱250` 11b. Lifts, floats, damping, fades, badge and camera are unchanged. Assert: from ₱250's landing frame − 2 until it has faded, no other visible chip's box overlaps it. The third badge must still start after the last chip has gone. Full render.

### R3.2 Sonny: no dropout at the end

For the last four pops (three landings and the third badge), the duck is 4 dB at most. If one is masked, raise its level up to −12 dB instead. If a landing pop is still masked, remove that landing pop; never remove the badge pop. Target: ducking lowers the music by at most 4 dB at any moment from the first landing to 0.2 s after the badge. The first two badge pops stay as accepted. Rewrite the same two MP4s.

### R3.3 Quinn: short check

Run checks 1, 2, 5, 6 and 8 on the new MP4s, plus: ₱250's landing is visible and within 3 px measured from pixels; the size of the music dip; the third result still holds ≥ 0.6 s.

## Revision 4 (2026-12-23, approved by the user): the new typing sheet

The user rejected the old outlined box: it was a leftover from the old Home page. The app now has a new sheet in its place (`lib/widgets/type_sheet.dart`): large words that light up, MONEY / TASK / NOTE cards, and a × / choices / ✓ row. L4 is made again with it. **Nothing from the old takes may be reused.** This revision replaces T1's takes, T2's timeline and every badge and chip rule. The rules for every agent, the logo, the camera size, the ground and the length (16 beats, 274 frames) stay.

New idea: four lines, four results. **No chips and no badges.** When a line's result settles, the app's own card lifts off the phone.

### R4.1 Rhea

The app is already synced and built: serve `SNAP/build/launch_video_web_sheet`. Don't copy, build or edit app code. Use a threaded server on port 8767 with a listen queue of 128 (Python's plain `http.server` refuses connections when several takes start together) and record the four takes in parallel. Ending `looptype`, into `build/launch_video/loops/take-sheet-{1,2,3,4}/`:

| Take | TYPE | TYPE_FRAMES | SAVE | Must show |
|---|---|---|---|---|
| 1 | `grab 180` | 2 | – | `Got it: 1 expense`; MONEY card Grab, Transport · Today, ₱180 |
| 2 | `dentist monday 2pm` | 1.5 | – | `Got it: 1 task`; TASK card Dentist, Mon · 2:00 PM |
| 3 | `gift idea: film camera` | 1.25 | – | `Got it: 1 note`; NOTE card with the line, Saved as written |
| 4 | `lunch 250 and call mama tomorrow` | 1.25 | 1 | `Got it: 1 task, 1 expense`; TASK card Call mama, Tomorrow; MONEY card Lunch, Food · Today, ₱250 |

The save label for take 4 is `Add task and log money`. `take.json`: marks as in T1 (`settled` = the card's pop-in has finished too), and boxes in css px for the sheet, header line, typed words, each card (its rounded tile, measured to 1 px) and the bottom row. Contact sheet: `build/launch_video/loops/sheet-takes.jpg`.

### R4.2 Milo

New script `tool/launch_video/loop_sheet.mjs`, from `loop_type.mjs` (which stays as it is). Work folder `build/launch_video/loops/L4b/`.

| Beats | What happens |
|---|---|
| 0 → 1.5b | Logo out, phone in (as before) |
| 1.2b → 2.4b | Camera push to `CAM` 2.0, phone bottom edge at canvas y 1400 |
| 2b, 4b, 6.5b, 9b | First character of takes 1, 2, 3, 4. Takes 2–4 are hard cuts on the beat. All play at 1x, then hold. |
| each `settled` | Card lift (below); take 4 lifts TASK first, then MONEY 0.12 s later |
| 13.3b → 14.2b | Pull-back |
| 13.5b → end | Phone out, logo in (as before) |

- **Card lift:** a crop of the real card from the take's settled frame, laid exactly over the card in the phone, springs (`SPRING.snap`) from scale 1 to 1.07 with a soft shadow growing under it, then stays up until the cut. Take 4's cards stay up until the phone leaves. Round the crop's corners to the card's own radius. The lifted card must not cover the typed words, the section labels or the bottom row by more than its 7 % growth, and take 4's two cards must not overlap: use a smaller scale for them if needed.
- No other overlays. The status bar reads 12:40.
- `events.json`: `cuts`, `settles`, `lifts: [{text, at, box}]`, `logo`, `frames`.
- Asserts: N = 274; frames 0 and 273 logo only; the header, words, cards and bottom row of every settled take lie inside the canvas and the 1:1 crop (y 420–1500).
- Stills at `0, 1.2, 2.0, 2.4, 3.1, 3.5, 3.8, 4.5, 5.0, 5.3, 6.0, 6.8, 7.2` s, look at them at full size and 360 px wide, then the full render.

### R4.3 Sonny

New script `tool/launch_video/loop_sheet_sound.py`, from `loop_type_sound.py`. Same music and master. `pop-1` at each of the five `lifts`, rates 0.96 to 1.12 rising; ducks at most 6 dB, and at most 4 dB for take 4's two pops; levels may rise to −11 dB. Output replaces the old L4 at the same two paths in `docs/launch-video/renders/v3/loops/`. First move the old pair to `build/launch_video/loops/L4-oldbox/`.

### R4.4 Quinn

T4's checks against the new takes, plus: every settled result holds at least 0.45 s before its cut, and take 4's at least 1.0 s; the lifted cards line up with the app's cards (no doubled text) and match them; no frame anywhere shows the old outlined box or its arrow button.

### R4.5 Pia

On the library page, replace the L4 card's two videos and posters in place: same id `p5-4`, same title. Description: `Type one line and it sorts itself: money, a task, a note, or both.` Status: `New screen · Dec 23`. Posters at 7.2 s. Give the new files new names ending in `-v2`, so no phone shows a cached old video, and remove the four old L4 files from the page.

### R4.6 Milo: longer holds (2026-12-23)

R4.2's look is accepted as rendered: the lift (no dimming), `CAM` 2.0, the phone's bottom edge at y 1460 and the 23 px side margin on lifted cards. One change: `START_B` = 1.5b, 4b, 6.75b, 9.25b. This replaces R4.2's beats; the cuts are at 4b, 6.75b and 9.25b.
