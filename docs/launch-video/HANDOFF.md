# Launch video: handoff (2026-12-12)

This is where the Typed UGC launch video stands, written so a new chat can pick it up. The full history is in [FLOW.md](FLOW.md), Rounds 1–6 and the notes after them.

## Where it stands

**Round 7 (latest, FLOW.md):**
- The user asked for three things: cut the intro, bring back the bubble of her talking, and polish Checklist and Say it with no "MIDI tones".
- I sent two renders:
  - `renders/v2/endings/typed-ugc-F-endB-checked-off-checklist.mp4`
  - `renders/v2/endings/typed-ugc-F-endB-checked-off-sayit.mp4`
- The user is choosing between Checklist and Say it, and between ending A and ending B.

**The cut, hook F:**
1. **0–1.45 s:** her F2c shot, already talking. F2c is Flow's edit of F2 with the passengers removed. It's framed closer, like a hand-held phone video, with the POV caption in native text style.
2. **1.45 s:** the shot shrinks into the top-right bubble over 0.42 s. A coral ring pulses with her voice until she finishes, around 5.3 s.
3. **The app:** take4, with ending B and the clock pill.
4. **About 17.9 s:** the outro, Checklist or Say it.

Only F2's woman appears anywhere in the cut.

Nothing is committed. Everything below is untracked on branch `design-consistency`.

## Pipeline (tool/launch_video/)

| File | Does |
|---|---|
| `record.mjs` | Records the app take in a headless browser: frames plus `events.json` (labels, taps, clocks, swipe). take4 is the "day" take used by the endings. |
| `beats.py` | Writes `build/launch_video/beats.json`. Bed `checked-off`: 104.95 bpm, period 0.5717 s. |
| `compose.mjs` | Builds the timeline, draws every frame with Playwright, writes `timeline.json`, calls `mix.py`, and encodes at 30 fps, crf 17. |
| `outros.mjs` | The end cards: `basic` (the old card), `recap`, `checklist`, `sayit`, `bookend`. Each is `{len(beats), css, html, draw(e, OB), sfx(beats)}`. `draw` is sent to the page as source code. |
| `captions.mjs` | Caption text. |
| `mix.py` | The sound: hook audio, her voice, the music bed (beat-spliced, then a low-pass sweep and an S-curve fade under the card) and UI sounds made of filtered noise, with no pitched tones (`tap`, `hold`, `whoosh`, `pop`, `drop`, `check`, `ticks`, `logo`). Output is −13.4 LUFS. |
| `listen.py` | Whisper audio gate for new Flow clips: `hook` (no speech) or `mama`. |

```
node tool/launch_video/compose.mjs F checked-off B checklist
#                                  hook bed     ending outro
# hook: F (her F2 shot talking, into the bubble) | S (B3, no call) | B (old B3 cut, with Mama's call) | C
# ending: A | B. Hooks F and S require an ending. The outro defaults to basic.
```

- Output goes to `docs/launch-video/renders/v2/endings/typed-ugc-<HOOK>-end<E>-<bed>[-<outro>].mp4`.
- One render takes about a minute. Different outros can render in parallel.
- Outro moves land on the card's beats, `OB.beats`: the first beat at least 0.25 s into the card, then every 0.5717 s.
- Card length is `B[3] + 1.5`. The recap is longer, at `B[4] + 1.5`.

## The four outros

1. **Recap.**
   - Her sentence appears in a dark "Listening…" sheet.
   - Three cards pop out of it, one per beat: Pay Meralco, Text Mama, ₱250 Lunch.
   - The cards fold up over the logo lockup.
2. **Checklist (polished in Round 7).** A giant "Notes / Tasks / Money" list ticks itself off, one item per beat. Each tick draws its check and plays the app's done burst. The words then gather into a single row of chips under the wordmark, followed by "Just say it." and the CTA.
3. **Say it (polished in Round 7).** The app's own voice bar listens while "Say it." lands word by word. A tap on its ✓ shrinks the bar into the caret. "It's Typed." types itself out silently, and its period lands on a beat.
4. **Bookend.**
   - Cuts back to her, a still from B3-hook at 7.55 s, with the POV caption.
   - The shot shrinks to a tilted photo, and her reply pops under it: "Ma, nasa list ko na. Seen ✓✓".
   - Then the lockup.

The lockup is the real app icon (`design/branding/icon-1024.png`), the "Typed" wordmark with a coral y, a tagline and a "Link in bio" pill. Everything stays above y 1560, because TikTok and Reels cover the bottom and the right edge with their own buttons.

## Rules from the user

- **Her face must stay consistent.** The user shelved the video once because Veo drew a visibly different woman in each clip. They said "you cannot create a coherent video". Hook S and Bookend both use the same B3-hook clip, so her face is consistent. Any new Flow or Veo clip has to solve one consistent face first.
- **Paid Flow/Veo generation:** after any failed check, stop and show the user. Never re-roll blindly. Show failed frames honestly.
- **Her voice:** it plays only over the app, or over a shot where she is visibly speaking (hook S). Never over any other non-app shot.
- **Checking sound:** Claude can't hear, so check audio with faster-whisper large-v3 from the venv `C:/Users/shahe/ml/listen-venv/Scripts/python.exe`.
  - Decode through an ffmpeg pipe, as `listen.py`'s `audio()` does. The venv's `av` is incompatible with faster-whisper's decoder, and the venv has no scipy.
  - On instrumental music, Whisper hallucinates "Terima kasih telah menonton!". That means there are no vocals.
- **Git:**
  - Commit or push only when asked.
  - Never `git add -A`, and never stage the local deletions under `tools/voice_model`.
  - Never write "encrypted" in any copy.

## Open

- The user's pick: outro, ending A or B, and the tagline.
- CTA wording. "Link in bio" is a placeholder until the Play Store listing is live.
- Flow Music commercial-use terms for the bed.
- A real S23 recording of the app for the Play Store cut, plus a status bar on the app footage.
- An app gap: the rule parser misses Tagalog verbs ("Bayaran yung Meralco bukas").
