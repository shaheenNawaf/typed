# RUNBOOK: refresh the kept videos to the current app (2026-12-21)

**Kept, per the user's picks:**
- P2: the money ad on the paper grid;
- P3: all 10 trial reels;
- P4: formats A (Storytime), B (Chat skit) and C (Type vs say race).

The loops (P5) and Talk it (P6) are already current: they were recorded from the Dec 20 snapshot, and no `lib/` file has changed since.

**Why a refresh is needed:** every kept video uses app images made on Dec 11–15, before these app changes (FEATURES-shown.md, "Changed in the app"):
1. the Home title is the month ("December"), not the weekday;
2. the "UNTIL PAYDAY" label is gone from the money card;
3. the timeline's now-pill is a dot, so Home shows no time;
4. notes are rich text.

Agents are Sonnet 5.5 at medium effort, as before: Rhea, Milo, Sonny, Quinn and Pia. Opus reviews at each gate.

## Global rules

- Never run git add, commit, stash or checkout. Never edit lib/, test/, integration_test/, pubspec.*, android/ or ios/ **in the repo**.
- **Never write to `docs/store-screenshots/`.** The App Screenshots session owns it, and the store frames use it.
- Don't overwrite the old renders. New renders go to `docs/launch-video/renders/v3/` in the same subfolders and with the same file names.
- **No redesign.** Same scripts, same timings, same captions. Only the app images change. If an old caption or beat no longer fits the new screens, STOP and report it. Don't rewrite it.
- If the same failure happens twice, STOP and report.
- `SNAP` = C:/Users/shahe/personal-projects/typed-loops-snap, the current app (see SNAPSHOT.txt). `B` = build/launch_video.

## R1 Rhea: new app images (STOP at the end for Opus)

1. **Takes.** Re-record the two takes from the current app, with the **exact same** record.mjs commands and env that made the old ones (see FLOW.md and RUNBOOK-money-*.md, plus `take.json` / `loop.json` / `events.json` inside each old take):
   - `B/take-money`, re-recorded to `B/take-money-v2` (the `money` mode);
   - `B/take4`, re-recorded to `B/take4-v2` (the `day` mode, as used for endings A and B and the day, tour and notes reels).

   Then:
   - report the frame counts and every event/mark time, old vs new;
   - check the frame counts match;
   - flag any event time that moved more than 1 frame.
2. **Screens.** The PNGs in `docs/store-screenshots/screens/` came from `integration_test/store_shots_test.dart`. The command is in memory: `flutter drive --driver=test_driver/store_shots.dart --target=integration_test/store_shots_test.dart -d web-server --browser-name=chrome --headless --browser-dimension=412x876@3`, which needs chromedriver on port 4444.
   - **Run it in SNAP**, not in the repo. The test uses `_pinDemoDay()`, Fri 11 Dec 18:09.
   - Then build `B/screens-v2/`, holding **every** PNG name that reel.mjs, formats.mjs and compose_money.mjs read from `docs/store-screenshots/screens/` (grep the three scripts for `screen:` / `scr(` / `screens/`). Each file is the new capture of the **same screen**. Match old to new by the store_shots name, using the store-screenshots memory notes (f1_listening_tasks, f2_listening_money, f3_finance, …) and a visual check.
   - If an old screen has no new counterpart (for example a hand-made one such as `lt_*` or `v_listening_lunch` from Dec 15), list it and say how it was made, if you can find out. Don't invent one.
3. Write `B/refresh-r1.md`:
   - a table of every screen: old file, new file, how it was matched, and which of changes 1–4 are visible;
   - the take comparison;
   - a contact sheet, `B/refresh-r1.jpg`, of old vs new pairs.
4. STOP and report.

## R2 Milo: renders (after Opus's OK on R1)

1. Add **additive** env overrides to the three scripts, so that the old renders reproduce exactly when the overrides are unset:
   - `TAKE_MONEY` (default `B/take-money`);
   - `TAKE_DAY` (default `B/take4`);
   - `SCREENS` (default `docs/store-screenshots/screens`);
   - `OUT_ROOT` (default `docs/launch-video/renders/v2`).
2. Render with `TAKE_MONEY=B/take-money-v2 TAKE_DAY=B/take4-v2 SCREENS=B/screens-v2 OUT_ROOT=docs/launch-video/renders/v3`:
   - the money ad: `BG=grid`, the same command that made `typed-saan-napunta-checked-off-bg-grid-novoice.mp4`;
   - all 10 trial reels (RUNBOOK-reels.md commands);
   - formats A, B and C (RUNBOOK-formats*.md commands).

   Use the scripts' own sound steps, exactly as the earlier runbooks ran them.
3. Watch for the **day body**: its "clock pill rolls" time-jump beat has nothing to roll now, because the pill is a dot. Render as is, then report what that beat shows.
4. Report each output's duration (old vs new) and a 1 fps contact sheet per video, old row above new row.

## R3 Sonny: sound check

For every v3 output:
- run `cue_check.py` the way the earlier runbooks did;
- measure LUFS and TP on the MP4.

Report masked cues, old vs new. Only if a cue is **newly** masked, retune it with the existing tools (fmt_tune / LVL), as the formats runbook did.

## R4 Quinn: QA (read-only, except `B/refresh-qa/`)

For each v3 video:
- changes 1–4 show wherever that screen appears;
- no leftover old screen (no weekday Home title, no "UNTIL PAYDAY", no time in the now-pill);
- every on-screen caption is still true of the screen under it (₱ figures, "4 days to payday", labels);
- duration within 1 frame of the old one;
- loudness and TP within limits.

Then:
- give the day body's time-jump beat its own verdict;
- write a PASS/FAIL table.

## R5 Pia: page

In "Typed video library" (slug 5f0854e7-53b2-4f00-a876-293e1d38164a; read mode owner, so don't pass `shared_live`), swap the kept P2–P4 cards to web copies of the v3 renders, with new posters, and set their status chip to "Refreshed · Dec 21". Leave everything else as it is.

## Round 2 (2026-12-21, the user's decisions)

**Decisions:** D (Receipt) and F (Satisfying) are cut. E (listicle) and I (slideshow) are kept. **E and C get a layout pass**, because the user said "crammed and mis-aligned" (E) and "too cramped and claustrophobic" (C). Only layout changes: same captions, same words, same timings, same screens, same music.

All renders use the v3 sources: `TAKE_MONEY=B/take-money-v2 TAKE_DAY=B/take4-v2 SCREENS=B/screens-v2 OUT_ROOT=docs/launch-video/renders/v3`.

### R6 Milo: `formats.mjs`, E and C layout, then renders of E, C and I

Canvas 1080×1920. Text font is Outfit, ink #1A242E, accent #CC4D3C, on the existing paper grid ground.

**What's wrong now (Opus's review of the frames):**
- **E:**
  - the numeral and its text are a left-heavy group with a big empty right side;
  - the text's top is not aligned to the numeral;
  - #3 wraps to three lines ("naka-airplane / mode.") and runs into the "Airplane mode: On" pill;
  - the header sits on top of the phone window with almost no gap;
  - item 2 uses a full phone at a different height from items 1 and 3.
- **C:**
  - everything is edge to edge, with about 16 px side margins;
  - the headline, the "type it" bar, the sheet, the "say it" bar and the phone window touch each other;
  - the phone window is cut flat at the edges and the bottom;
  - "×4" is jammed against the timer.

**E, new rules:**
1. **Side margins:** nothing closer than 72 px to the left or right edge.
2. **Item header (items 1–3):** one horizontally centred group, laid out the same way on all three items:
   - the numeral: Outfit 700, 200 px, #CC4D3C;
   - a 36 px gap;
   - a two-line text column: line 1 Outfit 400 at 56 px, line 2 Outfit 700 at 64 px, line-height 1.1, left-aligned within the column, with the coral period on line 2 as now.
   - **Vertical alignment:** the text column's vertical centre equals the numeral's cap-height centre.
   - **Explicit line breaks, no other wrapping:**

     | Item | Line 1 | Line 2 |
     |---|---|---|
     | #1 | naiintindihan | Taglish ko. |
     | #2 | sinasabi kung magkano | lang pwede today. |
     | #3 | gumagana kahit | naka-airplane mode. |

   - If any line is wider than 700 px, shrink both line sizes on **all three items together**, 4 px at a time (minimum 48/52), until the widest line fits.
   - The header band's top is at y = 160 on every item.
3. **Hook header (item 0):** three lines, centred, max width 900 px, `text-wrap: balance`, top at y = 160.
4. **Below the header:**
   - On every item, the phone or window top sits **140 px below the header band's bottom**.
   - Items 1–3 use the same top y. Item 2's full phone uses that same top y.
   - Item 3's "Airplane mode: On" pill is centred in that 140 px gap: 24 px or more below the text and 24 px or more above the window.
5. **Assertions:**
   - no text box overlaps another element;
   - every gap between text, pill and window is at least 24 px;
   - the side margins are at least 72 px;
   - no header line wraps.

**C, new rules:**
1. **Side margins:** at least 64 px.
2. **Headline:** two lines, centred (line 1 Outfit 400 at 60 px, line 2 Outfit 700 at 68 px), top at y = 150. The end-frame headline ("type it: 21.8 s / say it: 3.8 s.") uses the same box.
3. **Two cards** stacked below the headline, with **56 px** from the headline to the first card and **40 px** between the cards. Each card is white, radius 28, inner padding 28, with the existing paper shadow.
   - **Card header row** (both cards): the label on the left (Outfit 600 at 44 px: "type it" / "say it"; "done" follows the label with a 16 px gap, as now). On the right, the timer pill (JetBrains Mono 700 at 56 px, its existing colours). The "×4" badge sits left of the timer with a 20 px gap. The row is 88 px tall and everything in it is vertically centred.
   - **"type it" card:** below the header row, 20 px gap, then the sheet:
     - a header row plus 3 data rows, each 56 px tall, with text at 34 px;
     - column widths 45 % / 20 % / 35 %;
     - cell padding 16 px;
     - the cursor and input box drawn inside its cell, 4 px inset.
   - **"say it" card:** below the header row, 20 px gap, then the phone screen. It is clipped in a rectangle with radius 36, filling the card's inner width. Its height runs to the card bottom, and the card bottom is at y ≤ 1800. The screen keeps its aspect ratio: crop the bottom, don't squash it. Keep the current crop's top, so the sheet's transcript and cards stay in view.
4. **Assertions:**
   - nothing touches: gaps are at least 20 px inside cards and 40 px between cards;
   - side margins are at least 64;
   - card 2's bottom is at y ≤ 1800;
   - the transcript line and all three money rows are visible in the say-it window at 7.5 s.

**Then:**
1. **Stills first:**
   - E at 0.8, 2.5, 4.2, 6.0, 8.2 and 10.0 s;
   - C at 0.5, 2.5, 5, 7.5, 10, 12.5 and 14.5 s.

   View the sheets, fix anything off, and report with the sheets.
2. **Full renders:** E and C, plus the I slideshow (layout unchanged, only the v3 sources), into `renders/v3/formats/` (and `slideshow/`, `slideshow/carousel/`).
3. **Re-tune:** a format re-render rebuilds its `timeline.json`, so **run `fmt_tune.py E 5` and `fmt_tune.py C 5` afterwards and re-mux**, as Sonny did in R3.

### R7 Sonny

For E and C:
- run cue_check;
- measure LUFS and TP on the MP4;
- compare with v2.

The masked counts must not be worse than v2 (C had 3 masked taps; give E's v2 count). Retune only if they are.

### R8 Quinn (read-only, except `B/refresh-qa/round2/`)

For E and C:
- the layout assertions above, measured on the rendered frames: margins, gaps, overlaps, line counts;
- the alignment of E's numeral and text;
- the R4 checks (changes visible, captions true, duration, loudness).

For I, check that slide 4 shows the current Home.

Then give one sentence per video on whether it still feels cramped, and write a PASS/FAIL table.

### R9 Pia

In "Typed video library":
- swap E, C and I to the v3 renders, with status "Refreshed · Dec 21" (E and C: "Refreshed + new layout · Dec 21");
- set D and F's status chip to "Cut · Dec 21";
- leave the picks alone.

### R6b Milo: fixes after Quinn's R8

1. **E's header group is off-centre by 20–38 px, and item 1's numeral gap is 77 px.** The layout was measured before the font loaded, and it used advance widths, not ink.
   - Measure **after `document.fonts.ready`** and after a forced layout. Use the **ink boxes**: draw each line on a canvas and take its actual bounding box, or use a Range's getBoundingClientRect on the text plus the glyph's measured ink bounds for the numeral.
   - The gap is **36 px from the numeral's ink right edge to the text column's ink left edge**, on all three items.
   - Centre the group by its **ink** box: the left and right margins must be equal within 2 px.
   - Log the measured ink boxes in layout.txt.
2. **C's say-it window cuts the app's nav icons at the bottom.**
   - End the window's source crop **24 source px below the bottom of the Kape row** (Kape ends at about y 2352 in take-money-v2 frame 176, so the crop bottom is about 2376). Keep the same scale, so the window gets shorter.
   - Card 2's bottom = window bottom + 28. That leaves free space under card 2, which is intended.
   - Nothing of the nav, and no FAB, may show at any frame. Check the frames at 0.5, 2.5, 7.5 and 14 s.
3. Stills, then full renders of E and C, then `fmt_tune.py E 5` and `fmt_tune.py C 5`, and re-mux.
   - Report the new ink margins (left and right) and gaps per E item;
   - C's window crop bottom and card-2 bottom;
   - the masked counts, LUFS and TP.
   Don't touch any other format's folder this time. Render E and C only.
