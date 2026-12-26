# Runbook: polish the looks of formats A–F

**Repo root:** `c:\Users\shahe\personal-projects\typed`
**File to change:** `tool/launch_video/formats.mjs` (and `fmt_sheet.py` only if a new still list needs it).
**Run it with:** the existing commands (`node tool/launch_video/formats.mjs <X>`, `ONLY=auto` for stills, `fmt_run.sh`, `fmt_tune.py`).

**Why:** the user said the formats look unpolished, and that E and F "have good points, but the presentation is awful". The same three causes run through all six:

1. **Cropped windows.** App screens are shown through a cropped rounded window (`.win`, `phoneWin`, `win()`). Rows are cut at the edges, and the window floats small with empty ground around it.
2. **F's zoom.** F zooms the 1236 px source to a 3400–4200 px screen, which is up to 1.6× larger than its source. That makes it blurry, and words get cut off.
3. **Small text.** Captions are small, and the frame is mostly empty.

**The fix:** follow real app ads (RevvFi and Copilot Money in the Meta Ad Library) and our own Play Store frames (`docs/store-screenshots/build.py`).

- **The phone:** one real phone, always whole across its width and never cropped mid-row.
- **The headline:** one two-weight headline.
- **The layout:** fill the frame.

## Rules for every format (non-negotiable)

- **R1. No windows.** No app screen is drawn through `.win`/`phoneWin`/`win()` any more. Every app screen goes in the **phone** (P1), except C's voice sheet card (C2).
- **R2. The phone is always horizontally centred (x centre = 540) and at most 1040 px wide** (body width = 750 × scale × zoom ≤ 1040). The camera only moves it vertically and zooms it. So no horizontal crop can happen.
- **R3. Never upscale the source by more than 1.10×.** The displayed image width is 722 × scale × zoom and must be ≤ 1360 px. R2 already guarantees it (≤ 1001 px); keep it that way.
- **R4. Unchanged:**
  - copy (except the line splits listed below);
  - music beds and levels;
  - the end card (`#end`, `END_LEN`, `LOCK_AT`);
  - the paper and dark grounds;
  - colours (#1A242E ink, #CC4D3C coral on light; white and #FF7A66 on dark);
  - format durations within ±1.5 s of today's (A 16.96, B 20.40, C 15.39, D 13.56, E 14.15, F 14.77), with the exceptions in the per-format sections.
- **R5. Keep A's no-"Other" cut.** A must still never show a card reading "Other", "For", "Grab then lunch" or "Lunch then kape". Keep `SEGS`.
- **R6. Keep sound effects on their actions.** When a scene's timing moves, re-time its sound effects so each one still lands on its visual action. Don't add or remove sound effects except where a section below says so.
- **R7. Keep the ring.** The coral ring (`.hl`, `ringFrac`) stays the way to point at an element. Don't add "lifts" (pulled-out copies).

## P1. The phone (new shared component)

**Geometry and look.** Copy the geometry from `docs/store-screenshots/build.py` (`.phone`, `.scr`, `.isl`, `.sb`, `phone()`). At scale 1:

- **Body:** 750 × 1666, `border-radius:92px`, `background:#08090a`, `padding:14px`.
- **Shadow:**
  - light ground: `0 60px 120px #1A242E59, 0 0 0 2px #1A242E14`;
  - dark ground: `0 60px 120px #000a, 0 0 0 3px #ffffff22`.
- **Screen:** 722 × 1638, `border-radius:80px`, `overflow:hidden`, `position:relative`.
- **Status bar:** height 70 at the top of the screen.
  - Background: the source image's pixel at (6, 6).
  - Text colour: `#1A242E` if that pixel's mean is > 128, else `#E8EAEC`.
  - Content: the time on the left (`600 26px "DM Sans"`). On the right, Material Icons Round at 30px: `signal_cellular_alt` (or `airplanemode_active` when `airplane:true`), then `battery_full`. Padding `8px 56px 0`.
- **Island:** `top:18px; left:50%; width:182px; height:52px; margin-left:-91px; background:#000; border-radius:28px`.
- **Image:** `left:0; top:70px; width:722px; height:1535px`. Below the image (y 1605–1638) the screen background is the source's pixel at (6, height−6).
- **Time in the status bar:** "6:09" for the money take, the store screens and n_listening. For take4, use the clock the take shows: Fri = "6:09"; Sat (from `Sat, Dec 12` onwards) = "8:10".

**Overlays.** The ring `.hl` and the touch dot both live inside `.scr`, positioned in **image coordinates** (x × 722, 70 + y × 1535), so they move and zoom with the phone.

**The camera.** Each frame, every visible phone gets `{ scale, zoom, fy, anchorY, topMax, bottomGap, tiltX, tiltY, lift }`.

1. The effective scale is `e = scale × zoom`. Check `750 × e ≤ 1040` and throw if not.
2. Horizontally, the body's left is `540 − 375 × e`.
3. Vertically, place the image row `fy` (a fraction of the screen image) at canvas `anchorY`: `top = anchorY − e × (14 + 70 + fy × 1535)`.
4. Then clamp in this order:
   - `top = min(top, topMax)`, so the phone never sits lower than `topMax`;
   - `top = max(top, 1920 − bottomGap − 1666 × e)`, so no more than `bottomGap` px of ground shows under the phone.
5. `lift` is an extra vertical offset in px, applied after clamping (for slide-ins and slide-outs).
6. Tilt is a CSS transform on the body: `perspective(2600px) rotateX(tiltX deg) rotateY(tiltY deg)`, with `transform-origin` at the body centre. Default 0, used only by F.

**Scrim.** When a phone's top is above the bottom of the scene's headline, draw the existing ground scrim (`st.scrim`). It's solid from 0 to `hb + 24`, where `hb` is the headline's bottom in px, then fades over the next 160 px. The headline sits above it. Reuse the scrim code (`#scrim`, `st.scrim = { sc }`) and set `sc` from `hb`.

**Touch dot.** This replaces today's `drawTouch` look, for every format.

- **Size:** a 56 px circle in **canvas px**. Divide by `e` inside the screen so it stays 56 px on screen at any zoom.
- **At rest:** `background:#ffffff59`, `border:2px solid #ffffffb3`.
- **While held:** scale 0.9.
- **On release:** a ring grows from 56 to 130 px with opacity 0.5 → 0 over 0.3 s.
- **Timing:** keep today's tap and swipe timing from `loadTake().touch`.

## P2. The headline (new shared component)

**The element.** Add `.hd` with two lines:

- `.l1`: `font:400 96px/1.0 Outfit`;
- `.l2`: `font:700 104px/1.0 Outfit`;
- both lines: `letter-spacing:-.025em`, `text-wrap:balance`, centred, `left:60px; right:60px`.

**Colour.** Ink on light, white on dark. A final `.`, `?` or `!` on `.l2` is wrapped in `.p` (coral on light, #FF7A66 on dark), the same way `capHtml` does it today. Either line may be empty.

**Placement.** By default `.hd` sits at `top:170px`. Return its bottom (`hb`) from the page so the scrim and the camera can use it. If measuring in the page is awkward, compute it as `170 + lines × lineHeight`, using the rendered line count.

**Motion.**

- **Enter:** each line rises 40 px and fades in over 0.28 s (outC), with `.l2` 0.08 s after `.l1`.
- **Swap:** the old block moves up 30 px and fades out over 0.15 s while the new one enters.
- **Frame 0:** a headline that is on screen at t = 0 is fully in at frame 0 (no entry).

**What it replaces.** `.hd` replaces `.cap` everywhere `.cap` is used today. The white NT boxes (`.nt`) stay where a section below says so.

**A smaller variant.** Add `.hd.sm` for E's items: `.l1` 64px/1.05, `.l2` 76px/1.05, aligned left.

## E. Listicle (rebuild): light ground, everythings-sorted

**Timeline.** Snap each boundary to the nearest beat of the bed (`BEATS['everythings-sorted']`), keeping each duration within ±0.15 s.

| Scene | Starts | Length |
|---|---|---|
| Hook | 0 | 1.8 s |
| Item 1 | 1.8 | 2.4 s |
| Item 2 | 4.2 | 2.4 s |
| Item 3 | 6.6 | 3.1 s |
| End card | ≈ 9.7 | 2.4 s |

The total is about 12.1 s; this is the exception to R4's duration rule.

**Hook (0–1.8 s).**
- **Headline:** `.hd` at top 170. `.l1` = "3 bagay na ginagawa ng budget app ko", `.l2` = "na di ko in-expect." It is fully in at frame 0.
- **Phone:** scale 1.16, zoom 1, showing `home_609pm`. Its `top` goes from `hb + 260` at t = 0 to `hb + 60` at t = 0.6 (outC), then holds. Use `bottomGap` = −9999 (it bleeds off the bottom) and no scrim.

**Item layout (all three).**
- **Number:** Outfit 700, 220px/1, coral #CC4D3C, at left 60, top 170, inside a clip box 220 px tall. When the item changes, the old number slides up out of the clip box while the new one slides up in, over 0.3 s (ease).
- **Headline:** `.hd.sm` at left 300, right 60, top 190, aligned left.
- **Phone:** scale 1.16, `topMax` = 640, `anchorY` = 1150, `bottomGap` = −9999 (it may bleed off the bottom).
- **Scrim:** draw it whenever the phone's top is < 430 (`hb` for items is 410).

**Item change.** At each item start, the old phone's `lift` goes 0 → −2200 over 0.3 s (ease-in, `x²`). The new phone's `lift` goes +1400 → 0 over 0.35 s (outC), starting at the same moment. The headline swaps (P2) and the number rolls.

| Item | `.l1` / `.l2` | Phone content | Focus `fy` | Extras |
|---|---|---|---|---|
| 1 | "naiintindihan" / "Taglish ko." | take4 frames, take time `1.25 + u` capped at 5.8 (u = time into the item), as today | `mid(BOX.transc)` | none |
| 2 | "sinasabi kung magkano" / "lang pwede today." | money take, take time `homeAt − 0.2 + u` capped at `homeAt + 2.6`, as today | `mid(BOX.home)` | the ring on `BOX.home` from item start + 0.8 s, `RD` 1.6, as today |
| 3 | "gumagana kahit" / "naka-airplane mode." | `n_listening`, with the status bar `airplane:true` | `mid(BOX.badge)` | the ring on `BOX.badge` from item start + 0.5 s; the pill (below) |

**Item 3's pill.** Reuse `#air`, but restyle it like the store `.pill`:

- **Style:** white, `padding:20px 34px 20px 26px`, `font:600 40px Outfit`, icon `airplanemode_active` 46px in #5B5BD6, the light shadow from P1.
- **Text:** "Airplane mode: On".
- **Position:** centred at x 540, top 470, `rotate(-3deg)`.
- **Entry:** at item start + 0.3 s, scale 0.6 → 1 with `back3` over 0.3 s.
- **Fit:** it must not overlap any text. It sits between the headline (bottom 410) and the scrim edge. If the phone's top is above 600 there, raise `topMax` for this item so it isn't.

**Remove:** the NT title line and the `.big` numbers from today's E.

**Sound.** Keep today's list, re-timed with R6:
- the `pop-1` on each item's number roll;
- `whoosh-soft` at each item change (−0.05 s);
- the TASK and Text pops in item 1;
- `ratchet` in item 2;
- the ring pops;
- `click` on the pill entry.

## F. Satisfying (rebuild): **dark** ground, easy-exhale at −32

**Ground.** `dark:true`. Behind the phone (z below the phone, above the ground), add a glow:
- an absolutely positioned 1100 × 1500 div, centred on the phone body's centre;
- `background:radial-gradient(closest-side,#5B5BD655,transparent)`, `filter:blur(60px)`.

**Captions.** Keep both NT lines and their timing rule: "pov: your whole day, tapos na", then "sobrang satisfying" for the last beat and the hold. Both at y 150.

**Beats.** Five beats, each `SL = 2 × bed.period` long, then a hold of 0.8 s, then the end card. Each beat plays take4 from `a − 0.5` (take time) onwards, at 1×. Each beat starts with a hard cut.

| # | Action time `a` (take4) | Focus `fy` | What we see |
|---|---|---|---|
| 1 | `T.label('TASK')` (3.13) | `mid(BOX.transc)` | the Pay Meralco card pops in under the memo |
| 2 | `tapDone.t` (11.9) | `tapDone.y` | Done on Call the dentist |
| 3 | `tapMia.t` (14.2) | `tapMia.y` | Done on Pick up Mia |
| 4 | `tapMama.t` (15.0) | `tapMama.y` | Text Mama ticked |
| 5 | `tapMeralco.t` (22.0) | `tapMeralco.y` | Pay Meralco ticked and struck through (Saturday) |

`tapDone`, `tapMia`, `tapMama` and `tapMeralco` are the destructured `T.taps` from today's `fmtF`.

**Camera per beat.**
- **Fixed values:** scale 0.88, `anchorY` 1000, `topMax` 300, `bottomGap` 120.
- **Zoom:** from 1.12 to 1.22, linear over the beat (`750 × 0.88 × 1.22 = 805`, which is < 1040).
- **Tilt:**
  - `tiltX` goes from 4 to 2;
  - `tiltY` goes from `+5 × sgn` to `+2 × sgn`, where `sgn` alternates +1, −1, +1, −1, +1 by beat;
  - both ease linearly.
- **The hold** keeps beat 5's final values.

**Touch dot.** Use P1's, from `T.touch(tk)`.

**Sound.** Today's events re-timed to `beatStart + 0.5` (where the action lands):
- beat 1 is `pop-1` at −12;
- beats 2 and 3 are `tap` at −11 plus `click` at −14;
- beat 4 is `click` at −11 plus `pop-2` at −15;
- beat 5 is `tap` at −11 plus `pop-1` at −13.

**Total:** 5 × SL + 0.8 + 2.4 s.

## A. Text storytime: keep the format, polish it

- **NT size:** 58 → 66 px on every NT line (`.nt` font-size; keep its line-height ratio and padding).
- **Text beats (blurred Home, the 4 stacked lines):** unchanged.
- **App scenes:** every one (the money take segment, `m_categories`, `home_609pm`) moves from its window into the P1 phone, with the same scenes, times and rings.
  - **Phone:** scale 1.16, `anchorY` 1150, `topMax` 640, `bottomGap` −9999.
  - **Focus `fy`:** the take uses `mid(BOX.transc)`; `m_categories` uses `mid(BOX.cats)`; `home_609pm` uses `mid(BOX.home)`.
  - **Entry:** each scene's phone enters with `lift` going +1400 → 0 over 0.35 s (outC), as `stillScene`'s slide does today. Keep the slow 4% push as a zoom of 1 → 1.04 over the scene; 1.16 × 1.04 × 750 = 905, which is fine.
  - **Captions:** the NT captions at y 300 stay. Add the scrim when the phone's top < the captions' bottom + 24.

## B. Chat skit: one phone, the chat inside it

**The phone.** One P1 phone for the whole video until the end card: scale 0.88, `anchorY` = its natural centre, `topMax` 330, `bottomGap` 120, so its top sits at 330.

**Chat scenes.**
- The chat (`#chat` header plus bubbles) moves **inside the phone's screen** in place of an image. It fills the screen below the status bar (status bar background `#FFFFFF`, dark text, time "6:09"), with `#chat` at width 722, `border-radius:0` and no shadow of its own.
- Bubble font goes from 44 to 46px, with max-width 560.
- Keep the messages, their timing and the typing dots exactly.

**App scenes (take4 memo, the Saturday Pay Meralco tick).**
- They use the same phone. The screen content changes by sliding up: the new screen comes in from y +1638 to 0 inside `.scr` over 0.35 s (outC), over the old one. The status bar takes the new screen's colours.
- The Saturday scene's status bar time is "8:10".
- **Zoom:** 1.0 → 1.15 over each app scene, with `fy` at the ring's element (`BOX.meralco`) or the transcript (`BOX.transc`). Keep `anchorY` 1050 while zooming. The clamps from P1 apply.
- When the scene goes back to the chat, it slides up the same way.

**Captions.** "Sinabi ko lang." and "Bayad na." become `.hd` with `.l1` empty, at top 120. They sit above the phone (top 330); if they're taller than 200 px, lower the phone's `topMax` to `hb + 30`.

**"kinabukasan".** Replace the NT box on empty paper with `.hd` centred vertically (top 760), `.l1` "kinabukasan" and `.l2` "Sat, Dec 12." The phone slides down out of frame (`lift` 0 → +1800 over 0.3 s, ease-in) as this starts, and back up (+1800 → 0 over 0.35 s, outC) when it ends.

## C. Split-screen race: stack the halves (top and bottom) instead of left and right

**Title.** `.hd` at top 110, `.l1` "same 3 gastos.", `.l2` "sino mas mabilis?" (no period on the question). When the race ends, swap the headline (P2 swap) to `.l1` "type it: 21.8 s" and `.l2` "say it: 3.8 s." The numbers are the values the race already computes.

**C1. Top half (type it).**
- **The sheet:** `#sheet` at left 60, top `hb + 40`, width 960, height 620.
- **Type:** font `400 46px/1 Roboto`; header row bold.
- **Grid:** columns 400 / 200 / 360, rows 88 px tall.
- **Cells:** the active-cell outline and the caret as today, the caret scaled to 52 px.
- **Label:** an NT label "type it" (66px) at the sheet's top-left, x 60, `y = sheet top − 40`, overlapping the sheet's top edge.
- **Timer:** a chip inside the sheet's bottom-right corner, 24 px in from each edge: `font:700 96px "JetBrains Mono"`, white chip, ink text, the paper shadow.

**C2. Bottom half (say it).**
- **The card:** the voice sheet as a card, at left 60, width 960, top = the top half's bottom + 60, bottom 1860.
- **Content:** the money take's frames, cropped from the top of the bottom sheet (12 px above its grab handle) to the bottom of the screen. Measure the handle's y once on the take frame at label `Got it: 3 expenses`. Scale it to width 960 (960 / 1236 = 0.777).
- **If the crop is taller than the card:** anchor the crop's top and let the card cut its bottom (the wave bar is the last thing that may be cut, not text). If it's shorter, the card shrinks to fit.
- **Shape:** card radius 40, with the paper shadow.
- **Label and timer:** an NT "say it" label and a timer chip, placed like C1's.

**Keep:** the race logic, the ×4 fast-forward chip (now at the top half's bottom centre), the "done" NT (now at the bottom card's top-right), and all sounds.

## D. Receipt print: bigger receipt, phone scenes

**The printer slot.** `#slot` at left 60, width 960.

**The receipt.**
- **Position and size:** `#recw` at left 110, width 860 (`#rec` width 860).
- **Type:** `700 44px/62px "JetBrains Mono"`. Every line's `height` and the rule's `margin-top` scale by 62/48. The title line (size 44 today) scales by the same ratio, to 57px.
- **Fit:** the receipt must end above y 1820 when fully printed. If it doesn't, lower the font to the largest size that fits, in 2 px steps, with the line height at font × 1.41.

**The tear and fall.** Unchanged.

**App scenes (`m_categories` "Ayan. Food pala.", `m_budgets` "Ngayon, may limit na.").**
- They use the P1 phone on the dark ground: scale 1.16, `anchorY` 1150, `topMax` 640, `bottomGap` −9999, with the same rings.
- **Focus:** `fy` = `mid(BOX.cats)` and `mid(BOX.food)`.
- **Captions** become `.hd`:
  - "Ayan." / "Food pala.";
  - "Ngayon," / "may limit na.".

## Phase A: build, then stills only. Then STOP.

1. **Build** P1, P2, E and F first. Render E and F stills with `ONLY=auto` and look at them yourself before going on. If either has a blank frame, a cut word, a blurry screen or overlapping text, fix it before step 2.
2. **Then** A, B, C and D. Render stills with `ONLY=auto`.
3. **Contact sheets:** regenerate `docs/launch-video/renders/v2/formats/check/{A..F}.jpg` with `fmt_sheet.py`. Each format's still list must include at least: frame 0, every scene's start + 0.2 s, every ring at full, the last frame before the card, and card + 0.2 s.
4. **One full-size still per format** for the user: `docs/launch-video/renders/v2/formats/check/polish/<X>.jpg` (1080 × 1920, JPEG q 90) at these moments:

   | Format | Moment |
   |---|---|
   | A | the categories scene with the ring at full |
   | B | the Saturday Pay Meralco tick |
   | C | mid-race, at the second "Lunch" row |
   | D | the full receipt before the tear |
   | E | item 2 with the ring at full |
   | F | beat 3 at the tap |

5. **Check log** (print it): for every format and every rendered still, list each phone's effective scale × 750 (must be ≤ 1040), its top and bottom, and whether the scrim was on. Also list the result of P-checks 1–7 below.
6. **STOP.** Report the files and the check log. Don't run full renders.

## Phase B (only when told): full renders

The same as RUNBOOK-formats.md Phase B:
- full renders of A–F;
- `cue_check`;
- the masked-cue rule via `fmt_tune.py` (two rounds);
- loudness from −14.5 to −13.3 LUFS (F from −16.5 to −13.3), true peak ≤ −1.0;
- re-mux.

Report the same tables as last time.

## Checks (P1–P7): do them, and report each as PASS or FAIL with evidence

- **P1:** `grep -c "phoneWin(\|win(" tool/launch_video/formats.mjs` shows no remaining uses in fmtA–fmtF. Helpers may stay defined, but nothing may call them.
- **P2:** in every still, every phone body is ≤ 1040 px wide with its x centre at 540 ± 1 (from the check log).
- **P3:** every phone has the camera parameters this runbook lists for its format.
- **P4:** in the stills, no headline or NT box overlaps app text. Where a phone runs under a headline, the scrim is on.
- **P5:** A's take stills (one every 0.1 s across the take, as in the last round) show no "Other", "For", "Grab then lunch" or "Lunch then kape" card.
- **P6:** the end card for each format still shows the icon at card start, +0.10 s and +0.30 s.
- **P7:** durations: E is 11.5–12.7 s, and F is 5 × SL + 3.2 s ± 0.1. A–D are within ±1.5 s of today's.

**If a rule can't be met as written:** do everything else, stop at the end of Phase A, and report which rule failed, why, and the still path. Don't invent a substitute.
