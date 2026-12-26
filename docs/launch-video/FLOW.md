# Typed launch video: UGC cut with Flow

A quick UGC-style cut for Reels, TikTok and Shorts. An AI character sets up the problem
and the payoff in Flow; everything that shows the app is a real recording of the app.
The Play Store version stays all-real (see [PLAN.md](PLAN.md)).

9:16, 1080×1920, ~26 s. Written 2026-12-11.

## Rules

- **No phone screen in any Flow clip.** The phone faces away, is face-down, or is held
  to the mouth. The app only appears in the real recordings.
- **The character never speaks to camera or says they use Typed.** An AI person
  recommending the app would be a fake testimonial. They act out the situation; the captions
  carry the message.
- **The memo voice is real.** It's your voice, recorded at the same time as the screen recording.
- **No readable text or logos in Flow clips** (signs, bills, brands). Veo garbles text and
  can produce real trademarks.
- **Label it as AI** on upload (TikTok "AI-generated" toggle; YouTube "altered or synthetic
  content"). Flow clips also carry SynthID.

## Timeline

| # | Time | Source | On screen | Caption |
|---|---|---|---|---|
| F1 | 0.0–3.0 | Flow | Selfie-cam on a jeepney, she's overwhelmed, looks into the lens | **POV: payday's in 5 days and your head is full.** |
| F2 | 3.0–5.0 | Flow | Side angle: she lifts the phone to her mouth and talks into it | **So just say it.** |
| R1 | 5.0–12.0 | S23 | Hold + → Taglish memo transcribes with highlights → cards pop | **Taglish is fine.** → **Typed sorts it.** |
| R2 | 12.0–17.0 | S23 | ✓ save → rows land on Home → money line rolls to the per-day figure | **₱ for today, until payday.** |
| R3 | 17.0–20.0 | S23 | Up next: tap Done, tick, next task glows | **It tidies itself.** |
| F3 | 20.0–23.5 | Flow | Carinderia lunch, phone face-down, she leans back, relaxed | **Day sorted.** |
| End | 23.5–26.5 | ffmpeg | Icon, "Typed", "Just say it.", CTA | (card) |

The memo audio (your real voice) runs from F2 into R1. F3's lunch pays off the
"Lunch ₱250" card.

## Flow setup (checked in the app, 2026-12-11)

- Account: Google AI Pro, 50 credits/day + 1,000/month (resets on the 6th). Visible
  watermark off. Flow project: **"Typed launch video"** at flow.google.com (account `/u/3/`).
- Video models: **Omni 1.2 Flash** (1 credit/s at 360p, 3/s at 720p, 3–15 s, free upscale
  ≤10 s on Pro) and **Veo 3.1 Lite** (10 credits, 720p, 4/6/8 s). Veo 3.1 Fast/Quality and
  Omni Flash 1.1 were retired on 2026-12-05.
- Image models: **Nano Banana 3** (0 credits; 75 × 2K a day on Pro, up to 14 references),
  Nano Banana 2.1, 2 Lite.
- Project defaults: 9:16 for both; the agent's memory holds the rules above; "confirm
  before generating video" is on.
- Workflow: still frame in Nano Banana 3 (free) → right-click → **Animate** with Flow Agent
  toggled off → Omni 1.2 Flash, 360p, 6 s, ×1 = 6 credits → download → upscale the keepers.
- Agent prompt box: a newline sends the message. Type each brief as one line.

## Hook test (round 1, 30 credits)

Five styles, one 6 s clip each, from the picks in `flow/hooks/contact-sheet.jpg`. Clips are
in `flow/hooks/` (360p, ~2 MB each); frame grid in `clips-review.jpg`.

| Style | File | Result |
|---|---|---|
| A Selfie POV | `A-selfie-pov.mp4` | Sigh → tired half-smile into the lens. Clean, face consistent. Safe pick. |
| B Mama's voice note | `B-voice-note.mp4` | Best acting (freeze, dawning panic). Pandesal and phone vanish after ~3.5 s; use 0–3.5 s. Voice line needs a listen. |
| C Sticky-note storm | `C-sticky-storm.mp4` | Strongest motion; notes stay blank. The "freeze" at the end is weak. |
| D Claymation | `D-claymation.mp4` | Looks great but little happens; the pile barely grows. Quiet audio. |
| E Coins, no person | `E-coins-macro.mp4` | Coins don't vanish, so the idea doesn't land. Weakest. |

## Flow prompts (original plan)

Settings below predate the model check; use the Flow setup section above.

### C0: character (image, made first, reused as the ingredient in every clip)

> Candid smartphone photo, vertical. A Filipina in her mid-20s, black hair tied back
> loosely, light everyday makeup, wearing a plain mustard-yellow t-shirt with a small canvas
> tote bag on one shoulder. Plain light background, soft daylight. Natural skin texture,
> unretouched. No text, no logos.

### F1: the hook (selfie-cam, jeepney)

> Vertical selfie-style phone video, handheld and slightly shaky, casual UGC look. The
> woman from the reference sits on the side bench of a crowded jeepney in Manila morning
> traffic, holding her phone at arm's length as the front camera. She exhales, looks up,
> rubs her temple, clearly overwhelmed, then looks back into the lens with a tired
> half-smile. Hazy warm morning light through the open sides; other passengers out of
> focus behind her. Natural colour, no filter. Audio: jeepney engine rumble, traffic, a
> distant horn, one soft sigh, no speech. No on-screen text, no subtitles, no logos, no
> readable signs.

### F2: say it (side angle)

> Vertical handheld phone video, casual UGC look. Side-angle medium close-up of the woman
> from the reference, same jeepney, same morning light. She lifts her phone close to her
> mouth, the screen facing her and away from the camera, and talks into it quietly while
> glancing out at the street. The phone partly hides her mouth. Audio: jeepney and traffic
> ambience only, no audible speech. No on-screen text, no subtitles, no logos, no readable
> signs.

### F3: day sorted (carinderia)

> Vertical handheld phone video, casual UGC look. The woman from the reference, same
> outfit, sits at a small carinderia table at midday with a plate of rice and adobo. She
> sets her phone face-down on the table, leans back, and smiles slightly to herself,
> relaxed. Soft midday light, a busy but gentle background out of focus. Audio: light
> chatter, cutlery clinks, no speech. No on-screen text, no subtitles, no logos, no
> readable signs.

**Budget:** C0 + 3 clips with ~2 rerolls each ≈ 7–10 video generations ≈ 70–100 credits on
Lite. That's 2 days on the free 50/day, or one sitting on a paid plan.

## Real recordings (S23)

One continuous take covers R1–R3. Use the Home seed from PLAN.md §3 and the clean status bar.
With the phone plugged in over USB (USB debugging on), Claude runs
`adb shell screenrecord` and records your voice on the PC mic at the same time, so you
only hold + and speak:

> *"Bayaran yung Meralco bukas, tapos i-text si Mama. Spent 250 on lunch."*

Dry-run it first until the cards read exactly *Pay Meralco · Tomorrow*, *Text Mama*,
*Lunch ₱250*. Never fix a card in post.

## Assembly

ffmpeg only (installed): trim and scale the clips to 1080×1920, burn in the captions in
Outfit (white, red period, outside the top 12% / bottom 20%), lay in the voice and Flow
ambience under a quiet music bed, normalise to −14 LUFS, render H.264 30 fps.

## Round 2: the cut (2026-12-11)

- F2 (`flow/shots/F2-say-it*.mp4`): she says the memo into her phone, back of the phone to camera.
  F3 (`F3-carinderia*.mp4`): relaxed lunch, phone on the table. 12 credits. B, C, F2, F3 upscaled to 720p (free).
- App footage is recorded by Claude, no phone needed: `tool/launch_video/demo_main.dart` (the real
  app on the demo day, scripted transcriber) + `record.mjs` (virtual clock, one 1236×2628 screenshot
  per 1/30 s, Android touch events). Word timings follow F2's speech. Parsing is the rules tier, as on
  a phone without the voice model. Output: `recordings/app-take-2.mp4`.
- Rules-tier gap found: "Bayaran yung Meralco bukas" makes no task; the memo is
  "Remind me to pay Meralco bukas, tapos text Mama mamaya. Lunch 250."
- `cards.mjs` renders captions + end card; `assemble.mjs B|C` cuts `renders/typed-ugc-{B,C}.mp4`
  (24 s, 1080×1920, 30 fps, −14 LUFS).
- Music: five Flow Music beds in `audio/`. `assemble.mjs B|C <bed>` renders `typed-ugc-{B,C}-<bed>.mp4`.
  The bed enters at 3.6 s (after the hook's own audio), is cued so its groove lands at 10.9 s
  (her memo ends), ducks under her voice (sidechain), and crossfades into the track's real
  ending under the end card. Loudness is two-pass (measure, fixed gain, true-peak limiter).
- Sync fix: her memo plays over the app only (B no longer cuts to her speaking shot), so the sheet
  is listening before she talks and each word shows ~0.1 s after she says it. Audio is placed by
  timestamp + `aresample=async=1`: `adelay` in ffmpeg 8.1 only shifts timestamps, which amix ignores,
  so every earlier render had her memo starting at 0 s, under the hook.

Rebuild: `flutter build web --release -t tool/launch_video/demo_main.dart -o build/launch_video_web`,
serve it on :8765, `node tool/launch_video/record.mjs`, encode, `node tool/launch_video/cards.mjs`,
`node tool/launch_video/assemble.mjs B`.

## Round 3: the v2 edit (2026-12-11)

Round 2 drafts were rejected: timing off, sound piled up, app footage unclear (full-bleed crops,
captions over UI). v2 rebuilds the whole edit; output in `renders/v2/typed-ugc-{B,C}-<bed>.mp4`.

- **New app take** (`record.mjs` → `build/launch_video/take3/`): tighter beats (hold + at 0.5 s,
  speech from 1.6 s, ✓ 0.6 s after her last word, Save 1 s later, Up next Done 3 s after that) and an
  `events.json`: every tap (time, position) and when each label first appears (cards, snackbar).
- **Beat grid** (`beats.py` → `build/launch_video/beats.json`): tempo and beat phase of each bed,
  plus a beat near its ending.
- **Picture** (`compose.mjs <hook> <bed>`): every frame drawn in a browser. The app sits in a phone
  on the indigo ground with a camera that eases wide → voice sheet → wide (review) → Home (money line,
  Up next); touch rings on each tap; a lip-synced bubble of her (F2) while she speaks; a coral ring on
  the per-day money line once Home is back; captions in clear space above the phone; animated end
  card. Hook → app cut on a beat (the music starts there); app → F3 and F3 → end card snapped to beats.
- **Sound** (`mix.py`, driven by the same timeline): hook audio → riser → impact and music on the
  cut; synthesized UI sounds on the logged events (tap, hold tone, sheet whoosh, a rising pop per card,
  save drop, saved chime, highlight pop, Done pluck, logo sting); her memo de-noised, EQ'd and
  compressed, music ducked ~9 dB under it; carinderia room tone; the track's own ending spliced on a
  beat under the end card. Mastered to −14 LUFS / −1.5 dBTP (two-pass gain + limiter).
- **Revision (same day):** beat-snapping cost content, so content now decides the cuts and the music
  fits around them (starts on a beat at the first cut; its ending spliced on the body's beat nearest
  the end card). B gets her jeepney shot back: Mama's voice note → app opens and listens → her talking
  into the phone (F2, 5.2–7.3 s) → app as the words land, bubble from there. Mama's note plays out under
  the app opening with the music ducked under it; her clip's own jeepney sound crossfades in under it.
  No riser or impacts; sources overlap at cuts instead of fading; captions pop in, no fade-outs.

## Round 4: polish (2026-12-11)

Done in the edit: Flow frames are no longer sharpened and get moving luma grain (phone-like); the
Up next **Done** tap gets a burst from the finger, a push-in, a green ring while the card turns into
the next task, and a sparkle under the pluck.

### New hook clip: B2 (jeepney, Mama's voice note)

Problems with B: the people behind her sit in a row with their backs to camera (bus seating, not a
jeepney), and the pandesal bite looks staged (and the bread morphs). F2 and F3 are fine and stay.

Use **F2's still** (`flow/shots/still-*.webp`, the jeepney one) as the reference image so the jeepney,
light and outfit match the next shot. Make the still first in Nano Banana 3 (free), then Animate.

**Still (Nano Banana 3, 9:16):**

> Candid vertical smartphone photo inside a Manila jeepney, morning. The woman from the reference
> (same face, black hair tied back, plain mustard-yellow t-shirt, canvas tote on her shoulder) sits on
> one of the jeepney's two long side benches. The benches run the length of the jeepney and face each
> other across a narrow aisle. The camera is on the opposite bench, facing her at seated eye level.
> Behind her is the jeepney's open side-window strip with blurred street traffic outside. Other
> passengers sit shoulder to shoulder beside her on the same bench, facing the aisle like her, cropped
> by the frame edges, out of focus. She holds a half-eaten pandesal low in one hand, resting near her
> lap, and her phone in the other, screen facing her. Shot on a mid-range Android phone: natural sensor
> grain, mild noise in the shadows, slightly uneven exposure, no beauty filter, no skin smoothing, no
> colour grade. No text, no logos, no readable signs.

**Video (Animate that still; Veo 3.1 Lite 8 s for the voice-note audio, or Omni 1.2 Flash 720p 6 s):**

> Vertical handheld phone video, casual and unpolished, as if filmed by a friend on the opposite bench
> of the jeepney; small natural camera shake from the road. She is already chewing slowly, the bitten
> pandesal resting in her hand near her lap the whole time; she does not take another bite. A voice
> note plays from her phone's speaker: an older Filipina woman, warm but pointed, in Taglish: "Anak,
> nabayaran mo na ba yung Meralco? Bukas na yung due, ha." She stops chewing, her eyes go wide, she
> slowly looks down at her phone, then up and away, mouth still full, realising she forgot. Keep the
> pandesal and the phone in her hands for the whole clip. The jeepney's side benches face each other;
> passengers beside her stay still and out of focus. Natural phone-camera grain and compression, no
> beauty filter, no cinematic grade. Audio: jeepney engine rumble, traffic, the voice note from the
> phone speaker; she says nothing. No on-screen text, no subtitles, no logos, no readable signs.

Make 2–3 takes. Drop the keeper at `flow/hooks/B2-jeepney.mp4`: `compose.mjs` picks it up over B
automatically (frames re-extracted, grain added). If the voice note runs longer than ~5.5 s, the
memo's start moves; tell Claude and the B timeline (VOICE0, F2_IN) gets shifted to fit.

### B2, revised: start and end frames (supersedes the single still above)

Beats: she listens to Mama with the phone at her right ear → realises she forgot the Meralco bill due
tomorrow → decides, brings the phone down in front of her mouth to talk. The end pose leads into the
app opening and then F2 (her talking into the phone), so it should match F2's hold. Pandesal is in a
paper bag on her lap: no eating to animate.

**Start frame (Nano Banana 3, 9:16; reference: F2's jeepney still):**

> Candid vertical smartphone photo inside a Manila jeepney, morning. The woman from the reference (same face, black hair tied back, plain mustard-yellow t-shirt, canvas tote on her shoulder) sits on one of the jeepney's two long side benches, which face each other across a narrow aisle. The camera is on the opposite bench, facing her at seated eye level. Behind her is the open side-window strip with blurred street traffic. Passengers sit shoulder to shoulder beside her on the same bench, facing the aisle, cropped by the frame edges, out of focus. She holds her phone against her right ear (on the left side of the frame) with her right hand, listening, the back of the phone toward the camera. A small plain brown paper bag of pandesal rests on her lap under her left hand. Calm, slightly sleepy morning expression. Shot on a mid-range Android phone: natural sensor grain, mild shadow noise, slightly uneven exposure, no beauty filter, no skin smoothing, no colour grade. No text, no logos, no readable signs.

**End frame (Nano Banana 3, 9:16; reference: the start frame, so everything else stays identical):**

> Same photo, same jeepney, same framing, same passengers, same light. She has brought the phone down from her ear and now holds it upright in her right hand a few centimetres in front of her mouth, screen facing her and away from the camera, lips just parted as she is about to speak into it, eyes focused, a determined "okay, let me sort this" look. The paper bag of pandesal is still on her lap under her left hand. Natural phone-camera grain, no beauty filter, no colour grade. No text, no logos, no readable signs.

**Video (Frames to Video with both frames; Veo 3.1, 8 s):**

> Vertical handheld phone video, casual and unpolished, filmed from the opposite bench of the jeepney, small natural shake from the road. She listens with the phone at her right ear. Her mother's voice is faintly audible from the earpiece, an older Filipina woman, warm but pointed, in Taglish: "Anak, yung Meralco ha, bukas na yung due." She freezes, her eyes widen, she mouths "bukas?" without sound, closes her eyes for a beat and exhales, she forgot. Then she nods to herself, lowers the phone from her ear and holds it in front of her mouth, ready to speak. The paper bag stays on her lap; the passengers stay still and out of focus. Natural phone-camera grain and compression, no beauty filter, no cinematic grade. Audio: jeepney engine rumble, traffic, the mother's voice from the earpiece; she says nothing out loud. No on-screen text, no subtitles, no logos, no readable signs.

Keep Mama's line short (done by ~3 s) so the hook stays snappy; the edit fits the hook to the clip.

## Round 5: B3 hook (2026-12-11, re-cut 2026-12-12)

Made with [RUNBOOK-hook.md](RUNBOOK-hook.md); 30–40 credits (Flow failed one hook take).

- `flow/hooks/B3-hook.mp4` (hook take 1): phone at her ear → phone to her mouth; no passengers.
  Veo made her shout and squint from ~0.75 s to ~5 s (every take opened her mouth), so the edit
  uses 0–0.75 s, then a jump cut with a 1.1× punch-in to 5.05–7.95 s. Its own sound before 4.3 s
  carries the shouting, so only 4.3–8.0 s of it is used (jeepney bed, −28 dBFS).
- `flow/hooks/B3-mama-voice.mp4`: audio only. "Anak," + "yung Meralco ha, bukas na yung due."
  (pause tightened), earpiece band 250 Hz–5 kHz, done at ~3.3 s, before the cut. "Huwag mong
  kalimutan" doesn't fit. Whisper hears Veo's "due" as "Jew/juke" without the words after it.
- No full-frame F2 any more (her grip and the passengers didn't match the hook): after the hook
  the app runs straight through, her face in the bubble, as in C. Cut to the app at 3.65 s.
- Renders: `renders/v2/typed-ugc-B-<bed>.mp4`, ~23 s, −13.5 LUFS. Pre-B3 renders in
  `renders/v2/before-B3/`. C renders are unchanged.

## Round 6: app-only endings (2026-12-12)

The café shot (F3) and the bubble of her face are gone: every face after the hook was a
different woman. Two endings replace F3 with more of the real app, both from one take:

    node tool/launch_video/record.mjs http://localhost:8765/ build/launch_video/take4 day
    node tool/launch_video/compose.mjs B <bed> A     (or B; no 4th argument = the café cut, take3)

- `record.mjs` pins the page clock to Fri, Dec 11, 12:39:40 (the demo day, whatever day it is
  recorded) and, with `day`, goes on after the first Done: 5:20 PM (Done on Mia, tick Text
  Mama), 7:50 PM (Done on the kids, a slow scroll to "Tomorrow · Saturday: Pay Meralco"),
  then Sat 8:10 AM (tick Pay Meralco). `demo_main.dart` exposes `window.typedClock(d, h, m)`,
  which moves `HomeScreen.clock` and rebuilds; the recorder moves `Date` with it.
- Demo-only fixes: semantics on the web turns on accessible navigation, which keeps any
  snackbar with Undo up for good (on a phone they go after 5 s), so the demo runs with it off;
  a time jump clears queued snackbars. A guard in the virtual clock stops a zero-delay timer
  storm (one fires right after the scroll) from hanging the take.
- **A, "Close Mama's loop"** (~22.6 s): first Done, then a cut to Saturday morning under a
  rolling clock pill; she ticks Pay Meralco. "Paid. Before Mama asks again."
- **B, "Day in fast-forward"** (~26.6 s): the clock pill rolls to 5:20 PM, then 7:50 PM; three
  tasks done, a scroll to tomorrow. "Nothing falls through."
- Renders: `renders/v2/endings/typed-ugc-B-endA-<bed>.mp4`, `…-endB-<bed>.mp4`.

**Outro sound (2026-12-12).** The music no longer jumps to the track's own last bar. That bar is
a louder, brighter final chorus (+3 to 4 dB over the body) and the generated track stops dead
after it, so the outro lurched up and then cut off. `mix.py` now carries the same groove under
the end card. From `spliceAt` it holds for a beat, then a low-pass sweep (20 kHz to 700 Hz) and an
S-curve fade bring it to silence just before the last frame; the logo chime lands on it.
Checked:
- In 250 ms windows, the music falls smoothly from about −20 dB to −45 dB over the last 2.5 s,
  where it used to be −17, −22, −39, −62 in the last 0.75 s.
- Whisper large-v3 (tool listen venv) hears the same three lines in both endings, at the same
  times, and nothing after 11 s. The bed has no vocals: Whisper only hallucinates
  "Terima kasih telah menonton!" on it, at low confidence.
- Both endings were re-encoded from their existing frames. The old renders are in
  renders/v2/endings/before-outro/.

**Hook S and outros (2026-12-12).** Hook S drops the phone call. It opens on her glancing at the phone and then talking into it: B3-hook from 6.3 to 7.95 s, with no Mama audio. Her memo voice starts with "Remind" at 0.60 s, as the phone reaches her mouth. The cut to the app lands mid-sentence, with the sheet already showing "Remind me to pay Meralco". The end cards are in `tool/launch_video/outros.mjs` and are picked by compose's fifth argument: `basic` (the old card), `recap`, `checklist`, `sayit` and `bookend`. Their moves fall on the music's beats, and the music's ending is fitted to each card's length. `node tool/launch_video/compose.mjs S checked-off B bookend`. The reel of all four is `renders/v2/endings/outro-options-reel.mp4`.

## Round 7: hook F, the bubble back, outros polished, no pitched sounds (2026-12-12)

The user asked to cut the intro and open on her speaking, to bring back the "live speaking" bubble in
the top-right corner, and to polish Checklist and Say it, without the "MIDI tones".

- **Hook F** (`compose.mjs F checked-off A|B <outro>`). No clip shows her taking her phone out before
  she speaks. B3's woman and F2's (the bubble clip) are visibly different people, which is why the
  bubble was dropped in Round 6. So F opens on F2 itself, from 0.35 s, with her already talking:
  "Remind" lands at 0.19 s. It cuts at F2 1.8 s, between "Meralco" and "bukas", so the app's sheet
  shows "bukas" arriving 0.15 s after the cut. At the cut the full shot shrinks into the bubble over
  0.42 s, and the bubble runs on with her voice. Only one face appears in the whole video. Her clip's own
  sound is the voice bus from frame 0, and there is no hook audio.
- **Speaking ring.** A coral ring outside the bubble's white one swells with her voice. The level is the
  voice band (400–3500 Hz, de-noised) per frame: words peak near −12 dB, and the jeepney sits near −35.
- **Checklist.** The list rows tick off on three beats. Each tick draws its check stroke, and the app's
  done burst of coral, green and white dots plays with it. Then the words shrink, spread and settle into
  one row of chips under the wordmark, which drops in from above so nothing crosses. The final frame
  reads: icon + Typed / ✓ Notes ✓ Tasks ✓ Money / Just say it. / Link in bio.
- **Say it.** The app's own voice bar (✕, violet waveform, ✓) listens while "Say" and "it." land a
  syllable apart, and the waveform jumps on each. A fingertip taps ✓, the bar shrinks into the coral
  caret, and "It's Typed." types out so its period lands on the next beat. Then the icon, tagline and
  CTA appear.
- **Sound.** Every UI sound in `mix.py` is now filtered noise, with no oscillator:
  - tap: a click on glass
  - pop: a puff of air
  - check: a pen ticking a box, two strokes
  - drop: a soft thud
  - ticks: a noise ratchet
  - hold: air opening up
  - logo: an air swell into a low thud, placed `LEAD` (0.3 s) early so the thud lands on the cue
  The chime, sparkle and key clicks are gone. Measured as the spectral peak over its own neighbourhood, the new sounds score
  6–11 dB, the same as plain noise. A sine pop or a pluck scores 79 dB or more.
- Renders: `renders/v2/endings/typed-ugc-F-endB-checked-off-{checklist,sayit}.mp4`, 22.08 s.
  Whisper hears her whole line from 0.00 s, then "Lunch, 250", as before.

**Clean intro (2026-12-12, later).** The user asked to polish the intro, take out the people behind her, and make it look more like UGC.
- **The two empty-jeepney clips in Flow don't work.** Both are "Woman remembering forgotten util…", 7 s at 360p. In both, she never speaks: her lips stay closed against the phone. A bread roll also appears in her hand, and she pulls a shocked face from about 4 s.
- **Flow's own video edit fixed F2.** It ran Omni 1.2 Flash on "Woman recording voice memo" with this prompt: remove the passengers behind and beside her, and keep her, her mouth and the timing unchanged.
  - The edit started without a confirmation step and cost about 6 credits.
  - I upscaled it to 720p in Flow's download menu, which showed no cost.
  - The result is `flow/shots/F2c-clean-720p.mp4`. Same woman and same line; Whisper puts every word within 0.06 s of F2.
  - The passengers behind her are gone. Slivers of the two seatmates' white sleeves remain at the frame edges.
- **Hook F now uses F2c for everything:** the shot, the bubble, her voice and the speaking ring.
  - The shot is seen through a window (`HW`, 1.25× closer) that keeps those sleeves out of frame. It drifts like a hand-held phone with a slow push-in.
  - Its frames are extracted at 1440×2560 with a phone-style grade (`UGC`: a little less colour and contrast, a phone's sharpening) plus grain. The bubble gets the same grade.
- **The hook caption uses the platform's native text style.** It's set in TikTok Sans (Google Fonts), dark on white per-line boxes, over her chest, from frame 0. It reads "POV: Mama's asking / about the bill", with no full stop.

## Round 8: "The Ask" re-generated from B3 (2026-12-13)

The user asked for more human, less slow-motion movement in the opening, reusing B3 (their shared Flow link).
- In Flow, B3 was split at 6.29 s (calm, phone at chest height) into "Untitled Scene", so the original stays untouched. That frame was saved ("Saved frame") and animated with **Veo 3.1 Lite** (10 credits, 8 s, 9:16). Extend is offered but only on Omni 1.2 Flash, at 3 credits/s.
- **Take 1, "Woman speaking in moving jeepney" (rejected):**
  - the voice is harsh and mixed hot, with street noise filling every gap;
  - the face is twitchy: jerk is 1.75× F2c's, and her eyes snap between frames;
  - the background was invented (B3's jeep is parked): the window on her left scrolls while the one on her right stays still.

  The cause was the prompt, which packed six small actions into 5 s.
- **Take 2, "Woman talking into phone" → `flow/shots/A2-ask-take2-720p.mp4`:**
  - the prompt had one action, the jeep stopped in traffic and a soft voice;
  - the windows are still, and jerk is 0.58 px, against 0.48 for F2c and 0.84 for take 1;
  - Whisper hears the line, with speech from 0.09 s to 5.56 s.
- `ASK=A2-ask-take2-720p.mp4 node tool/launch_video/compose.mjs F checked-off B sayit|checklist` writes `typed-ugc-F-A2-endB-…`. The F2c renders are kept.
- compose.mjs has a `TALKS` table holding each clip's settings: bubble face, start, speech span, and its lead over F2's word timing (A2 is −0.7 s, so the app transcript lands on each word) plus the caption top (A2 is 1310, below her phone).
- Waiting on the user's listen to take 2's voice. If they reject it, the fallback is F2c with a 10% pitch-kept speed-up.
