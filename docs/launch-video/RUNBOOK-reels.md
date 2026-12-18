# Runbook: trial reels (hooks, feature bodies, end cards)

Written 2026-12-13 for Sonnet 5.5 (medium effort). The user wants a set of Instagram Trial Reels to A/B test, all in the style of the "Saan napunta?" money reel (`tool/launch_video/compose_money.mjs`, BG=grid). Every design decision is made here. Where this runbook gives text, colours, sizes, times or sound levels, use them exactly. Where it says "measure", you find the number, and the check that follows decides whether it's right.

There are two phases, with a stop between them: **Phase A** builds everything and renders test stills, then you STOP and report. **Phase B** (full renders) runs only when you're told to continue.

## Hard rules

- Run from the repo root `c:\Users\shahe\personal-projects\typed`. Never `cd` into `build/` or `docs/` (the scripts delete their output folders, and Windows refuses with EPERM while a shell sits inside them).
- Create new files only: `tool/launch_video/reel.mjs`, plus any helper modules you want under `tool/launch_video/` whose names start with `reel_`. Don't edit compose_money.mjs, compose.mjs, outros.mjs, mix.py, record.mjs, demo_main.dart, anything in `lib/` or `docs/store-screenshots/`, the SFX or the takes.
- No git add, commit or push. No installs, no downloads, no Flow/Veo, no TTS.
- Use `python -E` for Python that imports numpy, scipy or PIL.
- Page code lives in Node template literals: no stray backtick or `${` in page code.
- **No voice in any reel.** Don't use any audio from the takes or from flow/.
- **Copy rules:**
  - The wordmark is **typed.** (lowercase, with a #CC4D3C period). Never write "Typed" with a capital T or a coloured y on screen.
  - Never use the word "encrypted".
  - No end-card tagline.
- When a check fails, say so plainly and give the frame path.

## The builder: `tool/launch_video/reel.mjs`

Start it as a copy of `tool/launch_video/compose_money.mjs` (as it is now, with BG=grid) and generalise it. compose_money.mjs itself stays untouched, because it reproduces the cut the user already approved.

**CLI:** `node tool/launch_video/reel.mjs <hook> <body> [outro]`
- hook: `h1` | `h2` | `h3` | `h4` | `h5` | `h6`
- body: `money` | `day` | `notes` | `tour`
- outro: `checklist` (the default) | `sayit`, both from outros.mjs
- `ONLY=<secs,...>` renders stills only; `STEMS=1` passes through to mix.py.
- An invalid combination throws: `h3` only works with `money`.

**Outputs:**
- Work folder: `build/launch_video/reel-<hook>-<body>-<outro>/` (frames/, page.html, timeline.json, mix.wav)
- MP4: `docs/launch-video/renders/v2/reels/typed-reel-<hook>-<body>-<outro>-novoice.mp4`

**On every run it prints one line:** `check times {"hook":[...],"rings":[...],"beats":[...],"card":[c1,c2,c3],"total":T}`
- hook: 0.4, 1.2 and 2.2 for hooks with a drawn opening (none for h3).
- rings: each ring's start + 0.5.
- beats: each still beat's start + 0.5 (empty for take bodies).
- card: cardAt + CB[1] + 0.1, cardAt + CB[3] + 0.6, total − 0.1.

**Fixed for every reel:**
- **Ground:** the paper grid exactly as compose_money.mjs's BG=grid. That covers the CSS block, the faint "t." mark, captions, `text-wrap:balance`, ink, shadows, the scrim with the ground copy, and the coral `#hl` ring (RING_DUR 1.9).
- **No grain** (changed 2026-12-13: the store screenshots dropped it, and the reels follow them). The ground is exactly compose_money.mjs's grid: #F3F1EC with 1.5px #1A242E0f lines every 56px from (0, 0).
- **Music:** the `checked-off` bed with the same settings as compose_money.mjs (lvl −21, beat-fitted ending, the card on its beats). For drawn hooks: `pre: T0, preDb: 4`, as now. For h3: no `pre` and no `preDb` keys (T0 = 0).
- **Safe area:** every caption, label, chip and card stays between x 60 and x 1020, and above y 1560. Phones may run past the edges.
- **Hook timing:** drawn hooks run 2.4 s (T0 = 2.4). Then the same 0.3 s whip as h1: the hook layer moves up and away while the body's first shot slides up. The body starts at T0 + WHIP.
- **Hook sound:** every drawn hook ends with `whoosh-long` at T0 − 0.12, −20 dB, as now.

## The hooks

All text is Outfit unless named otherwise. "Caption" means the standard `.cap` style: 78px/700, centred, charcoal, top 150, balanced lines, and a final `.?!` in #CC4D3C. The hook's caption fades in at 0.1 s over 0.12 s, like body captions.

**h1: Petsa de peligro.** The existing hook from compose_money.mjs, unchanged: slips, the ₱ counter, "SPENT SINCE SAHOD", the POV box and the + press. Its sounds are unchanged too.

**h2: Three in one.**
- **Caption:** "3 apps para sa notes, to-do at gastos?" from 0.1 s. At 1.5 s it cross-fades (0.12 s) to "Isa lang." in the same spot.
- **Three cards** (white #fff, radius 34, the paper shadow `0 26px 50px #1A242E33,0 0 0 2px #1A242E10`, 760×170, centred on x = 540). Each has a 104px grey #E8E6E1 circle with a charcoal Material Icons Round icon (58px), a title (54px/600, charcoal) and a line under it (38px/400, #6C7883):
  - **Card 1:** icon `sticky_note_2`, title "Notes", line "for ideas". Centre y 820, rotated −6°, lands at 0.0 s.
  - **Card 2:** icon `checklist`, title "To-do list", line "for errands". Centre y 1030, rotated 4°, lands at 0.22 s.
  - **Card 3:** icon `table_chart`, title "Gastos sheet", line "for every ₱". Centre y 1240, rotated −3°, lands at 0.44 s.
  - **How each lands:** it drops 120 px with scale 1.15 → 1 and opacity 0 → 1 over 0.22 s (ease-out), then squashes about 4% for 0.12 s, like the h1 slips.
- **1.45–1.85 s:** all three slide to centre y 1030, scale to 0.25 and fade to 0 (ease-in).
- **At 1.70 s:** the app icon `design/branding/icon-1024.png` (240px, radius 54, shadow `0 26px 50px #1A242E33`) pops in at centre (540, 1030), with the `back` ease from 0 to 1 over 0.42 s.
- **Sounds:**
  - `slip-1` at 0.0, `slip-3` at 0.22 and `slip-5` at 0.44, each −16 dB.
  - `whoosh-soft` at 1.45, −20.
  - `pop-1` at 1.70, −16.

**h3: Instant demo** (money body only).
- **No drawn opening.** T0 = 0, WHIP = 0. The money take starts at START = max(label('Dialog'), ev.speechAt − 0.35), and the camera starts fully on the `sheet` shot: the first entry of `moves` is `[0, 'sheet', 0]` for h3.
- **First caption:** replaces "Just say what you spent." with `Log 3 gastos in ${N} seconds.`, where N = Math.ceil(label('₱140') − ev.speechAt). If N > 5, STOP and report.
- **Timer pill** under the caption: centred, top 290 px, white #fff, radius 999, padding 14px 34px, the paper shadow. Its text is JetBrains Mono 700 52px, charcoal, showing `X.X s`. It counts from 0.0 at take time ev.speechAt up to label('₱140'). It then holds that value, and the pill turns #3CA06B with white text over 0.15 s. The pill fades out with the first caption.
- **Sounds:** none of h1's hook sounds and no `whoosh-long` (it's the first frame). Add `pop-2` at the moment the timer stops, −16, duck 3. All money-body sounds stay, via tl().

**h4: The number.**
- **Label:** "SAFE TO SPEND TODAY", JetBrains Mono 700 38px, #6C7883, letter-spacing .06em, centred, top 600. It's there from 0.0.
- **Number:** a ₱ in Roboto 700 150px, then the digits in Outfit 700 230px, charcoal, letter-spacing −.03em, centred, top 680. It counts from 0 to the per-day figure between 0.1 and 1.0 s (ease-out cubic), with thousands separators.
  - Take the figure from the money take: the label matching `/^₱([\d,]+) a day/`.
  - Assert it is `1,228`. If not, STOP and report.
- **Line:** "a day, until sahod." at 62px/600, charcoal, the period #CC4D3C, centred, top 960. It rises 30 px and fades in over 0.3 s from 0.95 s.
- **No caption** on this hook (the number is the headline).
- **Sounds:** `ratchet` at 0.1, −20. `pop-1` at 1.0, −16.

**h5: Taglish.**
- **The real screen** `docs/store-screenshots/screens/f1_listening_tasks.png` (1236×2628) in the same phone frame as the body (#phone styling). It holds the transcript "Remind me to call Ate Joy bukas at 4, then Grab papunta office 180, tapos lunch 250" and the TASK and MONEY cards under it.
- **Framing:** the screen at S = 2300, placed so the transcript's top line sits at about y 560.
  - **Measure** the transcript's top as a fraction of the screen's height, and use that fraction as ay with py = 560.
  - A slow push-in multiplies S by 1.0 → 1.05 over 2.4 s (linear), anchored at that same point.
  - Caption band: scrim solid to 330 (`sc: 330`).
- **Caption:** "Taglish? Gets niya." from 0.1.
- **Ring:** at 1.0 s, a coral `#hl` ring around the TASK and MONEY cards together, as one box from the TASK label to the bottom of the last money card. Measure the box. It runs for 1.4 s; hold it at full opacity until the whip.
- **Sounds:** `swish` at 0.0, −18. `pop-1` at 1.0, −16.

**h6: Offline.**
- **Caption:** "Naka-airplane mode? Gumagana pa rin." from 0.1.
- **The tile:** a 640×200 pill (radius 100), centred at (540, 900), with the paper shadow. Inside, from the left:
  - a 140px circle with the Material Icons Round icon `flight` (70px);
  - the label "Airplane mode" (58px/600);
  - under the label, the state word (40px/400).
- **Off** (until 0.55 s):
  - tile #fff;
  - circle #E8E6E1 with a charcoal icon;
  - label charcoal, and the state "Off" in #6C7883.
- **The tap:** at 0.45 s, a press circle over the icon. It's 120px, filled #1A242E33, scale 0.85 → 1 over 0.12 s, and gone by 0.75 s.
- **On** (it switches over 0.2 s from 0.55 s):
  - tile #1A242E;
  - circle #CC4D3C with a white icon;
  - label #fff, and the state "On" in #ffffffb3.
- **The pill:** at 1.2 s it pops in with the `back` ease over 0.42 s: white, radius 999, the paper shadow, centred at (540, 1140). It holds a 22px #3CA06B dot, then "Your voice stays on your phone" (46px/600, charcoal).
- **Sounds:** `click` at 0.55, −15. `pop-1` at 1.2, −17.

## The bodies

**money.** Exactly the money body in compose_money.mjs, with nothing changed: the segments, SHOT (including home `sc: 330`), moves, captions, RINGS and every sound cue. When a hook other than h1 is used, the body's first segment still starts at the take's PRESS moment (the + press), and only h3 changes the start, as described above.

**day.** The take is `build/launch_video/take4` (738 frames, 24.6 s, events.json). Port the app part of compose.mjs's ending B. That means the segment that runs to swipe.t + swipe.dur + 1.7, JUMPS at clocks[0] and clocks[1], the time-jump blur and the rolling clock pill (with its exact look and text from compose.mjs), restyled for the grid:
- The clock pill is a white pill with the paper shadow and charcoal text, at the same position as in compose.mjs.

Captions, with the texts from tool/launch_video/captions.mjs:
- `taglish` "Taglish is fine.": from T0 + WHIP + 0.1 to tlOf(label('Text')) + 0.25.
- `sorts` "Typed sorts it.": to tlOf(tapSave.t). On screen this is captions.mjs's text, not the wordmark, so the capital T stays.
- `peso` "₱ for today, until payday.": from tlOf(label('List saved · ₱250.00 logged')) + 0.15 to tlOf(tapDone.t).
- `tidy` "It tidies itself.": to JUMPS[0] − ROLL.
- The clock pills, as in ending B.
- `falls` "Nothing falls through.": to the body's end.

Shots and moves are compose.mjs's (wide, sheet, home, day), each with an `sc` value:
- **home** and **day:** `sc: 330`, so captions sit on solid cream.
- **wide** and **sheet:** `sc: 0`.

Rings (coral #hl, RING_DUR 1.9, starting 0.1 s after the tap):
- around compose.mjs's UPNEXT box at tapDone;
- around `row(tapMama)` at tapMama.

Each ring must fit before the next jump; keep the polish runbook's assert pattern.

take4's taps are named as in compose.mjs line 110: `[tapCreate, tapCheck, tapSave, tapDone, tapMia, tapMama, tapKids, tapMeralco]`. tapCheck is the sheet's Done check, and tapSave is Save. Here, PRESS = tapCreate.t + 0.05, as in compose_money.mjs, and the day body starts at the + press just as the money body does.

Sounds (each one goes through tl(); skip any that are null):

| Cue | At | dB | Extra |
|---|---|---|---|
| `tap` | PRESS | −18 | |
| `swish` | label('Dialog') − 0.05 | −17 | duck 4 |
| `pop-1` | label('TASK') | −15 | |
| `pop-2` | label('Text') | −19 | |
| `pop-3` | label('₱250') | −18 | |
| `tap` | tapCheck | −16 | |
| `click` | tapSave | −17 | |
| `tap` | tapDone (Up next's Done) | −16 | |
| `whoosh-soft` | label('List saved · ₱250.00 logged') | −24 | |
| `whoosh-long` | each JUMP | −20 | |
| `click` | each later Done tap (tapMia, tapMama, tapKids) | −15 | |
| `pop-2` | each later Done tap (tapMia, tapMama, tapKids) | −19 | |
| `swish` | swipe.t + 0.05 | −14 | duck 6 |
| `pop-1` | each ring start | −16 | duck 4 |

**notes and tour: still bodies.** These are built from real screens in `docs/store-screenshots/screens/` (1236×2628, the same aspect as the takes):
- **The beat:** the body is a list of beats. Each beat shows one screen in the #phone frame for `dur` seconds, under its own caption.
- **Framing:** each beat has a shot { S, ay, py, sc }, with a push-in that multiplies S by 1.0 → 1.04 over the beat, anchored at (ay, py).
- **The ring:** each beat has one ring box (fractions of the screen), shown from beat start + 0.35 for min(1.6, dur − 0.45) s.
- **Beat change:** the new phone slides up from y + 1920 to its place over 0.28 s (ease-out cubic), over the old one. The old phone then disappears.
- **Caption change:** the next caption replaces the old one as body captions do now (fade in over 0.12 s).
- **The first beat** arrives with the hook's whip, like the take bodies.
- **Measure** S, ay, py and the ring box for each beat. Aim for the ringed element filling about 70–90% of the frame's width, its middle near y 950, and the caption on solid cream above it (use `sc` as needed).
- **Sounds:** `whoosh-soft` −21 at each beat change minus 0.05 (skip the first). `pop-1` −16, duck 3, at each ring start.

**notes** (4 beats, 2.6 s each):

| Screen | Caption | Ring around |
|---|---|---|
| n_listening | Talk it out. | the transcript block ("Supplier call. They can deliver…") |
| n_review | It turns into a clean note. | the note: title "Supplier call" and its body text |
| n_notes | Every note, in one place. | the list item "Notes from the supplier call" |
| m_ledger | Even your gastos. | the box with Expenses, Income and Net |

**tour** (7 beats, 2.3 s each):

| Screen | Caption | Ring around |
|---|---|---|
| f1_listening_tasks | Say it. Typed sorts it. | the TASK and MONEY cards, as one box |
| home_609pm | ₱ for today, until payday. | the ₱1,228 a day row |
| t_swipe_done | Swipe it done. | the first row under "Today", with the Done chip |
| f6_list | Lists that tick off. | the five task rows |
| n_notes | Notes, from your voice. | the first two note items |
| m_budgets | See what's left. | the Food budget card |
| n_listening | All on your phone. | the green "On this phone" badge, top right of the sheet |

("Typed sorts it." is caption text, not the wordmark.)

## The end cards

- **checklist:** exactly as in compose_money.mjs on the grid. That covers the CSS overrides, the DRAW_SRC colour swap and the `typed.` wordmark.
- **sayit:** `OUTROS.sayit`, adapted to the grid by the same method:
  - Text that sits on the ground becomes #1A242E: `.l1`, `.l2` and any `#fff` text not inside the dark bar.
  - Accents on the ground become #CC4D3C: the caret, and the coral the bar morphs into. That second one is set inline in draw: swap its target rgb from (255, 122, 102) to (204, 77, 60) with an asserted source replacement, like DRAW_SRC.
  - The dark voice bar keeps its app colours.
  - If its html has `T<span>y</span>ped`, replace it with `typed<span>.</span>`.
  - Shadows become the paper shadow.
  - Its sounds: the same sample set as the checklist card. Click and pop for its taps and lands, `whoosh-soft` before the lockup, `swoosh-in`, `boom` and `place` on the lockup, and `pop-1` on Link in bio, at checklist's levels. Time them to sayit's own moves (read its `sfx(B)` for the moments).

## The reels to make (10)

| # | hook | body | outro | Tests |
|---|---|---|---|---|
| 1 | h1 | money | checklist | hook (the baseline) |
| 2 | h2 | money | checklist | hook |
| 3 | h3 | money | checklist | hook |
| 4 | h4 | money | checklist | hook |
| 5 | h5 | money | checklist | hook |
| 6 | h6 | money | checklist | hook |
| 7 | h2 | day | checklist | feature (compare with #2) |
| 8 | h2 | notes | checklist | feature (compare with #2) |
| 9 | h2 | tour | checklist | feature (compare with #2) |
| 10 | h1 | money | sayit | end card (compare with #1) |

## Phase A: build and stills (then STOP)

**A1.** Precheck:
- `build/launch_video/take-money` has 549 frames.
- `take4` has 738 frames, plus events.json.
- All 9 screens named above exist (f1_listening_tasks, n_listening, n_review, n_notes, m_ledger, home_609pm, t_swipe_done, f6_list, m_budgets).
- `design/branding/icon-1024.png` exists.
- `docs/launch-video/audio/sfx/` holds every cue named here.

If anything is missing, STOP.

**A2.** Write reel.mjs (and any reel_*.mjs). `node --check` every new file.

**A3.** For each of the 10 reels:
1. Run it with `ONLY=0.6` to get the check times.
2. Render stills at: every `hook` time, every `rings` and `beats` time, and c1, c2 and c3.
3. Make a contact sheet: `docs/launch-video/renders/v2/reels/check/<hook>-<body>-<outro>.jpg`. It has the stills in time order, each 270×480, with its time in seconds written above it.

**A4.** Check every reel's stills. Write PASS or FAIL for each, per reel, with frame paths:

| # | Check |
|---|---|
| R1 | Ground: cream with the faint grid and no grain or specks (look at a 300×300 crop of bare ground at full size). No indigo ground anywhere. |
| R2 | Captions: centred, charcoal, red final mark, balanced lines, readable, with solid cream behind the text (never the dark phone). |
| R3 | Rings: each encloses exactly the element named in this runbook, with an 8–20 px gap, and cuts through no text. |
| R4 | Hook: what this runbook describes for it is there and legible. h3: the caption's N matches the timer's final value rounded up. h4: the number reads ₱1,228. |
| R5 | Safe area: no text, chip or card below y 1560 or right of x 1020 (phones excepted). |
| R6 | Copy: no "Typed" wordmark with a capital T, no tagline, no "encrypted". On the end card: icon, typed., chips (checklist) or sayit's lockup, and Link in bio. |
| R7 | `total` ≤ 30 s. |

You may fix your own implementation and re-render until a check passes. You may not change any design value given in this runbook. Two failed attempts on the same check: leave it FAIL.

**A5.** STOP. Your report:
1. The files you created.
2. The 10 contact-sheet paths, each with that reel's total.
3. The R1–R7 table per reel.
4. The measured shot and ring values for h5, notes and tour.
5. Any deviation, with its reason.

Don't start Phase B.

## Phase B: full renders (only when told to continue)

**B1.** For each of the 10 reels:

```bash
STEMS=1 node tool/launch_video/reel.mjs <hook> <body> <outro>
python -E tool/launch_video/cue_check.py build/launch_video/reel-<hook>-<body>-<outro>/timeline.json build/launch_video/reel-<hook>-<body>-<outro>/mix.wav
ffmpeg -hide_banner -nostats -i docs/launch-video/renders/v2/reels/typed-reel-<hook>-<body>-<outro>-novoice.mp4 -af ebur128=peak=true -f null - 2>&1 | grep -A14 Summary | grep -E "I:|Peak:"
```

**B2.** Pass criteria per reel:
- Integrated loudness between −14.5 and −13.3 LUFS.
- True peak ≤ −1.0 dBFS.
- No cue that this runbook added (hooks, day, still bodies, sayit) reads MASKED.

For a MASKED new cue:
- raise it 3 dB (never above −12) and add duck 2 (or 2 more, up to 6);
- re-render that reel;
- at most 2 rounds per reel, then report what's still masked.

Don't change the money body's existing cues.

**B3.** Report:
1. A table: reel, MP4 path, duration, size, LUFS, true peak, and the masked cues (or none).
2. Every level change you made.
3. Any deviations.

Nothing else.

## Addendum after review of Phase A (2026-12-13)

Apply these four fixes, re-render the stills named for each, and check them. Then run Phase B for all 10 reels.

1. **h3's first frame.** Frame 0 currently shows Home with the + press, and no caption. The hook has to open on the voice sheet, already fully open, with the caption and timer showing.
   - Set START = label('Listening…') + 0.4.
   - Show the caption from t = 0 with no fade-in (in = 1).
   - Show the timer pill from t = 0, reading "0.0 s" until it starts counting at ev.speechAt (if START > ev.speechAt, it starts counting from START − ev.speechAt).
   - Check frame 0 (still 0.0): the sheet is fully up, the caption "Log 3 gastos in N seconds." is there, and the pill shows.
   - If the sheet is still moving at frame 0, add 0.1 s to START and check again. Never go past the first word showing (ev.speechAt + 0.35 − 0.1). If you can't meet both, report it.
   - N stays as defined: label('₱140') − ev.speechAt, rounded up.
2. **day: rings never cross a time jump.**
   - Each ring's length = min(RING_DUR, nextJump − ringStart − 0.1), where nextJump is the first JUMP after the ring starts. A ring with no later jump keeps RING_DUR.
   - Re-render the two ring stills and confirm each ring is gone before its jump's blur starts.
3. **tour beat 1 (f1_listening_tasks).**
   - Use h5's framing at S 2100: ay = 0.4829 (the top of the transcript), py = 560, sc 330. Keep the same ring box.
   - Check that the whole transcript shows from "Remind me to call Ate Joy bukas at" onwards, with no line under the caption band.
4. **tour beat 7 (n_listening, "All on your phone.").**
   - Drop the 3600 zoom and the horizontal anchor. Use S 2100, centred like the other beats, with ay = the badge's middle (0.722) and py = 950.
   - Ring the badge with a 12 px gap. A small ring is correct here, so the 70–90% width aim doesn't apply.
   - Check that no transcript words are cut at the frame's left or right edge.

Report as in A5 for these four fixes (stills and PASS/FAIL), then as in B3 for all 10 reels.
