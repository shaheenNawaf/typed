# Typed launch video: plan

30 seconds, 9:16, 1080×1920. Planning only: nothing here is rendered yet.
Written 2026-12-10 against build 0.3.4+13 (`v0.3.4-beta.1`).

Inputs: [`docs/VISUAL-IDENTITY.md`](../VISUAL-IDENTITY.md), the locked Home prototype
[`docs/home-redesign/final/index.html`](../home-redesign/final/index.html),
[`BRANDING.md`](../../BRANDING.md) and the store-shot frame 1
[`docs/store-screenshots/f1.html`](../store-screenshots/f1.html) (indigo ground, "Say it. Typed sorts it.").

---

## 1. Point of the video

| | |
|---|---|
| **Promise (one line)** | Say your day out loud, even in Taglish, and Typed turns it into tasks and pesos on your phone. |
| **Viewer** | Filipino 20–35s, phone-first, juggle work, bills and family errands, get overwhelmed by busy apps (ADHD or ADHD-ish). |
| **One feeling** | Relief: "I just talk, and my day sorts itself." Calm, not hype. |
| **Where it runs** | Play Store preview video (as a YouTube link), Reels, TikTok, YouTube Shorts. |

What the platforms imply:
- **Sound off by default.** Every beat reads with captions alone; VO is optional garnish.
- **Hook in the first 1.5 s.** Open on the + already held and words arriving, not on a logo.
- **Loop-friendly end.** The end card sits on the same indigo ground and the last frame
  fades into frame 1, so a replay feels seamless on Reels/TikTok.
- **Safe zones.** Keep captions and the end card out of the bottom ~20% and top ~12%
  (platform UI covers them on Reels/TikTok/Shorts).
- **Play Store** takes a YouTube URL only (public or unlisted, embeddable, monetisation off),
  shown over the 1024×500 feature graphic. Google asks that preview videos be mostly real
  in-app footage ([Play Console Help](https://support.google.com/googleplay/android-developer/answer/9866151?hl=en),
  [summary](https://dev.to/bhaveshvaghela/app-store-and-google-play-preview-videos-what-apple-and-google-actually-require-3625)).
  A vertical video plays letterboxed on Play; that's acceptable, but see Open question 3.

---

## 2. Beat sheet (30.0 s, 7 shots)

Look: same campaign as the store shots. Indigo radial ground (`#6B6BE0 → #5B5BD6 → #4646B8`),
the real phone screen in a dark bezel tilted −7°, Outfit 600/700 white headlines ending in
the red period, the faint giant `t.` watermark. One small addition per shot at most (a
popped-out card, a push-in). Captions are the headline; there is no second text line.

| # | Time | On screen (real app) | Caption (Outfit, white) | Music / SFX | Out |
|---|---|---|---|---|---|
| 1 | 0.0–2.0 | **Hook.** Close on the + button: thumb already down, the accent ring fills (0.38 s), the voice sheet grows out of +. First words blur in. Phone fills ~90% of frame, no tilt yet. | **Say it messy.** | Soft pad + first beat lands at 0.4 s when the sheet opens. Light "whoosh" on the grow. | Pull back (spring) to the tilted phone on indigo |
| 2 | 2.0–7.0 | The memo fills in word by word from a blur: *"Bayaran yung Meralco bukas, tapos i-text si Mama. Spent 250 on lunch."* "Meralco", "bukas", "i-text si Mama" light up purple; "250" lights up green. | **Taglish is fine.** | Music settles into a calm groove (~90 BPM). | Hard cut on the beat |
| 3 | 7.0–10.5 | Result cards pop in, one per beat: TASK *Pay Meralco · Tomorrow*, TASK *Text Mama*, MONEY *Lunch ₱250*. The Lunch card pops out of the phone over the indigo (store-shot style, −2°). | **Typed sorts it.** | Three soft "tick" pops, one per card. | ✓ tap |
| 4 | 10.5–15.0 | Tap ✓: cards drop, the sheet shrinks back into +, new rows land on Home with a glow while others make room. Money line digits roll down to the new per-day figure. | **Into your day.** | Gentle descending "whoop" on the shrink. | Push-in (code zoom) on the money line |
| 5 | 15.0–19.0 | Close on the money line: pace ring, "₱1,068 a day", "5 days to payday · ₱5,340 left". Hold still; let it read. | **₱ for today, until payday.** | Music only. | Slide up to Up next |
| 6 | 19.0–24.0 | Up next card: tap **Done**. The circle squeezes and pops, check draws, strike draws; the next task glows in. A section's done line appears ("✓ 2 done · …"). | **It tidies itself.** | One "tick" on the press. | Dip to indigo |
| 7 | 24.0–26.5 | Status bar shows the airplane icon (real, captured in airplane mode). Hold +, a short memo transcribes anyway. | **Transcribed on this phone. Works offline.** | Music thins out. | Phone slides down and away |
| 8 | 26.5–30.0 | **End card** on indigo: the `t.` mark, wordmark "Typed" (Outfit 600, red y `#FF7A66`), line "Notes, tasks and money. Just say it." then the CTA (Play badge or "Join the beta", see Open question 1). | (the card is the caption) | Music resolves on a soft final chord at 29.5 s, tail fades so the loop isn't jarring. | Last 8 frames cross-fade toward shot 1's opening frame |

**VO (optional, one line, Taglish-friendly):** over shot 2–3, a real voice saying the memo
itself. Best: record the actual memo you speak in shot 2 (the S23 recording keeps no mic
audio by default, so record it separately on a second phone at the same time). No narrator.

### Claims: what is and isn't allowed

| Claim | OK? | Evidence |
|---|---|---|
| "Transcribed on this phone" / "Works offline" | Yes | `lib/voice/transcriber.dart`: `onDevice: true`, and the app refuses to start if no on-device recogniser exists ("Never fall back to a cloud recogniser"). |
| Voice model runs on the phone | Yes | `lib/voice/voice_model.dart`: llama.cpp `voice-shaper-v3.gguf` runs locally. Caveat: it's an optional **~444 MB one-time download** from GitHub, Android only. Don't imply it ships in the install. |
| No account / no tracking | Yes | No login, no Firebase/analytics/Sentry in `pubspec.yaml` or `lib/`. |
| "Encrypted" / "private vault" / "nothing ever leaves your phone" | **No** | Plain `shared_preferences` + files; Android Auto Backup is on (`allowBackup` unset), so text can go to the user's Google backup. Say "transcribed on this phone", not "stays on your phone". |
| "Free" | Ask | Not verified in the repo (Open question 2). |
| Taglish understood | Yes, with a dry run | Voice model v3 was trained on Taglish memos; still, record the exact memo several times and use a take where every card is right. Never fix a card in post. |

---

## 3. Assets

Legend: ✅ exists in repo · 🟡 partly / needs adapting · ⬜ must be made.

### Screen recordings

| # | What | Demo data needed | Source | Spec | Status |
|---|---|---|---|---|---|
| R1 | Hold + → ring → sheet grows → Taglish memo transcribes with highlights → cards pop (shots 1–3) | Home seeded (below). Voice model v3 downloaded. Phone language set so Taglish transcribes well. | **S23 only** (real speech + model) | Native 1440×3088 or scrcpy, 60 fps, high bitrate | ⬜ |
| R2 | ✓ save → cards drop → sheet into + → rows glow → money line rolls (shot 4) | Same session as R1 (one continuous take preferred) | S23 | same | ⬜ |
| R3 | Money line, still (shot 5) | Payday 15th/30th, cutoff budget ₱11,000, spending so per-day reads ~₱1,068 with 5 days left | Web build **or** S23 | Web: Playwright 412×915 @ DPR 3 → 1236×2745, 60 fps | 🟡 seed exists |
| R4 | Up next Done → tick → next glows, done line (shot 6) | A timed task ~40 min out ("Send the supplier quote 2:00 PM"), two more timed tasks after it | Web or S23 | same | 🟡 seed exists |
| R5 | Airplane-mode memo (shot 7) | Any; short English memo ("Gym at 6:30") | **S23 in airplane mode** | same | ⬜ |
| R6 | Clean Home at rest (fallback / loop frame) | Home seed | Web | still PNG + 3 s video | 🟡 |

Seed data: `integration_test/store_shots_test.dart` (uncommitted) already seeds the right
state (Work/Home/Baguio todo lists, Gift ideas note, a Spending ledger with Grab, Jollibee,
PLDT Fibr, Puregold…, payday `{days:[15,30]}`, budget ₱11,000) and includes a fake
`Transcriber` (`_Voice.say()`). Reuse it rather than the old scratchpad script. For the web,
add a Playwright pass with `recordVideo` on top of the seeded build, or screen-record the
`flutter drive` run. On the web, voice uses the fake transcriber and the rule parser (the
model is Android only), so **shots 1–3 must come from the S23**.

Device capture tips:
- Use [scrcpy](https://github.com/Genymobile/scrcpy) `--record` (no on-device overlay,
  60 fps) or Samsung's recorder with "show touches" off. A real thumb is not needed;
  the + ring and press squeeze already show the touch.
- Clean status bar: fixed time (9:41 like the store shots), full battery, no notifications.
  If Samsung ignores Android's demo mode, cover the status bar with a matching strip in the
  composite (allowed "small addition"), except in R5 where the airplane icon must be real.
- Seeding the S23: your real data lives in the installed beta. Make an in-app backup first,
  or use a secondary user / Secure Folder install, then type the seed by hand (it's small).
- Do 5–10 takes of R1+R2; keep the best uncut one.

### Brand, type, colour

| Item | Value / file | Status |
|---|---|---|
| Mark `t.` | `assets/branding/typed-mark.svg`, `design/branding/monogram.svg` | ✅ |
| Wordmark | `design/branding/wordmark.svg` (Outfit 600 as paths; recolour y to `#FF7A66` on indigo) | ✅ |
| App icon | `design/branding/icon-1024.png` | ✅ |
| App font | **DM Sans** (all UI); **Roboto** for the ₱ glyph (fallback); **JetBrains Mono 700** for `t.`; **Material Icons Round** | ✅ Google Fonts (OFL/Apache) |
| Caption font | **Outfit** 600/700 (as the store shots) | ✅ Google Fonts |
| Ground | radial `#6B6BE0 → #5B5BD6 → #4646B8` (from `f1.html`) | ✅ |
| App colours | bg `#181B1E`, card `#232629`, fg `#E8EAEC`, muted `#8A929A`, **accent `#7C7CE8`**, income `#3CA06B` (money in / spending dots / pace ring only), warning `#E8B451`, expense `#E0634F` (over budget only) | ✅ |
| Brand red | `#CC4D3C` (light) / `#E0634F` (dark) / `#FF7A66` on indigo for the y and the period | ✅ |
| No category colours | Cards keep their real grey icons; nothing gets tinted per category | rule |

### Sound, text, end card

| Item | Notes | Status |
|---|---|---|
| Music | Calm lo-fi / soft acoustic, 85–95 BPM, no vocals, clear downbeat at ~0.4 s. Sources: YouTube Audio Library (free), Uppbeat, Artlist, Epidemic Sound. Check the licence covers paid ads if you'll boost posts; on TikTok/Reels business accounts, platform music is limited to their commercial libraries, so bake your licensed track in. | ⬜ |
| SFX | Soft tick (×4), one whoosh (grow), one shrink "whoop". Freesound CC0 or the same library as the music. Keep under the music; no cartoon pops. | ⬜ |
| Captions | 7 lines from the beat sheet, burned in (Outfit, white, 64–80 px at 1080 wide, red period). Also export an `.srt` for YouTube. | ⬜ |
| End card | Built in code: mark, wordmark, one line, CTA. 3.5 s. | ⬜ |
| Play badge | Official "Get it on Google Play" badge only from [the badge page](https://play.google.com/intl/en_us/badges/): don't recolour or redraw, min 28 px tall on screen, clear space ¼ of its height, solid background, and **never put it on the phone screen**. Add "Google Play and the Google Play logo are trademarks of Google LLC." if space allows ([guidelines](https://partnermarketinghub.withgoogle.com/brands/google-play/google-play/lockups-icons-badges/)). Only use it once the listing is public. | ⬜ |
| Feature graphic | 1024×500, needed for the Play video to show at all | ⬜ |

---

## 4. Route: Google Flow vs video code

**What they are**
- **Google Flow**: Google's AI filmmaking tool on Veo. Every account gets 50 credits/day;
  current models are Veo 3.1 Lite (10 credits per 4–8 s 720p clip) and Omni Flash 1.2;
  1080p/4K upscaling depends on the plan
  ([pricing summary](https://www.zemith.com/en/learn/google-flow-pricing),
  [another](https://honeyvid.ai/learn/google-flow-pricing/),
  [Veo](https://en.wikipedia.org/wiki/Veo_(text-to-video_model))). Third-party figures; check
  Flow's own help page before buying.
- **Remotion**: videos as React components, rendered to MP4. Free for individuals and
  companies of up to 3 people, including commercial use
  ([licence](https://v3.remotion.dev/docs/license), [2026 summary](https://www.fluos.io/blog/is-remotion-free)).
- **Motion Canvas**: MIT TypeScript animation tool with a live editor; best for vector
  explainers, outputs image sequences, and the core is quiet since late 2024 (fork: Revideo)
  ([repo](https://github.com/motion-canvas/motion-canvas), [comparison](https://snapcn.dev/remotion-vs-motion-canvas)).

**For this video**

| | Google Flow (Veo) | Remotion + real recordings | Motion Canvas |
|---|---|---|---|
| Fidelity to real UI | **Poor.** Generates pixels; phone screens come out as plausible fake UI. It breaks the real-screens rule and Play's "representative" rule | **Exact:** the footage *is* the app | Exact for footage, but video is a weaker fit |
| Timing / springs | Prompt-level only; no frame control | Frame-exact; `spring()` takes mass/damping/stiffness, so the identity springs port 1:1 (below) | Frame-exact |
| Captions | Must be added elsewhere anyway | React text in Outfit, reusing f1.html's CSS | Yes |
| Cost | Free tier to ~$20/mo; credits burn on rerolls | Free (you're under 4 people) | Free |
| Iteration | Each reroll is a lottery | Hot-reload preview; change a caption and re-render in a minute | Good |
| Reproducibility | Low (same prompt, different clip) | Full: code + recordings in git → same MP4 | Full |
| Solo-dev effort | Low for b-roll, high to make it honest | Medium: you already write HTML/CSS for store shots (`f1.html`, Playwright) | Medium-high; new paradigm |

Converting the identity springs to Remotion (`damping = 2·ratio·√stiffness`, mass 1):
fast spatial `{stiffness:800, damping:34}`, default spatial `{380, 31}`, slow spatial
`{200, 23}`, standard fast `{1400, 67}` ([Remotion spring](https://www.remotion.dev/docs/spring)).

**Recommendation: pure code. Use Remotion to composite real S23 + web recordings on the
indigo store-shot ground, with captions, the end card and audio, and use no AI-generated
footage in v1.** The whole sell is the real voice moment. Any Veo shot of a phone would be
invented UI, which you've already rejected. The campaign look is also HTML/CSS you already
own, so Remotion reuses it almost as is.

Optional later, for a Reels-only A/B cut: a single 1.5 s Flow b-roll before shot 1 (e.g. a
hand on a jeepney rail, a busy desk, **no screen visible**). Don't use it in the Play
version.

---

## 5. Production steps

| # | Step | Time |
|---|---|---|
| 1 | Answer the open questions; lock the 7 captions and the memo sentence. | 0.5 h |
| 2 | Dry-run the Taglish memo on the S23 with model v3 until it gives exactly Pay Meralco · Tomorrow / Text Mama / Lunch ₱250. If it never does reliably, change the sentence, not the footage. | 1 h |
| 3 | Back up the phone's data, seed demo data, set a clean status bar, enable airplane mode for R5. | 1 h |
| 4 | Record R1+R2 (5–10 takes), R5 on the S23 via scrcpy at 60 fps. Record the spoken memo on a second phone for optional VO. | 1.5 h |
| 5 | Web captures: `flutter build web` (or `flutter drive` with `store_shots_test.dart`) → Playwright `recordVideo` at 412×915, DPR 3, for R3, R4, R6. | 1.5 h |
| 6 | Pick music + SFX; mark beat times (downbeat at ~0.4 s). | 1 h |
| 7 | `npx create-video@latest` in `docs/launch-video/remotion/` (or a sibling folder outside `lib/`). Port f1.html's ground, phone bezel, tilt and caption styles into components. | 2 h |
| 8 | Lay out the 8 shots on the timeline, add spring push-ins/pull-backs, pop-out card for shot 3, end card, loop cross-fade. | 3–4 h |
| 9 | Audio: music, SFX, optional VO; normalise to **−14 LUFS integrated, true peak ≤ −1 dBTP** (one master for YouTube/Shorts/Reels/TikTok) ([ref](https://www.soundveo.com/blog/loudness-levels-youtube-tiktok-podcasts/), [ref](https://hormesislabs.com/tonepeak/how-loud-should-video-be-tiktok-instagram-youtube)). | 1 h |
| 10 | Render **1080×1920, 30 fps, H.264, ~16–20 Mbps, AAC 320 kbps** (60 fps is optional; the springs look smoother but Reels/TikTok often play 30). Export `.srt`. | 0.5 h |
| 11 | Review on a phone with sound **off**, then on: can each caption be read in time? Is anything busy? Check safe zones with a Reels/TikTok overlay. | 1 h |
| 12 | Upload: YouTube (unlisted, no monetisation, use the `watch?v=` URL in Play Console) + feature graphic; then Reels/TikTok/Shorts natively. | 1 h |

**Total: about 2 working days**, most of it on step 8 and on getting a clean take in steps 2–4.

---

## 6. Open questions

1. **CTA: is the Play listing public at launch?** If so, end with the official Play badge.
   If it's still a sideloaded beta, end with "Join the beta" + a link in the bio (and
   remember Play Protect warns on sideloaded APKs).
2. **Is Typed free (no paid tier at launch)?** If yes, add "Free · No account" to the
   end card. If not, drop "Free".
3. **One vertical cut for everything, or a 16:9 cut too for the Play listing?** Vertical
   plays letterboxed on Play. A 16:9 recut from the same Remotion project is ~1 h extra.
4. **Is the Taglish memo OK for shot 2**, or do you want your own real ramble? It must
   be spoken by a real person on the real build either way.
