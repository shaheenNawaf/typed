# RUNBOOK: "Talk it" reel (T1): a person says a memo, the words animate into the app

Status 2026-12-20: **tasks only, nothing run.** The user is low on Flow credits. Tasks T1–T6 need no credits and can run on the placeholder clip. Task G0 (the real clip) waits for the user's go.

Agents (Sonnet 5.5, medium effort, one role each, as in RUNBOOK-loops.md): Rhea (Recorder), Sonny (Sound), Milo (Motion), Quinn (QA), Pia (Page). Opus writes and reviews this file and makes no edits.

## Global rules (every agent)

- Never run git add, commit, stash or checkout. Never edit lib/, test/, pubspec.*, android/ or ios/.
- Edit only the files your task names. Shared scripts (record.mjs, demo_main.dart) are additive only.
- Never spend Flow/Veo credits and never download from Flow unless you are running G0 and the user has said go in chat.
- If the same failure happens twice, STOP and report. No guessing.
- `B` = build/launch_video, `TB` = `B/talk`, `OUTD` = docs/launch-video/renders/v2/talk.

## The reel

**Format:** 9:16, 1080×1920, 30 fps, white ground (#FFFFFF), the same family as the loops. It is a one-shot reel, not a loop.

**The line** (unchanged from the UGC cut, so the rules parser handles it):
"Remind me to pay Meralco bukas, tapos text Mama mamaya. Lunch 250."

**Clip:** set by env `CLIP`.
- Placeholder: `docs/launch-video/flow/shots/F2c-clean-720p.mp4`. It's 720×1280 at 24 fps, 6.016 s long, and the speech runs 0.6–5.35 s.
- Final: the G0 clip.

**Acts** (times come from `TB/words.json` and the music beat `b` = 0.57170 s):

| Act | When | What |
|---|---|---|
| A, Talk | 0 → `tA = lastWord.end + 0.30` | The clip fills the frame, scaled to cover 1080×1920 and centred on the face. Each word appears on its Whisper start time as a kinetic caption (spec below). |
| B, Hand-off | `tA` → `tA + 2b` | The clip shrinks into a 300 px round bubble at top-left (the centre of the bubble is (210, 300); the face centre comes from `TB/face.json`). The ground behind it is white. The phone rises from y + 220 px to its loops position (600 px wide, centred at 540, 960), easeOut. Plain words fade out over 0.2 s. The **key chips stay**, floating (6 px sine, as in loops). |
| C, Sort | `tA + 2b` → `tA + 8b` | The screen holds the clean Home, then crossfades 0.2 s to the settled cards on the first landing. The chips snap onto their real targets with the loops springs (0.8/380), in speech order, 80 ms apart. Camera push 1.00 → 1.08 from `tA + 3b` to `tA + 5b`, hold, back to 1.00 by `tA + 7.5b`. The bubble stays. |
| D, Outro | `tA + 7.5b` → end | The phone and bubble fade out (0.7b, scale to 0.94). The "typed." logo comes in at `tL = tA + 7.85b`, using the loops R2/R3 logo (Outfit 600 200 px, #1A242E, period #CC4D3C, spring 1.06 → 1). The reel ends at `tL + 2.1b`. |

**Kinetic captions (Act A):**
- Lower third, centred, max width 920 px, up to 2 lines, `text-wrap: balance`. A new block starts after each comma or full stop, and the old block fades out over 0.12 s.
- Plain words: Outfit 700, 72 px, white, shadow `0 4px 18px rgba(0,0,0,.45)`. Each word pops in from scale 0.85 → 1 with opacity 0 → 1 over 0.15 s, easeOut.
- Key words become **chips** (the loops chip style: #232629 pill, DM Sans 600, 40 px, 76 px tall) instead of text, popping in with spring 0.8/380:

  | # | Chip text | Kind (colour) | Spoken word(s) | Lands on (Rhea's box) |
  |---|---|---|---|---|
  | 1 | `Pay Meralco` | task #7C7CE8 | "pay Meralco" | the Meralco task title |
  | 2 | `bukas` | date #181B1E on #E8B451 | "bukas" | that task's "Tomorrow" |
  | 3 | `Text Mama` | task #7C7CE8 | "text Mama" | the Mama task title |
  | 4 | `mamaya` | date (as 2) | "mamaya" | that task's time/"Later today" label |
  | 5 | `Lunch` | neutral #E8EAEC | "Lunch" | the lunch card title |
  | 6 | `₱250` | money #3CA06B | "250" | the lunch card amount |

  A chip appears at the start time of its first spoken word, and that word is not drawn as plain text. Chip text must match the app's labels exactly (Rhea reports them). If a label differs, use the app's text, and the caption keeps the spoken word.

**Sound:**
- Her voice, from the clip, plays from 0 until its end.
- Checked Off runs under everything, with its **final chord (track 62.90 s = grid beat 94) landing at `tL + 0.13 s`**, as in loops R3. The music starts on the grid beat that puts beat 94 there; if that start is before t = 0, start the track partway in.
- The music sits 12 dB under her voice while she speaks (sidechain duck, 80 ms attack, 300 ms release) and returns to −21 dB RMS after `tA`.
- A soft `tap` (−26 dB) plays on each chip pop in Act A, a `pop-1` (duck 4) on each snap in Act C, and `whoosh-soft` (−22 dB) at the start of Act B.
- Master to −14 LUFS, TP ≤ −1.5, with a 0.30 s fade-out at the end.

## Tasks

### T1 Rhea (Recorder): the app take

Edit `tool/launch_video/record.mjs` and `demo_main.dart` additively, if needed at all.
1. Record `MEMO="Remind me to pay Meralco bukas, tapos text Mama mamaya. Lunch 250." TAIL=2.5 LOOPJSON=1` with the `loopsay` mode into `TB/take-talk` (snapshot tree as before).
2. Find `home_clean` (earliest clean Home frame) and `settled` (the first frame where the result cards stop moving). Add both to `take.json` `marks`.
3. In `settled`, report the exact labels and CSS-px boxes (semantics or measured) for the six targets in the chip table. **If the parser does not make both tasks, the Tomorrow date and the ₱250 lunch, STOP and report what it made instead.** Do not change the memo.

### T2 Sonny (Sound), part 1: word times and face

Write a new script, `tool/launch_video/talk_words.py`.
1. Run faster-whisper large-v3 with word timestamps on `CLIP`, using the `C:/Users/shahe/ml/listen-venv` venv with an ffmpeg-pipe decode, as listen.py does.
2. Write `TB/words.json`: `[{"w": "Remind", "start": s, "end": s}, …]`.
3. Check that the words match the line, ignoring case and punctuation and matching "Meralco" without spaces. Report any mismatch, then STOP.
4. Write `TB/face.json`: the median face centre and size, as fractions of the frame. Use OpenCV's Haar cascade on 1 frame per 0.25 s. If no face is found, use compose.mjs `TALKS.F2c.face` and say so.

### T3 Milo (Motion): `tool/launch_video/talk.mjs` (new file; copy what you need from loops.mjs, don't import it)

1. Build the acts exactly as specified above. The inputs are `CLIP`, `TB/words.json`, `TB/face.json` and `TB/take-talk`. Frames go to `TB/frames`; the silent video goes to `TB/video.mp4`.
2. Write `TB/events.json` with:
   - `tA`, `tL`, the end time;
   - every word's on time;
   - every chip's pop, land and target;
   - the bubble rect per act.
3. Assertions:
   - chips stay inside the safe area x 60–1020, y 460–1460 in Acts B–C;
   - no caption is wider than 920 px;
   - the last frame is the logo alone on white.
4. Run stills first with `ONLY=0.5,2.0,4.0,tA,tA+1b,tA+4b,tA+7b,tL+0.3,end` and a sheet. Report, then do the full render.

### T4 Sonny (Sound), part 2: `tool/launch_video/talk_sound.py` (new)

1. Build the mix exactly as specified under Sound, with stems `audio.voice.wav`, `audio.music.wav` and `audio.sfx.wav`.
2. Run `cue_check.py`; it may raise ducks up to 8 dB in two rounds.
3. Mux `OUTD/typed-talk-T1-<clipname>-916.mp4`.
4. Report LUFS, TP, the masked cues, the final chord's measured onset vs `tL + 0.13`, and the voice-to-music gap during speech (target ≥ 10 dB).

### T5 Quinn (QA), read-only except `TB/qa/`

Check and report PASS/FAIL with numbers for each:
- length vs events;
- every caption word appears within 0.10 s of its Whisper start;
- chip text vs Rhea's labels;
- safe area;
- last frame is logo-only (the loops logo check);
- loudness;
- cue_check;
- the final chord within 0.05 s of `tL + 0.13`;
- a 2 fps contact sheet, viewed and described in one line.

### T6 Pia (Page)

Add a "Talk it" section to the "Typed loops" artifact (slug 8c67123c-3bfa-4ec1-8115-a5aca7768201; read mode owner, so don't pass `shared_live`). Put the 9:16 MP4 and a poster (the frame at `tA + 5b`) in it. Mark the section "placeholder clip" while `CLIP` is F2c.

### G0 (pending: needs the user's go and credits): the real clip

Runs in the user's Flow account (/u/3/) as a Sonnet runbook. It costs about 10 credits per take with Veo 3.1 Lite.

**Prompt:**
> Vertical 9:16 selfie-style video, one continuous take, static camera. A Filipina woman in her late 20s, chest-up, centred, plain off-white wall behind her, soft window daylight. She looks into the camera and says calmly, like leaving herself a quick note: "Remind me to pay Meralco bukas, tapos text Mama mamaya. Lunch 250." Natural small head movement only. No music, no text, no other people.

**Lessons from earlier takes:**
- Use one action and a still background, with a soft voice.
- Veo gives a quoted line to whoever is on camera, so keep only her in the shot.

**Checks** (STOP and show the user after any failure; never re-roll on your own):
1. `listen.py mama <clip>` passes, and T2's word match passes.
2. Her face is visible on every 0.25 s sample.
3. The wall is still: the median frame-to-frame difference outside the face box is below 1.0.
4. No text or watermark.

Downloading from Flow needs the user's OK in chat. Upscale to 720p (free) or more. Then rerun T2–T6 with `CLIP` set to the new file.

## Revision 1 (after T1)

- Rhea's take: `TB/take-talk`. Marks: `home_clean` = 0, `settled` = 182. Act C's screen is frame 0 until the first landing, then crossfades over 0.2 s to frame 182. Never use frames 173–181, where the cards are still springing in.
- The chip targets below are CSS px at dpr 3. Convert them with `cssBox` as in loops.mjs:

  | # | Chip | Box |
  |---|---|---|
  | 1 | `Pay Meralco` | [80, 564, 87, 21] |
  | 2 | `bukas` | [80, 587, 57.3, 17] (the label "Tomorrow") |
  | 3 | `Text Mama` | [80, 632, 77.1, 21] |
  | 4 | `mamaya` | [80, 655, 34.5, 17] (the label "Today") |
  | 5 | `Lunch` | [80, 734, 43.6, 21] |
  | 6 | `₱250` | [338, 743.5, 40, 21] |

- **This overrides the label rule for chips 2 and 4.** They keep the spoken words (`bukas`, `mamaya`) and land on "Tomorrow" and "Today", the same as L1's `bukas` chip. Turning the Taglish word into the app's date is the point of the shot. Chips 1, 3, 5 and 6 already match the app's labels.

## Revision 2 (after T2)

- **Captions show the script's words, not Whisper's spellings.** `words.json` must hold the 12 words of the line, in order, written as in the line with its own punctuation: `Remind` `me` `to` `pay` `Meralco` `bukas,` `tapos` `text` `Mama` `mamaya.` `Lunch` `250.`, each with its Whisper timing.
- **Aligning Whisper's tokens to the script:** compare on letters and digits only, with spaces removed, joining consecutive tokens greedily. Two tokens joined into one script word take the first token's start and the last token's end. That covers "my"+"ralco" → Meralco (1.31–1.79) and "2"+".50." → 250 (4.99–5.53).
  - Known Meralco mishearings count as a match: `myralco`, `meralko`, `meralco`.
  - Anything else that doesn't align is still a STOP.
- **face.json:** don't install anything. Use the fallback (compose.mjs `TALKS.F2c.face`, cx 0.43, cy 0.33, size 0.66) and set `"source": "TALKS.F2c"`. For G0 the clip is framed centred, chest-up, so it uses cx 0.5, cy 0.33, size 0.6 until it is measured by hand from a still.

## Revision 3 (before T3): details Milo needs

- **Placeholder numbers:** last word ends at 5.53, so `tA` = 5.83, `tL` = tA + 7.85b = 10.318, and the end is tL + 2.1b = 11.519 → **N = round(11.519 × 30) = 346 frames**. Read words.json and compute these; don't hard-code them.
- **The clip runs at 24 fps.** Sample the frame at `floor(t × 24)`. After the clip ends (6.016 s), hold its last frame, in the bubble too.
- **Caption blocks** (Act A), with chips inline in the flow:
  1. `Remind me to [Pay Meralco] [bukas]`
  2. `tapos [Text Mama] [mamaya]`
  3. `[Lunch] [₱250]`

  Each block starts when its first word starts. The previous block fades out over 0.12 s at that moment, except that **chips never fade**: when their block ends, they leave the caption and spring (0.9/800) to their float spot below, and float there (6 px sine) through Act B. Chips 5 and 6 leave at `tA`.
  - The caption block's centre sits at y = 1560. Put a soft scrim behind the caption area only: linear-gradient from transparent at y 1300 to rgba(0,0,0,.35) at y 1920.
- **Float spots** (centre, rotation). These sit around the phone, as in L1:

  | Chip | Centre | Rotation |
  |---|---|---|
  | 1 Pay Meralco | (300, 640) | −6° |
  | 2 bukas | (790, 600) | 5° |
  | 3 Text Mama | (260, 900) | 4° |
  | 4 mamaya | (830, 870) | −5° |
  | 5 Lunch | (380, 1200) | −3° |
  | 6 ₱250 | (800, 1270) | 6° |

  Chips leaving the caption pass over the clip in Act A. That's intended.
- **Safe-area assertion:** it applies from `tA + 1b` to the start of Act D. Before that, chips may sit in the caption band.
- **Act B:** the bubble is a circle with a 300 px diameter, centred at (210, 300). It shows the clip cropped square around face.json (side = size × clip height), with a 4 px white ring and the loops shadow. It tweens from the full frame to the circle over 2b, easeIO, along the rect and the border radius.
- **Landing scale:** set by width, as in loops (`to.w / (chipTextWidth)`).
- **Stills:** `ONLY=0.5,2.0,4.0,5.83,6.4,8.1,9.8,10.6,11.5`.

## Revision 4 (after T3 review by Opus)

Milo's deviations 1–7 are accepted, except deviation 1, which is replaced below.

- **Chips covered her face in Act A.** On the first render, "Pay Meralco" sat over her eye at 3.6 s and 5.2 s, because the float spots are placed for the phone. Fix:
  - From the moment a chip leaves the caption until `tA`, it parks in a **top tray** above her head, inside x 60–1020 and y 120–330. Spring 0.9/800, rotation 0, float ±4 px.
    - Row 1 at y = 170: `Pay Meralco` and `bukas`, centred as a pair with a 24 px gap.
    - Row 2 at y = 270: `Text Mama` and `mamaya`, centred the same way.
  - Chips 5 and 6 stay in the caption until `tA`, as now.
  - At `tA` (Act B), all six spring from wherever they are to the R3 float spots around the phone. Nothing else in R3 changes.
  - Add an assertion: during Act A, no parked chip box intersects the face box from face.json, mapped to the canvas through the cover transform.
- **Bubble crop:** a square **side 540 px** of the 720×1280 clip, centred on the face and clamped to the clip. This replaces deviation 1's full-width crop, which made her face small.
- Re-run the R3 stills plus 3.6 and 5.2, look at the sheet, then do the full render.

## Revision 5 (after T4)

- **Taps in Act A:** start at −22 dB with `duck: 4`, the same short music dip used for pops. The masking loop may raise the duck to 8 dB and then the level by up to +2 dB, so no tap goes above −20 dB. If any tap is still masked after that, leave it and report it. Her voice carries Act A, so a soft tap is fine.
- **Music start:** move it 27 ms earlier, to the measured onset, so the final chord lands on tL + 0.13 within 10 ms.
- **Loudness:** −14.0 ± 0.5 LUFS is accepted.

## Revision 6 (after T5)

- **Milo:** in Act B, chips 1–4 stay in the tray until `tA + 1b`, by which point the bubble is mostly shrunk. Then they spring to their float spots. Chips 5 and 6 leave at `tA` as now. Extend the face assertion through `tA + 2b`, using the bubble's current rect and face position. The snap times in Act C don't change. Full re-render.
- **Sonny:** the true peak measured in the MP4 is −1.4 dBTP, because AAC overshoots. Set the master's true-peak target to −2.0 dBTP on the WAV, so the MP4 lands at −1.5 or lower. Measure the MP4 itself (ebur128 on the muxed file) and report both numbers. Re-mux after Milo's new video.mp4.
- **Quinn:** rerun qa.py and look at 6.0 s.

## Revision 7 (2026-12-21; the user's direction): no person on screen. Her voice plus the real app capturing it. Build "T1b".

**The user's direction:** remove the AI UGC picture. Keep her audio, the line as spoken in the F2c clip, and show the actual app recording that captures it. Nobody appears on screen. Everything in Revisions 1–6 about the clip picture, the bubble, the caption blocks, the tray and the face no longer applies to T1b. The T1 placeholder files stay as they are. T1b writes new files and outputs.

**Paths:** `TB` = build/launch_video/talk. Take: `TB/take-voice`. Motion script: **new file** `tool/launch_video/talk_app.mjs`, with output in `TB/app/`. Sound: `talk_sound.py`, given a mode flag (`MODE=app`) so that T1 still works. Final: `OUTD/typed-talk-T1b-app-916.mp4`, plus `-11.mp4` (crop `crop=1080:1080:0:420`).

**Voice timing:**
- The audio is CLIP's audio (F2c), placed so its t = 0 falls at reel time `SPEECH_AT` = 1.6 s, the recorder's constant.
- Each word shows in the app at `1.6 + whisperStart + LAG` (LAG = 0.35, the recorder's constant), the same as the money take.

### R7.1 Rhea: the take, `TB/take-voice`
1. Record the say flow, with the memo set to the line, the word timings from `TB/words.json`, and the Home → + → listening opening that record.mjs already uses before SPEECH_AT. Pass the timings via `VOICE_WORDS` as `[[word, start], …]`, using Whisper's absolute starts. Extend VOICE_WORDS to this mode additively if it only works for `money` now. Use `TAIL=2.5` and `LOOPJSON=1`.
2. Report and add to `take.json` `marks`:
   - `listening`: the first frame where the sheet is open and listening;
   - `first_word`: the first transcript word on screen;
   - `last_word`;
   - `cards_in`: the first result card visible;
   - `settled`.
3. For each of the six key words, give the frame where it **first appears in the live transcript** and its CSS-px box in that frame. These are `appear`, keyed by chip: Pay Meralco is the box of "pay Meralco" (or the union of "pay" and "Meralco"); bukas; Text Mama is the union of "text" and "Mama"; mamaya; Lunch; 250.
4. Give the six target boxes in `settled`, as in Revision 1. If they match R1's boxes, say so.
5. STOP if the parser result differs from T1's (2 tasks, Tomorrow and Today, Lunch ₱250).

### R7.2 Milo: `tool/launch_video/talk_app.mjs` (new; copy what you need from talk.mjs and loops.mjs)

This is the loops look: white ground, the phone 600 px wide centred at (540, 960), the same frame, chip style, springs and logo. The screen shows the take frames in real time (reel frame f = take frame f) until `settled`, then holds `settled`.

| Act | When | What |
|---|---|---|
| A, Listen | 0 → `last_word + 0.4 s` | The camera starts at 1.00. At `listening` it eases to 1.14 over 0.6 s, focused on the centre of the transcript area (the union of all `appear` boxes). **Lift-off:** at each key word's `appear` time + 0.05 s, a chip spawns exactly over that word's box. Its text is scaled to the word's width, as in loops' landing scale but reversed, at opacity 1. It springs (0.8/380) to its float spot and grows to scale 1 on the way. The app's word stays visible underneath. Float spots are the R3 table (L1's), rotations included, with a 6 px float. |
| B, Sort | `cards_in` → `settled + 3b` | The camera eases back to 1.00 by `cards_in`. The chips snap onto their `settled` targets in speech order, 80 ms apart. The first snap starts at `settled`, using loops' landing logic: hold 0.12 s, then fade 0.15 s. The camera pushes 1.00 → 1.06 and back. |
| D, Outro | `tD` = last land + 2b → end | Same as loops R3: the phone fades out over 0.7b at scale 0.94. The logo comes in at `tL` = tD + 0.35b and holds. The end is `tL + 2.1b`. |

Assertions:
- chips stay inside the safe area (x 60–1020, y 460–1460) from each chip's spawn + 0.5 s until `tD`;
- the last frame is the logo alone;
- page boxes match the analytic boxes within 1 px.

Stills: `listening`, the first `appear` + 0.1, + 0.3, `last_word`, `cards_in`, `settled` + 0.2, `tD`, `tL` + 0.3 and the end. Then the full render.

### R7.3 Sonny: `talk_sound.py MODE=app`
- **Voice:** CLIP audio from reel time 1.6 s, with no picture.
- **Music:** Checked Off, with grid beat 94 at `tL + 0.13`, ducked 12 dB under her voice. Keep the R5 and R6 settings: tap duck 4 dB, master at −2.0 dBTP, TP measured on the MP4.
- **SFX:**
  - `tap` (−22 dB, duck 4) on each lift-off;
  - `pop-1` (duck 4) on each snap;
  - `whoosh-soft` (−22 dB) at the camera ease-back.
- **Outputs:** mux both the 916 and the 11 files.

### R7.4 Quinn: same as T5
- Replace the caption check with: each chip spawns within 0.10 s of its word's `appear` frame.
- Drop the face checks.
- Add the square crop check from loops.

### R7.5 Pia
- In the "Talk it" card, swap the video to `typed-talk-T1b-app` (follow the 1:1 toggle like the loops) and remove the "placeholder clip" label.
- New line: "One sentence, said out loud. Watch the app catch each part and sort it."
- Poster: the frame at `settled + 0.2`.
- Remove the old T1 video file from the artifact.

## Revision 8 (after R7.1): the cards build live, so this replaces R7.2's camera and timing

Rhea's take: `take-voice`, 297 frames. Marks:

| Mark | Frame |
|---|---|
| listening | 45 |
| first_word | 73 |
| cards_in | 95 |
| last_word | 215 |
| settled | 218 |

The cards appear while she is still speaking.

- **Camera.** It holds 1.00 until `listening`, then eases to 1.10 over 0.6 s. The focus is the centre of the union of all `appear` boxes and all six `settled` targets, so the transcript and the cards stay in frame together. It **holds 1.10 until `settled`**, then eases back to 1.00 over 2b, starting at `settled`. Remove R7.2's ease-back at `cards_in` and its 1.00 → 1.06 push.
- **Lift-off** is unchanged. Use Rhea's `appear` frame and box per chip: Pay Meralco at 104 (the union box), bukas 119, Text Mama 157, mamaya 166, Lunch 200, 250 at 215. Chip 6's text is `₱250`, and it spawns over "250.".
- **Snaps** start at `settled` (frame 218), in speech order, 80 ms apart. Targets are the R1 boxes, identical in frame 218. Landing hold 0.12 s, fade 0.15 s.
- The safe-area assertion runs from each chip's spawn + 0.5 s to `tD`. Chip 6 spawns at 215 and snaps from 218 + 5 × 80 ms, so it never floats: it lifts off and goes straight to its target. Exempt it from the safe-area check.
- Acts D and the logo are as in R7.2: `tD` = last land + 2b, `tL` = tD + 0.35b, end = tL + 2.1b.
- **Stills** (seconds = frame / 30): 1.5 (listening), 3.5 (Pay Meralco lifting), 5.6 (Text Mama lifting), 7.0 (Lunch), 7.3 (settled), 7.9 (snaps), tD, tL + 0.3, end.

## Revision 9 (after Opus's review of the T1b render)

- **Start later:** the reel begins at **take frame 30** (1.0 s into the take): reel frame f shows take frame f + 30. Every take-derived time shifts by −1.0 s, so `listening` is at 0.5 s and her voice starts at reel 0.6 s (Sonny: SPEECH_AT − 1.0). This removes the 1.5 s of plain Home.
- **Push in for readability.** The camera eases 1.00 → **1.32** over 0.6 s from `listening`, with the same focus: the union of the transcript and the cards. It holds until `settled`, then eases back to 1.00 over 2b. Before you finish, check the stills: the live transcript words should be about 36 px or more in x-height terms, so the line "Remind me to pay Meralco bukas" reads clearly at 1080 px wide.
- **Float spots.** Replace the R3 spots. At 1.32 there is no room beside the phone, so chips float **over the dimmed upper part of the screen** (the Home behind the sheet), in canvas space after the camera:

  | Row | y | Chips |
  |---|---|---|
  | 1 | 560 | Pay Meralco, bukas |
  | 2 | 680 | Text Mama, mamaya |
  | 3 | 800 | Lunch |

  Each row is centred on x = 540 with a 28 px gap, rotation ±3° alternating, and a 5 px float. ₱250 keeps its hold-then-snap.
  - New assertion, from `listening` + 0.6 s to `settled`: no floating chip box intersects the live transcript block or the cards area. That is the union box of the transcript lines and cards in the current take frame, through the camera, plus a 16 px margin. If row 3 collides, move it up to y 780 or less and report it.
  - The chips' spring paths from spawn to spot are as before.
- Stills: 0, 0.5, 2.6, 3.2, 4.7, 6.0, 6.3, 6.9, tD, end (reel times). Then the full render.
