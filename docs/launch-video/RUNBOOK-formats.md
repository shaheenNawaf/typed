# Runbook: seven different reel formats (A–F, plus the slideshow I)

Written 2026-12-14 for Sonnet 5.5 (medium effort). The 10 trial reels in `docs/launch-video/renders/v2/reels/` all share one template, and the user said they "absurdly look the same". This pass builds formats that differ from each other in picture, pacing, sound and hook. Every text, colour, timing and source is fixed here. Where it says "measure", you find the value, and a check decides whether it's right.

There are two phases with a stop between them, as in RUNBOOK-reels.md: **Phase A** builds everything and renders stills, then STOP and report. **Phase B** (full renders) runs only when you're told to continue.

## Hard rules

Same as RUNBOOK-reels.md:
- Run from the repo root. Never `cd` into build/ or docs/.
- No git, installs, downloads, TTS or AI video. Use `python -E`.
- No voice audio. No people on screen.
- Copy:
  - The wordmark is **typed.** (lowercase).
  - Never use the word "encrypted".
  - No end-card tagline.
  - No emoji anywhere (headless Chrome renders them inconsistently).
- Create only `tool/launch_video/formats.mjs` and helpers named `tool/launch_video/fmt_*.mjs` or `fmt_*.py`. Read and import from reel.mjs, reel_beats.mjs, outros.mjs, compose_money.mjs and mix.py freely, but don't edit them.
- **Don't imitate a real product's look:**
  - The chat in B is generic: no Messenger or Viber blue, no real app's header.
  - The spreadsheet in C is generic: no Excel or Google Sheets green or logo.
- Report every failed check plainly, with its frame path.

## The builder: `tool/launch_video/formats.mjs`

- **CLI:** `node tool/launch_video/formats.mjs <A|B|C|D|E|F|I>`
- **Env:** `ONLY=<secs>` renders stills; `STEMS=1` passes through to mix.py.
- **How it renders:** like reel.mjs: a 1080×1920 page drawn frame by frame at 30 fps by `window.render(st)`, screenshot per frame, then mix.py, then ffmpeg (crf 17, AAC 192k).
- **Outputs:**
  - work folder `build/launch_video/format-<X>/`;
  - MP4 `docs/launch-video/renders/v2/formats/typed-format-<X>-<slug>-novoice.mp4`, with slugs A storytime, B chat, C race, D receipt, E listicle, F satisfying;
  - I writes PNGs instead (see I).
- **On every run it prints:** `check times {"stills":[...],"total":T}` with the times the checks below need.
- **Takes and screens:**
  - Takes: `build/launch_video/take-money` (549 frames, events.json) and `build/launch_video/take4` (738 frames).
  - Screens: `docs/store-screenshots/screens/*.png` (1236×2628).
  - Reuse reel.mjs's phone frame, camera maths and `#hl` ring (coral #FF7A66 on the dark app screens), plus reel_beats.mjs's measured boxes where a screen repeats. For any new ring, measure the box.
- **Music:** each format uses its own bed from `build/launch_video/beats.json`, fitted to the video's end as reel.mjs does, at lvl −21:
  - A `easy-exhale`
  - B `sunny-ride-home`
  - C `checked-off`
  - D `sunset-on-edsa`
  - E `everythings-sorted`
  - F `easy-exhale` at lvl **−32** (sound effects lead in F)

  If a bed's fitting fails, STOP and report.
- **Sound effects:** only the samples in docs/launch-video/audio/sfx/.
- **Safe area:** all text, chips and cards stay inside x 60–1020 and above y 1560.

**Shared styles:**
- **NT (native text):**
  - the h1 hook's POV box style: TikTok Sans 600, 58px/1.38, text #161823 on #fff boxes;
  - padding 5px 22px 7px, radius 14, `box-decoration-break:clone`, centred, lines balanced;
  - it pops in with scale 0.9 → 1 and opacity 0 → 1 over 0.12 s.
- **BC (brand caption):** reel.mjs's `.cap`, Outfit 78/700, centred, balanced. Charcoal with a #CC4D3C final mark on light grounds; white with a #FF7A66 final mark on the dark ground.
- **Light ground:** reel.mjs's cream grid.
- **Dark ground:** #141A20 with a 1.5px #ffffff09 grid every 56px from (0, 0).
- **End card (every format except I), 2.4 s on the format's own ground:**
  - the app icon (168px, radius 38);
  - beside it the wordmark "typed." (Outfit 600 168px; charcoal with a #CC4D3C period on light, white with a #FF7A66 period on dark);
  - under them a "Link in bio" pill (white with charcoal text on light; charcoal #1A242E with white text on dark);
  - the motion is outros.mjs's `lockIn` (icon springs, wordmark rises, pill pops);
  - sounds: `swoosh-in` (peak at lock + 0.12), `boom` −17 and `place` −20 at lock + 0.12, and `pop-1` −16 on the pill. These are checklist's lockup cues.
  - No chips and no tagline.

## A: Text storytime (about 18 s), dark story over the app

- **Background for the story lines:** the real screen `home_609pm.png`, filling the frame (cover), blurred 22px, dimmed with #000 at 55%, slowly panning 60 px upward over the story part.
- **Lines** (NT, stacking from top 300 with 18 px gaps; each appears on a music beat, about 1.4–1.8 s apart):
  1. "nag-sahod ako nung 1st"
  2. "day 11 pa lang"
  3. "₱5,090 na nagastos ko"
  4. "saan napunta??"
- **After line 4:** hold for 1 beat, then all four lines drop away (fall 80 px and fade, 0.25 s).
- **Line 5:** "kaya sinasabi ko na lang gastos ko".
- **The take, 1 beat later:** the phone rises (reel.mjs whip style) with the real money take from START (as in reel h3) to label('₱140') + 0.6, at the `sheet` shot. Line 5 stays above it.
- **Next:** the phone switches (slide up, 0.28 s) to `m_categories.png`, with the Top categories ring (reel_beats.mjs box), and the NT line "kalahati pala, Food" (accurate: Food is 53%). 2.4 s.
- **Then:** `home_609pm.png` (sharp now) with the ring on the ₱1,228 a day row, and the NT line "ngayon alam ko na: ₱1,228 a day hanggang sahod". 2.6 s.
- **End card** on the dark ground.
- **Sounds:**
  - `click` −16 at each story line;
  - `whoosh-soft` −20 when the lines drop;
  - `swish` −17 when the phone rises;
  - the money take's own card pops (`pop-1`, `pop-2`, `pop-3` as in compose_money.mjs);
  - `pop-1` −16 with duck 3 on each ring.

## B: Chat skit (about 18 s), light ground

- **The chat:** a generic chat screen drawn in the page, 900×1320, radius 56, white #fff, with the paper shadow, centred at top 300.
- **Header:** 120px tall, with a grey #E8E6E1 circle holding the initial "J" (charcoal), the name "Ate Joy" (Outfit 600 46px) and "online" (32px #6C7883), plus a hairline under it.
- **Bubbles:**
  - Outfit 44px, max width 620, radius 34, padding 22px 30px.
  - Incoming: left, #ECEAE5 background, charcoal text.
  - Outgoing: right, #1A242E background, white text.
  - Each new bubble pops (scale 0.85 → 1, `back` ease, 0.3 s). Before each incoming bubble, a typing indicator (three dots) shows for 0.5 s.
  - When the bubbles fill the screen, the chat scrolls up.
- **Part 1:**
  - 0.2 in: "uy bayad mo na Meralco?"
  - 1.4 out: "huh. kailan due?"
  - 2.5 in: "BUKAS"
  - 3.3 in: "last month muntik na tayo maputulan ha"
  - 4.5 out: "wait lang"
- **5.2:** the chat slides left and off. take4 comes in at the `sheet` shot, from take time 1.25 (label 'Dialog') to label('TASKPay MeralcoTomorrow') + 0.9. That shows "Remind me to pay Meralco bukas" being transcribed and the TASK card "Pay Meralco · Tomorrow" appearing. BC caption on top: "Sinabi ko lang." No ring.
- **Part 2:** the chat slides back in.
  - out: "naka-remind na. bukas."
  - in: "sana all"
- **Then:** a centred NT chip "kinabukasan" for 0.9 s. Then take4 from take time 20.6 to 22.9 (Saturday: tapping Pay Meralco done) at the `home` shot, with BC "Bayad na." and the ring on the Pay Meralco row at the tap. Measure that box from take4 frames, as reel.mjs's row().
- **Last:** the chat returns.
  - out: "bayad na po"
  - in: "wow. first time"
- **End card** on the light ground.
- **Sounds:**
  - `pop-2` −20 for each incoming bubble;
  - `click` −19 for each outgoing bubble;
  - `whoosh-soft` −20 for each slide;
  - `pop-1` −15 when the TASK card appears;
  - `tap` −15 and `pop-1` −16 with duck 3 at the Meralco tap.

## C: Split-screen race (about 15 s), light ground

- **Title:** NT at top 150, "same 3 gastos. sino mas mabilis?"
- **Panels:** two, side by side under the title: x 50–520 and x 560–1030, top 380, height 1140, radius 40, each with the paper shadow.
- **Labels:** NT chips above the panels at top 300: "type it" over the left and "say it" over the right.
- **Timer pills:** at each panel's bottom inside (JetBrains Mono 700 46px, white pill, charcoal text), counting `0.0 s`.
- **Left panel:** a generic light spreadsheet with a grey #F0EEE9 header row (Item | ₱ | Category, Roboto 30px) and thin grid lines.
  - It types three rows character by character: "Grab | 180 | Transport", "Lunch | 250 | Food", "Kape | 140 | Food".
  - Typing pace: 3 characters a second, plus 0.6 s per cell change, with one typo ("Trasnport") fixed with backspaces. The total comes out of that pace: compute it and show it honestly, ending at about 21 s.
  - A blinking caret marks the cell being typed.
- **Right panel:** the real money take, cropped so the screen's width fills the panel (S = 470 × 876 / 412, about 999). It's anchored so the transcript and the cards sit in the panel's middle; measure ay. It runs from START (reel h3) to label('₱140') + 0.5.
- **The right timer** counts from ev.speechAt to label('₱140') (3.8 s in reel h3) and turns green #3CA06B. At that moment a NT chip "done" pops on the right panel.
- **Fast-forward:** from right-done + 1.0 s, the left keeps typing at 4× speed, with a NT chip "×4" next to its timer. The left timer shows the true simulated time. When the left finishes, its pill shows the final value.
- **Result, 0.4 s later:** both panels shrink to 0.9. A NT line under the title reads "type it: 21.4 s · say it: 3.8 s" (use the real computed values). Hold 1.6 s.
- **End card** on the light ground.
- **Sounds:**
  - `tap` −24 on every 3rd typed character on the left (keyboard ticks, pan −0.4);
  - the money take's card pops on the right (pan +0.4);
  - `pop-2` −14 with duck 3 when the right finishes;
  - `whoosh-soft` −20 at the fast-forward;
  - `click` −15 when the left finishes;
  - `pop-1` −15 on the result line.

## D: Receipt print (about 18 s), dark ground

- **The slot:** a #0A0D10 bar, 760×34, radius 17, centred at top 240.
- **The receipt:** it prints out of the slot downward.
  - Paper #FBFAF6, 660 wide, with a zig-zag bottom edge (12 px teeth) and a soft shadow `0 30px 60px #0008`.
  - Text: JetBrains Mono 700 34px, #1A242E, 48px line height, padding 40px.
  - The paper grows by one line per print step. When the paper would pass y 1500, the whole receipt scrolls up so the newest line stays at about y 1450.
- **Lines, in print order:**
  - "SAAN NAPUNTA?" (centred, 44px)
  - "DEC 1 - 11"
  - a dashed rule
  - the 12 SLIPS entries from compose_money.mjs, in their order, each as name left and "₱" + amount right (name cut to 16 characters) — at 0.22 s per line
  - a dashed rule
  - "TOTAL", then right-aligned "₱5,090.00", at 44px
  - "LEFT TO SAHOD   4 DAYS"
- **After the last line:** hold 0.6 s. Then the receipt tears off with a 3° tilt and a 6 px jump, and falls off the bottom over 0.4 s.
- **Then:** a phone rises with `m_categories.png`, the Top categories ring, and BC (dark) "Ayan. Food pala." 2.6 s.
- **Then:** `m_budgets.png` with the Food budget ring and BC "Ngayon, may limit na." 2.6 s.
- **End card** on the dark ground.
- **Sounds:**
  - `receipt` −19 at the start of printing;
  - `click` −26 on every printed line;
  - `slip-2` −16 at the tear;
  - `whoosh-soft` −20 as it falls;
  - `swish` −17 when the phone rises;
  - `pop-1` −16 with duck 3 on each ring.

## E: Listicle (about 20 s), light ground

- **Title for the whole video:** NT at top 150, "3 bagay na ginagawa ng budget app ko na di ko in-expect".
- **Each item:**
  - a big number "1", "2" or "3" in Outfit 700 180px #CC4D3C, sliding in from the left to x 80, top 470;
  - next to it, a NT line (left-aligned, from x 250, top 520, max width 770);
  - the phone below, top 760, at a measured shot.
  - Items switch with a whip to the left (0.28 s).
- **Items:**
  1. NT "naiintindihan Taglish ko". take4 from take time 1.25 to 5.8 at the `sheet` shot (the transcript of "Remind me to pay Meralco bukas, tapos text Mama mamaya" builds live). 4.5 s.
  2. NT "sinasabi kung magkano lang pwede today". The money take from homeAt − 0.2 to homeAt + 2.6 at reel.mjs's `home` shot, with the ring on the ₱1,228 card. 3.6 s.
  3. NT "gumagana kahit naka-airplane mode". `n_listening.png` with the ring on the "On this phone" badge (reel_beats.mjs's tour beat 7 values). Plus a drawn chip pinned top-right of the phone: a white pill with a Material Icons Round `flight` icon, then "Airplane mode: On" (Outfit 600 34px, charcoal). 3.6 s.
- **End card** on the light ground.
- **Sounds:**
  - `pop-1` −15 for each number;
  - `whoosh-soft` −20 for each whip;
  - the takes' own card pops where they show;
  - `pop-1` −16 with duck 3 on each ring;
  - `click` −17 when the airplane chip appears.

## F: Satisfying (about 15 s), light ground, sound-led

- **Caption for the whole video:** NT at top 150, "pov: your whole day, tapos na".
- **Shots:** a run of tight close-ups from take4. Each is the real app moment, framed very close (S 3400–4200, measured so the action fills about 80% of the width), with a slow push-in (×1.03).
  - Hard cuts between them, each cut on a music beat.
  - Each shot is 1.4–2.0 s and starts 0.4 s before its action.
- **The actions, in order:**
  1. The TASK card pops in the sheet (label 'TASK').
  2. Text Mama joins (label 'Text').
  3. The ₱250 Lunch card (label '₱250').
  4. Up next's Done tap (tapDone).
  5. The Done tap on Pick up Mia (tapMia).
  6. The row tick on Text Mama (tapMama).
  7. The swipe (swipe.t).
  8. The Pay Meralco done tap (tapMeralco).

  Use compose.mjs line 110 for the tap names.
- **The touch ripple:** reel.mjs's touch indicator on every tap.
- **After shot 8:** the caption changes (NT pop) to "sobrang satisfying". Hold 0.8 s on the last frame of shot 8.
- **End card** on the light ground.
- **Sounds (louder, close, crisp; no ducking needed with the quiet bed):**
  - card pops: `pop-1`, `pop-2`, `pop-3` at −12;
  - Done taps: `tap` −11 plus `click` −14;
  - the row tick: `click` −11 plus `pop-2` −15;
  - the swipe: `swish` −11;
  - Pay Meralco: `tap` −11 and `pop-1` −13.

## I: Slideshow (6 PNGs, plus 4:5 copies)

**Output:**
- `docs/launch-video/renders/v2/formats/slideshow/01.png` … `06.png` at 1080×1920.
- The same slides re-laid at 1080×1350 in `.../slideshow/carousel/01.png` … `06.png`. Keep everything inside; scale the phone down as needed.

Light ground, with NT text at top 150 unless stated.

1. NT, centred at about y 700, three boxes: "day 11 pa lang", "₱5,090 na nagastos ko", "saan napunta??". No app on this slide.
2. `m_categories.png` in the phone, with the Top categories ring. NT "so tiningnan ko. kalahati, Food."
3. `f2_listening_money.png` with a ring on the transcript plus the three cards. NT "ngayon sinasabi ko na lang: grab 180, lunch 250, kape 140".
4. `home_609pm.png` with the ₱1,228 ring. NT "tapos sinasabi niya kung magkano lang pwede today".
5. `m_budgets.png` with the Food budget ring. NT "may limit per category, kita mo agad kung magkano pa natitira".
6. The end card's still layout (icon, typed., "Link in bio"), plus an NT line above it: "libre, walang account".

Before writing "libre, walang account", check that it's still true: grep `docs/store-screenshots/build.py` for the "Free" and "No account" frame copy. If it's not there, use the end card without that line and report it.

## Phase A: build and stills (then STOP)

**A1.** Precheck:
- the takes, screens and beds named above exist;
- `beats.json` holds all 5 beds.

**A2.** Write formats.mjs and any fmt_* files. `node --check` each.

**A3.** For each of A–F:
1. Get the check times.
2. Render about 8 stills covering every part, including the first frame (0.0), each text step, each ring, the end card's final frame, and for C, the result.
3. Write a contact sheet to `docs/launch-video/renders/v2/formats/check/<X>.jpg`, with each still at 270×480 and its time labelled.

For I, render the 12 PNGs and a sheet `check/I.jpg`.

**A4.** Checks per format, PASS or FAIL with frame paths:

| # | Check |
|---|---|
| F1 | Frame 0.0 already shows the hook text or picture: never an empty ground or a loading state. |
| F2 | Every NT and BC text matches this runbook exactly, sits inside the safe area, and is readable. NT boxes have no orphan single word on a line. |
| F3 | Rings enclose exactly their element, with an 8–20 px gap. |
| F4 | Each format looks clearly unlike the 10 reels' template: the picture is dominated by its own device (story lines on blur, chat, two panels, receipt, numbers, macro close-ups). |
| F5 | B and C contain nothing that reads as a real brand's app (no Messenger blue, no Sheets green, no logos). |
| F6 | End card: icon, typed., Link in bio; no tagline; correct colours for the ground. |
| F7 | Total between 12 and 24 s. |
| F8 | I: all 12 PNGs exist at the right sizes; nothing is cut off; slide 1 shows no app. |

You may fix your own implementation and re-render. You may not change design values. Two failed attempts on the same check: leave it FAIL.

**A5.** STOP. Report:
1. Files created.
2. The 7 sheet paths, each with its total.
3. The F1–F8 table.
4. Values you measured.
5. Deviations.

## Phase B: full renders (only when told to continue)

**B1.** For each of A–F:
1. `STEMS=1 node tool/launch_video/formats.mjs <X>`
2. cue_check: `python -E tool/launch_video/cue_check.py build/launch_video/format-<X>/timeline.json build/launch_video/format-<X>/mix.wav`
3. Loudness, with the ebur128 line from RUNBOOK-reels.md.

**B2.** Pass:
- Loudness −14.5 to −13.3 LUFS. For F, anything from −16.5 to −13.3 is fine, since it's quieter by design.
- True peak ≤ −1.0 dBFS.
- No MASKED cue: if one is, apply the usual rule (+3 dB up to −12, duck +2 up to 6, at most 2 rounds).

**B3.** Report:
1. A table: format, MP4 path, duration, size, LUFS, true peak, masked cues.
2. Every level change.
3. Any deviations.
