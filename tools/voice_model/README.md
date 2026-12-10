# Voice-memo shaper model

A small model fine-tuned for one job: turn a voice-memo transcript into the
JSON the app's review sheet wants. It runs on the phone with llama.cpp
(`android/app/src/main/cpp`) as an optional download ("Smarter voice memos");
the rules shaper in `lib/voice/voice_shaper.dart` stays the instant default
and the fallback.

```
{"kind": "todo"|"note", "title": str,
 "tasks": [{"text": str, "when": str}], "note": str}
```

`when` is the date phrase exactly as spoken; `lib/voice/when_parser.dart`
turns it into a real date, so the model never does calendar maths.

## What counts as a task

`written/SPEC.md` is the labelling policy every example follows: tasks are
what the speaker will, needs to or should do; an action is inferred only
from a problem the speaker has no plan for; other people's promises are not
tasks; each item is its own task; tasks keep who, what and where. v1 was
trained on data that broke these (it learned to invent "Fix X" for any
problem and to skip "I should…" inside notes).

## Pipeline (v2)

1. **Template data**: `generate_data.py` builds memos from clean parts
   (known labels) and roughens them like speech-to-text output.
2. **Written data**: `written/*.jsonl`, hand-labelled memos by area (lists,
   work, problems, notes, messy speech, daily life in the Philippines).
   `check_written.py` rejects a row whose task words were not said, with
   filler, a duplicate task or a `when` not copied from the transcript.
   (`teacher_gen.py`, a local Qwen3-8B teacher, is kept for reference: its
   labels invented and dropped tasks too often to train on.)
3. **Assemble**: `build_data.py` mixes both, repeating the written memos and
   holding a slice back for validation.
4. **Train**: `train.py`, a full fine-tune with loss on the answer only.
5. **Evaluate**: `eval.py` on two sets, both kept out of training (near
   duplicates are removed from `written/`):
   - `eval_memos.jsonl`, 40 memos used while tuning;
   - `eval_holdout.jsonl`, 40 memos written before v2 tuning; its errors
     were looked at after v2, so it is no longer blind;
   - `eval_holdout2.jsonl`, 40 memos written before the v2.1 data round
     and never used for a decision: the honest number.
   Scores: kind, task precision/recall/F1, `when`, and `filler` (share of
   answers with "hey", "um", "like need"…). `rules_baseline_test.dart`
   exports the rules' answers and the app's (model answers through the
   checks in `llm_shaper.dart`), so all three are scored the same way.
6. **Export**: `export.sh` converts to GGUF and quantises, with the same
   llama.cpp version the app builds (`b11716`).

```
python generate_data.py --n 4000 --out data/template.jsonl --seed 2
python build_data.py --template data/template.jsonl --repeat 3     --train data/train_v2.jsonl --val data/val_v2.jsonl
python train.py --base Qwen/Qwen3-0.6B --train data/train_v2.jsonl     --val data/val_v2.jsonl --out out/qwen3-0.6b-v2
./export.sh out/qwen3-0.6b-v2 out/gguf/voice-shaper-v2
llama-server -m out/gguf/voice-shaper-v2-Q5_K_M.gguf --port 8091
python eval.py --server http://127.0.0.1:8091 --save data/model_preds.jsonl
```

## v3 data (in progress)

v3 mixes built and real data for wider coverage, aimed at understanding
context (what is a task, whose task it is, note or to-do) and at Taglish:

| Source | Rows | What it adds |
|---|---|---|
| `generate_data.py` | 4,000 | English memos from parts (as v2) |
| `generate_taglish.py` | 1,500 | Taglish memos from parts; labels keep the speaker's words; Tagalog dates ("bukas ng umaga", "sa Biyernes") |
| `import_massive.py` | 612 | Real reminder phrasings in English and Tagalog from Amazon's MASSIVE, converted with its event/date/time marks |
| `written/*.jsonl` | 1,519 | Hand-labelled memos, incl. `context.jsonl` (restated tasks, plans with conditions, hedges, other people's jobs) and `taglish.jsonl` |

```
python generate_taglish.py --n 1500 --out data/taglish_template.jsonl
python import_massive.py --src ~/ml/datasets/massive/1.1/data \
    --out data/massive_train.jsonl --test-out data/massive_test.jsonl
python build_data.py --template data/template.jsonl \
    data/taglish_template.jsonl data/massive_train.jsonl --repeat 3 \
    --train data/train_v3b.jsonl --val data/val_v3b.jsonl
```

v3c adds `written/taglish2.jsonl` (167 memos aimed at v3b's Taglish
mistakes) to the same mix; training took 70 minutes on 10,867 rows.
Raw model scores (kind / task F1 / when):

| | eval_memos | eval_taglish | eval_massive |
|---|---|---|---|
| v2 | 0.975 / 0.877 / 0.895 | 0.775 / 0.347 / 0.222 | 0.966 / 0.534 / 0.81 |
| v3b | 0.975 / 0.88 / 0.882 | 0.925 / 0.698 / 0.941 | 1.0 / 0.885 / 0.89 |
| v3c | 0.975 / 0.889 / 0.895 | 0.90 / 0.822 / 0.944 | 1.0 / 0.898 / 0.893 |

The Taglish set and the Taglish training memos share an author, so its
score is likely optimistic.

New test sets, never trained on: `eval_taglish.jsonl` (40 Taglish memos
written by hand, in a different style from the generator) and
`eval_massive.jsonl` (MASSIVE's own test partition, converted). The real
test is still memos from the app's voice memo log.

Public data considered and not used: SLURP (MASSIVE's English source),
Taglish social-media posts (replies and rants, not memos), meeting-to-action
sets (multi-speaker meetings), and anything licensed non-commercial.

MASSIVE: Jack FitzGerald et al., "MASSIVE: A 1M-Example Multilingual
Natural Language Understanding Dataset with 51 Typologically-Diverse
Languages", 2022. https://github.com/alexa/massive, CC BY 4.0.

## Results

App output (model plus the checks in `llm_shaper.dart`) on
`eval_holdout2.jsonl`:

| | kind | task F1 | when |
|---|---|---|---|
| rules only | 0.65 | 0.75 | 0.91 |
| v1 (raw model) | 0.83 | 0.71 | 0.88 |
| v2 (`voice-model-v2`, trained as "v2.1") | 0.95 | 0.91 | 0.89 |

On the 40 development memos v2 scores kind 0.98, task F1 0.88, when 0.90.
With ~50 tasks per set, one task is about two points.

The prompt (`common.py`) and the GBNF grammar (`lib/voice/llm_shaper.dart`)
must match what the model was trained on.
