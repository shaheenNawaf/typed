# Runbook: the opening hook (Google Flow)

For: an agent with Claude in Chrome and Bash. Follow every step in order. Do not skip,
reorder, improvise, or "improve" anything. Where a step says STOP, stop and report.

## What this produces

Two clips, nothing else:

1. **Hook clip** (8 s, silent apart from jeepney sound). She listens to a call with the phone at
   her right ear, realises she forgot the bill, then brings the phone in front of her mouth. It ends
   exactly on the user's image "Woman holding phone in jeepney".
2. **Mama's voice clip** (8 s). Only its audio is used: Mama saying the reminder line. Her voice
   gets its own clip because Veo gives any quoted line to whoever is on camera, which is why the
   protagonist "said" Mama's line last time.

Out of scope: everything else. That includes the talking shot (the user's 360p clips), the café
shot, the edit, any code, and any re-render.

## Hard rules

- R1. Never delete, trash, rename, edit, or "Animate" any existing asset. Never click **Edit** or
  **Animate** under an image. Never click the trash icon.
- R2. Generate only what a step tells you to. Output count is always **x1**.
- R3. Credit cap: **40 credits in total.** That's at most 2 hook attempts (10 each) and 2 Mama
  attempts (10 each). Images cost 0. If a cost line reads anything other than the number the step
  says, STOP.
- R4. A newline in Flow's prompt box sends the message. Type each prompt exactly as given, as one
  line, with the `type` action.
- R5. Never put quoted dialogue in the hook prompts. Copy prompts exactly; change no words.
- R6. Ignore pop-up toasts ("moved to trash", tips). Never click Undo.
- R7. Before clicking anything in the viewer's top-right icon row, zoom in on it first. The
  **download** icon sits directly left of the **trash** icon.
- R8. If anything doesn't match what a step describes (a missing button, a different label, an
  error, a wrong preview), STOP and report what you see, with a screenshot.

## Fixed facts

- Project: `https://flow.google.com/u/3/project/3bd440fe-146b-4334-8474-86d49b0afe3a`
  (Google account `/u/3/`; the title reads "Typed launch video").
- **End frame asset: "Woman holding phone in jeepney"**, asset id
  `47dbbb02-3954-4f83-9c36-ca6ce882790a`. It shows one woman in a mustard-yellow t-shirt with a
  white tote, holding a phone in front of her mouth and looking to the right of the picture. Behind
  her are a maroon seat backrest at shoulder height and a window with street traffic. **No other
  people are in the image.**
- Wrong assets. Never pick these as reference, start or end:
  - "Woman talks into phone": the older still; it has other passengers.
  - "Woman talking on phone jeepney": rejected stills; they have passengers.
  - Anything with a paper bag in it.
- Repo root: `c:/Users/shahe/personal-projects/typed`. Review images go in
  `build/launch_video/review/` (create it if needed).
- Downloads land in `C:/Users/shahe/Downloads` as `<asset title>_<8 hex>.mp4`.
- **The listener.** You can't hear, so all audio checks are done by `tool/launch_video/listen.py`.
  It runs a local speech model (Whisper large-v3, already installed; nothing is uploaded) through
  its own Python:

  ```bash
  /c/Users/shahe/ml/listen-venv/Scripts/python.exe tool/launch_video/listen.py <hook|mama> "<clip>"
  ```

  It prints a JSON report, then a **last line** that is exactly `PASS`, or starts with `FAIL:`
  followed by the reasons. Use that last line as the result, word for word. Don't add your own
  opinion of how a clip sounds, and don't re-run it hoping for a different answer: the same clip
  always gives the same result. It takes about 20 s (hook) or 45 s (mama). Give the Bash call a
  `timeout` of 300000. If it prints a Python error (`Traceback`) instead of PASS/FAIL, STOP.

## Step 1: open the project and check it

1. Call `tabs_context_mcp`, then open the project URL in a new tab with `tabs_create_mcp` and
   `navigate`. Wait 3 s and take a screenshot.
2. Check: the top-left title reads "Typed launch video", and a grid of media tiles is visible. If
   not, STOP.
3. Check the Flow Agent toggle (the sparkle icon right of the settings chip in the bottom prompt
   bar). It must show a slash through it, meaning off. If there's no slash, click it once, then
   screenshot to confirm the slash. If it still has no slash, STOP.

## Step 2: start frame (image, free)

1. Click the settings chip in the bottom prompt bar (it reads e.g. "Video · 720p · 8s ▯ x2" or
   "Nano Banana 3 ▯ x2"). A panel opens.
2. In the panel, set:
   - **Image** tab
   - aspect **9:16**
   - model **Nano Banana 3**
   - **2k**
   - output **x1**
   
   The cost line must read "0 credits". Press Escape.
3. Click the **+** at the left end of the prompt bar. The asset picker opens. Type
   `Woman holding phone in jeepney` in "Search assets". Click the entry with that exact title.
4. Zoom in on the preview. It must match the end frame asset described under "Fixed facts": one
   woman, phone in front of her mouth, maroon backrest, no other people. If it doesn't, STOP.
   Click **Add to prompt**.
5. Click the prompt text field and type this exactly:

   ```
   Recreate the reference photo exactly: the same woman, face, hair, mustard-yellow t-shirt and canvas tote bag; the same jeepney interior with the same maroon seat backrest behind her and the same window and street behind it; the same camera position, framing, light and phone-camera grain. Nobody else is in the frame. Change only her pose: she holds her phone pressed against her right ear, which is on the left side of the picture, listening to a call, with the back of the phone toward the camera. Her lips are closed and her expression is calm and neutral. No text, no logos, no readable signs.
   ```

6. Click the send arrow at the right end of the prompt bar. Wait 40 s, then screenshot. The new
   image is the first tile in the grid. If it still shows a percentage, wait 15 s more (repeat up
   to 4 times).
7. Click the new tile to open it, then zoom in on the image. **Pass only if every item is true:**
   - a. The phone is pressed against her ear on the **left** side of the picture.
   - b. There is **no other person** anywhere, not even a shoulder, arm or face at the edges.
   - c. The maroon backrest is behind her at shoulder height, with the window above it.
   - d. Same mustard-yellow t-shirt and white tote.
   - e. No text or logos anywhere.
   - f. Her lips are closed.
8. Pass: write down the tile title shown top-left in the viewer. Click the back arrow (top-left)
   and go to Step 3.
   Fail: click the back arrow and repeat Steps 2.3 to 2.7 once more (free). Allow at most 3 image
   attempts in total. After 3 fails, STOP and report a zoom of each attempt.

## Step 3: hook clip (video, 10 credits per attempt, max 2 attempts)

1. Click the settings chip. Set:
   - **Video** tab
   - **Frames**
   - **9:16**
   - model **Veo 3.1 - Lite** (it shows 720p, 8s)
   - output **x1**
   
   The cost line must read **"10 credits"**. If it doesn't, STOP. Press Escape.
2. The prompt bar now shows **Start** and **End** slots. Click **Start**. In "Select a frame image",
   the new start frame from Step 2 is the top entry. Click it and zoom in on the preview. It must be
   the image that passed Step 2.7 (phone at ear, left side of the picture, nobody else). Click
   **Add to prompt**.
3. Click **End**. Search for `Woman holding phone in jeepney` and click that entry. Zoom in on the
   preview: one woman, phone in front of her mouth, no other people. Click **Add to prompt**.
4. Zoom in on the two slot thumbnails. Left (Start) shows the phone at her ear; right (End) shows
   the phone at her mouth. If they're swapped, click the ⇄ arrow between them, then zoom in again
   to confirm.
5. Click the prompt text field and type this exactly:

   ```
   Vertical handheld phone video, casual and unpolished, filmed from the opposite bench of a jeepney, with small natural shake from the road. She is on a phone call with the phone pressed to her ear, listening quietly. Her mouth stays closed for the whole video: she does not speak, mouth words or move her lips. While listening, her eyes widen as she realises she forgot to pay a bill, she presses her lips together, closes her eyes for a moment and exhales through her nose. Then she gives a small determined nod, lowers the phone from her ear and holds it in front of her mouth, ready to record a voice memo. Nobody else appears in the frame at any time, and the background stays exactly as in the first frame. Audio: jeepney engine rumble and street traffic only, with no voices, no dialogue and no speech of any kind. No on-screen text, subtitles, captions, logos or readable signs. Natural phone-camera grain, no beauty filter, no cinematic colour grade.
   ```

6. Click the settings chip once more and confirm "x1" and "10 credits", then press Escape. Click
   the send arrow. Wait 90 s, then screenshot. The new video is the first tile. If it still shows a
   percentage, wait 20 s more (repeat up to 6 times). If it fails, STOP.
7. Download it:
   - Open the tile.
   - Zoom in on the top-right icon row (R7) and click the **download** icon (arrow into a tray).
   - In the menu, click **"720p Original size"**. Wait 5 s.
   - Click the back arrow.
8. Move it into the repo (attempt number `N` = 1 or 2):

   ```bash
   cd "c:/Users/shahe/personal-projects/typed"
   N=1
   F=$(find /c/Users/shahe/Downloads -maxdepth 1 -name '*.mp4' -mmin -3)
   echo "$F"
   ```

   There must be exactly one path printed. If there are zero or more than one, STOP. Then:

   ```bash
   mkdir -p docs/launch-video/flow/hooks/takes build/launch_video/review
   mv "$F" "docs/launch-video/flow/hooks/takes/hook-v3-attempt$N.mp4"
   ```

9. Run the checks:

   ```bash
   cd "c:/Users/shahe/personal-projects/typed"
   N=1
   V="docs/launch-video/flow/hooks/takes/hook-v3-attempt$N.mp4"
   ffprobe -v error -show_entries format=duration:stream=width,height -of csv=p=0 "$V"
   ffmpeg -hide_banner -loglevel error -y -i "$V" -vf "fps=2,scale=180:-1,tile=8x2" -frames:v 1 "build/launch_video/review/hook-v3-attempt$N-grid.jpg"
   ffmpeg -hide_banner -loglevel error -y -t 5 -i "$V" -vf "fps=4,crop=400:400:196:240,scale=200:200,tile=10x2" -frames:v 1 "build/launch_video/review/hook-v3-attempt$N-face.jpg"
   /c/Users/shahe/ml/listen-venv/Scripts/python.exe tool/launch_video/listen.py hook "$V"
   ```

   Read both images with the Read tool. **Pass only if every item is true:**
   - a. ffprobe shows width 720, height 1280, and a duration between 7.5 and 8.5.
   - b. Grid: no text, subtitles or captions in any frame.
   - c. Grid: no person other than her in any frame (edges included).
   - d. Grid: the first frame has the phone at her ear, on the left side of the picture.
   - e. Grid: the last frame has the phone in front of her mouth.
   - f. Grid: no frame shows a doubled or ghosted head, arm or phone.
   - g. Grid: the background stays the same in every frame: maroon backrest and window.
   - h. Face grid: in every image where her mouth is visible and not covered by the phone, her
     lips touch, with no teeth and no dark gap between them.
   - i. The listener's last line is exactly **`PASS`** (no speech and no words heard). Any
     `FAIL:` line fails this item; copy its reasons and the `"transcript"` value into your notes.
10. All pass: go to Step 4.
    Any fail, attempt 1: write down which items failed, then repeat Steps 3.1 to 3.9 with N=2.
    Same prompt, same frames, no changes.
    Any fail, attempt 2: STOP. Report both attempts' failed items and the review image paths. Do
    not run a third attempt.

## Step 4: Mama's voice clip (video, 10 credits per attempt, max 2 attempts)

1. Click the settings chip. Set:
   - **Video** tab
   - **Ingredients**
   - **9:16**
   - model **Veo 3.1 - Lite**
   - output **x1**
   
   The cost line must read **"10 credits"**. Press Escape. If the prompt bar still shows Start/End
   slots or any attached image, remove them with their ✕. No images may be attached. If you can't
   remove them, STOP.
2. Click the prompt text field and type this exactly:

   ```
   Vertical handheld phone video. A Filipina mother in her late fifties with short permed dark hair streaked with grey, wearing a plain house dress, stands alone in a small home kitchen in the morning. She holds her phone near her mouth with the screen facing her and records a voice message to her adult daughter, warm but pointed, in Taglish: "Anak, yung Meralco ha, bukas na yung due. Huwag mong kalimutan." She is the only person in the video and the only voice. Audio: her voice, clear and close to the phone, with a quiet kitchen behind it and no music. No on-screen text, subtitles, captions, logos or readable signs. Natural phone-camera grain, no beauty filter.
   ```

3. Confirm "x1" and "10 credits" in the settings chip, then click send. Wait and download exactly
   as in Steps 3.6 and 3.7.
4. Move it into the repo exactly as in Step 3.8, but name it
   `docs/launch-video/flow/hooks/takes/mama-voice-attempt$N.mp4`.
5. Run the checks:

   ```bash
   cd "c:/Users/shahe/personal-projects/typed"
   N=1
   V="docs/launch-video/flow/hooks/takes/mama-voice-attempt$N.mp4"
   ffmpeg -hide_banner -loglevel error -y -i "$V" -vf "fps=2,scale=180:-1,tile=8x2" -frames:v 1 "build/launch_video/review/mama-voice-attempt$N-grid.jpg"
   /c/Users/shahe/ml/listen-venv/Scripts/python.exe tool/launch_video/listen.py mama "$V"
   ```

   Read the grid image with the Read tool. **Pass only if every item is true:**
   - a. Grid: exactly one person in every frame, and she is not wearing a mustard-yellow t-shirt
     (so she isn't the protagonist).
   - b. Grid: no text, subtitles or captions in any frame.
   - c. The listener's last line is exactly **`PASS`**. That means it heard "Meralco" and "bukas",
     at least 2 s of speech, and a calm adult woman's pitch (140 to 260 Hz). Any `FAIL:` line
     fails this item; copy its reasons, the `"auto"` transcript and `"median_pitch_hz"` into your
     notes.
6. Pass: go to Step 5.
   Fail, attempt 1: repeat Steps 4.1 to 4.5 with N=2, unchanged.
   Fail, attempt 2: STOP and report.

## Step 5: hand-off (no more generation)

1. Copy the passing files to their hand-off names. Use the passing attempt numbers:

   ```bash
   cd "c:/Users/shahe/personal-projects/typed"
   cp docs/launch-video/flow/hooks/takes/hook-v3-attemptN.mp4 docs/launch-video/flow/hooks/B3-hook.mp4
   cp docs/launch-video/flow/hooks/takes/mama-voice-attemptN.mp4 docs/launch-video/flow/hooks/B3-mama-voice.mp4
   ```

2. Do **not** run `compose.mjs`, `mix.py`, or any other script. Don't edit any code or document.
   Don't commit.
3. Close the tab you opened (`tabs_close_mcp`).
4. Report to the user, and nothing more:
   - Each attempt (hook and Mama): file path, credits spent, and every check letter with pass or
     fail.
   - For each attempt, the listener's last line, plus the transcript (hook: `"transcript"`;
     Mama: the `"auto"` transcript and `"median_pitch_hz"`).
   - Total credits spent.
   - The review image paths, so the user can look.

## After this runbook (not part of it)

The edit integration happens in a separate session:
- the hook goes in as B's opening
- Mama's audio goes under the listening part, ending before her eyes widen
- the cut leads from the phone at her mouth into the app
