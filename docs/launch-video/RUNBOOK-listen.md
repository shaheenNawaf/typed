# Runbook: install the music listeners and judge the tracks

Goal: run two local models on the GPU (RTX 4060 Ti, 16 GB) that listen to the music beds and judge how well each one fits each reel format. Nothing in the repo's app code changes. Do not commit.

- **MOSS-Music-8B-Instruct** (OpenMOSS, Apache 2.0) answers questions about a clip in words.
- **MuQ-MuLan-large** (OpenMuQ) gives similarity numbers between audio and text, and between two audio clips.

Work only in the paths named here. Rules:
- If a step fails twice with the same error, STOP and report the command, the full error and what you tried. Do not switch to other models or other approaches than the fallbacks written here.
- Use `uv` (already on PATH) for every Python environment. Never touch the system Python 3.14, `C:/Users/shahe/ml/listen-venv` or `C:/Users/shahe/ml/clap-venv`.

## 1. Environment

```sh
cd C:/Users/shahe/ml
git clone https://github.com/OpenMOSS/MOSS-Music.git moss-music
cd moss-music
uv venv --python 3.12 .venv
uv pip install --python .venv/Scripts/python.exe --index-strategy unsafe-best-match \
  --extra-index-url https://download.pytorch.org/whl/cu128 -e ".[torch-runtime]"
uv pip install --python .venv/Scripts/python.exe bitsandbytes muq "huggingface_hub[cli]" librosa
```

Do not install flash-attn.

Check: `.venv/Scripts/python.exe -c "import torch;print(torch.__version__, torch.cuda.is_available(), torch.cuda.get_device_name(0))"` must print `2.9.1+cu128 True NVIDIA GeForce RTX 4060 Ti`.

- If `muq` fails to install, carry on without it and say so in the report. Section 4 is then skipped.

## 2. Model download

```sh
C:/Users/shahe/ml/moss-music/.venv/Scripts/hf.exe download OpenMOSS-Team/MOSS-Music-8B-Instruct \
  --local-dir C:/Users/shahe/ml/models/moss-music-8b-instruct
```

This is about 18 GB. Run it in the background and wait for it to finish. MuQ-MuLan downloads itself on first use, about 2.5 GB.

## 3. MOSS-Music runner: `tool/launch_video/listen_moss.py`

Read `C:/Users/shahe/ml/moss-music/infer.py` and copy its model-loading, prompt-building and generate code. Do not invent the API.

**Loading.** In bf16 the model is about 18.2 GB, which does not fit 16 GB.

- **Try A first.** Load the language model in 8-bit with bitsandbytes (`BitsAndBytesConfig(load_in_8bit=True, llm_int8_skip_modules=[...])`). Put the audio encoder, the audio adapter / deepstack mergers and `lm_head` in the skip list, so they stay bf16. Find their real module names by printing `model.named_children()` once.
- **Fallback B.** Use only if A errors, or if A's answer to the sanity prompt below is gibberish: bf16 with `device_map="auto"` and `max_memory={0: "14GiB", "cpu": "48GiB"}`.
- Record which one you used, plus peak GPU memory from `torch.cuda.max_memory_allocated()`.

**Interface:**

```
.venv/Scripts/python.exe tool/launch_video/listen_moss.py <jobs.json> <out.json>
```

- `jobs.json` is a list of `{ "id", "wav", "start", "dur", "prompt" }`.
- For each job, cut `wav` from `start` for `dur` seconds with ffmpeg to a temp WAV (mono, the sample rate infer.py expects), run the prompt, and store `{id, answer}`.
- Load the model once for all jobs.
- Greedy decoding (`do_sample=False`), `max_new_tokens=400`.
- Print each answer as it finishes.

**Sanity prompt.** Before any other jobs, run "Describe this music: genre, instruments, tempo and mood." on `docs/launch-video/audio/Checked Off.wav`, start 9, dur 30. The answer must be a coherent English music description. If it is not, try fallback B. If B is also incoherent, STOP and report.

## 4. MuQ-MuLan runner: `tool/launch_video/listen_mulan.py`

Use the `muq` package's `MuQMuLan.from_pretrained("OpenMuQ/MuQ-MuLan-large")` on the GPU, as its model card shows: 24 kHz mono audio, `mulan(wavs=...)` and `mulan(texts=...)`, then `mulan.calc_similarity`.

- **Inputs:** the 11 clips and the 7 texts from sections 5 and 6.
- **Outputs:**
  - an 11 × 7 table of audio-text similarity;
  - an 11 × 1 column of audio-audio cosine similarity to the Checked Off clip.
- Write both to JSON.

## 5. The clips (all in `docs/launch-video/audio/`, 30 s each)

| id | file | start (s) |
|---|---|---|
| old-checked-off | Checked Off.wav | 9 |
| old-easy-exhale | Easy Exhale.wav | 11 |
| old-sunny-ride-home | Sunny Ride Home.wav | 10 |
| old-sunset-on-edsa | Sunset on EDSA.wav | 7 |
| old-everythings-sorted | Everything's Sorted.wav | 31 |
| new-quiet-relief | Quiet Relief.wav | 10 |
| new-manila-sitcom-bounce | Manila Sitcom Bounce.wav | 4.5 |
| new-countdown-to-a-major | Countdown to A Major.wav | 2 |
| new-late-night-e-minor | Late Night E Minor.wav | 2 |
| new-sunny-manila-acoustic | Sunny Manila Acoustic.wav | 9.5 |
| new-checklist-complete | Checklist Complete.wav | 48 |

## 6. The ad descriptions (use these texts exactly)

- **BRAND:** Background music for a short ad for Typed, a friendly Filipino phone app for notes, tasks and money. Warm, modern, light and trustworthy.
- **A:** A faceless text-storytime ad. White text lines appear one by one over a blurred phone screen, telling a relatable money worry: it is day 11 after payday, 5,090 pesos are already spent, where did it go? Then the app calmly shows the answer. The music should start a little uneasy and turn reassuring.
- **B:** A light comedic chat skit. A friend texts "did you pay the electric bill yet?", the person panics, says a reminder into the app, and the next day the bill is paid. Playful, cheeky, everyday Manila life.
- **C:** A split-screen race. Typing three expenses into a spreadsheet against saying them into the app, with big running timers. Fast, tense and competitive, then a satisfying win.
- **D:** A long paper receipt prints line by line on a dark background, listing small daily expenses, then tears off, and the app shows where the money went. Moody and late-night, a little dramatic but calm.
- **E:** A punchy listicle, "3 things my budget app does that I didn't expect". A big number 1, 2, 3 rolls in, each with a headline and the live app screen. Upbeat, confident and rhythmic.
- **F:** Satisfying close-ups on a dark background. Tasks get ticked off one by one with a slow camera push-in. Calm, soft, clean and ASMR-like, leaving room for small tick sounds.

## 7. MOSS-Music jobs (78 in total)

For each of the 11 clips:

1. **describe:** "Describe this instrumental in detail: genre, main instruments, tempo feel, mood, energy, how bright or dark the mix sounds, and how it changes over the clip."
2. **fit-X**, one per ad X in A, B, C, D, E, F, BRAND (7 jobs): "Here is a short video ad: <ad text>. Score from 1 to 10 how well this music fits that ad as its background music, then give two sentences explaining why. Answer in the form: Score: N/10. Reason: ..."

Parse `Score: N/10` into a number. If the score can't be parsed, keep the raw answer and leave the number empty.

## 8. Report: `docs/launch-video/audio/listen-report.md` (plus the raw JSON next to it)

1. **Setup:** loading mode (A or B), peak GPU memory, seconds per job.
2. **Score tables:**
   - MOSS score table: 11 rows × 7 columns (A–F, BRAND).
   - MuLan audio-text table in the same layout, 3 decimals.
   - MuLan similarity to Checked Off: one column.
3. **For each ad A–F, the top 3 clips** by MOSS score, ties broken by MuLan. List both numbers.
4. **Descriptions:** each clip's description answer, in full.
5. **Every fit reason**, in full, under its clip.

Do not interpret the results beyond these tables. Then STOP and report back:
- the paths of the two new scripts, the report and the JSON;
- the loading mode and timing;
- anything that failed or was skipped.
