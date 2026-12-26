# RUNBOOK: "Typed video library", one artifact with every launch video, grouped by phase

Agent: **Pia** (Page), Sonnet 5.5 at medium effort. Opus wrote this file and makes no edits.

## Rules

- Never run git add, commit, stash or checkout. Don't touch anything in the repo except reading `docs/launch-video/renders/`.
- Work in a new scratchpad folder: `<scratchpad>/library-page/`, holding `index.html`, `v/` and `p/`.
- Never re-render the videos. Only **transcode copies for the web** (step 1).
- **New artifact**, private. The title is "Typed video library" and the icon is `video`. Read the claude-artifacts `guide` topics **pages** and **design** before writing the page. Call `describe_capabilities` before deciding how picks are saved (step 3).
- If the same failure happens twice, STOP and report.

## 1. Web copies

`R` = `docs/launch-video/renders`.

- **Videos:** for every MP4 in the manifest, write `v/<same name>.mp4` with ffmpeg `-vf scale=-2:960 -c:v libx264 -crf 26 -preset slow -pix_fmt yuv420p -c:a aac -b:a 128k -movflags +faststart`. 9:16 files become 540×960. For square files, use `scale=720:720` instead. Keep the sound.
- **Posters:** `p/<name>.jpg`, the frame at 40 % of the duration, 360 px wide, `-q:v 4`.
- **Slideshow:** copy `R/v2/formats/slideshow/01.png`–`06.png`, downscaled to 540 px wide, into `p/slide-0N.jpg`.
- Record each file's duration from ffprobe on the **original**.
- Budget: each publish call can carry at most 64 MiB, so publish in several `publish_files` calls if needed. Create with the first batch, then patch with the next batches using `base_version` from the last result.

## 2. Manifest (the order on the page = this order)

Every item has a title, a one-line description and a status chip. Use the text below exactly.

### Phase 1: UGC launch video (Dec 11–13). AI woman in a jeepney, real app footage

| File | Title | Description | Status |
|---|---|---|---|
| `R/v2/endings/typed-ugc-F-endB-checked-off-checklist.mp4` | Hook F + Checklist outro | Opens on her mid-sentence, shrinks into the speaking bubble; the day fast-forwards; checklist end card. | Approved outro |
| `R/v2/endings/typed-ugc-F-endB-checked-off-sayit.mp4` | Hook F + Say it outro | Same cut, "Say it" end card. | Approved outro |
| `R/v2/endings/typed-ugc-F-A2-endB-checked-off-checklist.mp4` | "The Ask" take 2 + Checklist | Re-generated opening shot (calmer voice, still background). | Waiting on your listen |
| `R/v2/endings/typed-ugc-F-A2-endB-checked-off-sayit.mp4` | "The Ask" take 2 + Say it | Same, Say it card. | Waiting on your listen |
| `R/v2/endings/typed-ugc-B-endA-checked-off.mp4` | Ending A: next morning | Pay Meralco done before Mama asks again. | Option |
| `R/v2/endings/typed-ugc-B-endB-checked-off.mp4` | Ending B: the day | The afternoon and evening fast-forward. | Option |
| `R/v2/endings/outro-options-reel.mp4` | Outro options | All four end cards back to back. | Reference |

### Phase 2: "Saan napunta?" money ad (Dec 13). No person, real screens, ₱ pile

| File | Title | Description | Status |
|---|---|---|---|
| `R/v2/concept/typed-saan-napunta-checked-off-bg-grid-novoice.mp4` | Paper grid ground | Same ground as the store screenshots. | Picked ground · needs your voice |
| `R/v2/concept/typed-saan-napunta-checked-off-bg-paper-novoice.mp4` | Crumpled paper ground | | Option |
| `R/v2/concept/typed-saan-napunta-checked-off-bg-gradient-novoice.mp4` | Drifting gradient ground | | Option |

### Phase 3: Trial reels (Dec 13). Six hooks on one body, for Instagram Trial Reels

These are the 10 files `R/v2/reels/typed-reel-*-novoice.mp4`. The title is the hook and body from the file name, written as "H1 · Money · Checklist". There's no description. Status for all: "Trial reel".

### Phase 4: Reel formats (Dec 14–15). Six different formats, each with its own Checked Off-style track

| File | Title | Track (in the description) |
|---|---|---|
| `R/v2/formats/typed-format-A-storytime-novoice.mp4` | A · Storytime | Day Eleven |
| `…-B-chat-novoice.mp4` | B · Chat skit | Manila Sitcom Bounce |
| `…-C-race-novoice.mp4` | C · Type vs say race | Stopwatch |
| `…-D-receipt-novoice.mp4` | D · Receipt | Long Receipt |
| `…-E-listicle-novoice.mp4` | E · 3 bagay listicle | Top Three |
| `…-F-satisfying-novoice.mp4` | F · Satisfying | All Done |

Description: "Track: <track>". Status: "Polished". Add one more card, **I · Slideshow**: a swipeable strip of the 6 slide images with no video. Its status is "Carousel (4:5 also built)".

### Phase 5: Loops (Dec 20). White ground, chips snap into the real app, "typed." bookends, Checked Off's ending

| Files | Title | Description |
|---|---|---|
| `R/v2/loops/typed-loop-L1-say-it-{916,11}.mp4` | L1 · Say it, sorted | A voice memo's words snap into two expenses and a task. |
| `R/v2/loops/typed-loop-L2-per-day-{916,11}.mp4` | L2 · Your ₱ a day | Three expenses fly in; ₱1,370 a day drops to ₱1,228. |
| `R/v2/loops/typed-loop-L3-rich-note-{916,11}.mp4` | L3 · Messy note, clean note | Raw markers snap onto the formatted note. |

Status: "Latest". Each card has a small 9:16 / 1:1 switch that swaps its video.

### Phase 6: Talk it (Dec 21). Her voice and the real app catching it

| Files | Title | Description |
|---|---|---|
| `R/v2/talk/typed-talk-T1b-app-{916,11}.mp4` | Talk it | One sentence, said out loud. Watch the app catch each part and sort it. |

Status: "Latest · voice is AI (F2c)". It has the same 9:16 / 1:1 switch.

## 3. The page

- **Look:** a light page, the brand ink #1A242E, and the coral #CC4D3C used only for the "typed." period in the header "Typed video library". Font: Outfit (Google Fonts). It must work on a phone first; the user reviews on their phone.
- **Phase nav:** a sticky top bar with six chips (P1 … P6). Each chip scrolls to its phase. Every phase section has its heading, its date and its italic one-line summary from the manifest heading, then a horizontal scroll-snap row of cards. Cards are min(78vw, 300px) wide.
- **Card:** `<video controls playsinline preload="none" poster>`, muted until the user taps play, with no autoplay because there are many videos. Below it go the title, the description, the status chip and the duration.
- **Pick control on every card:** three buttons, **Keep / Maybe / Cut**. The selected one is filled; tapping it again clears it. Each needs `aria-pressed` and a minimum height of 44 px.
  - Save the picks the way `describe_capabilities` says is supported for keeping data between visits. If nothing is supported, use `localStorage`, wrapped in try/catch, and show a one-line note when it fails.
- **Summary bar** (fixed at the bottom): the counts "Keep n · Maybe n · Cut n", plus a **Copy my picks** button. It copies a plain-text list grouped by phase, like `P4 · C · Type vs say race: Keep`, so the user can paste it to Claude.
- Each video must actually play: check the served URL of one file per phase after publishing (read_artifact / list_files).

## 4. Report

- the artifact URL, slug and version;
- the file count and the number of publish calls;
- the total size;
- any manifest file that was missing;
- how the picks are saved.
