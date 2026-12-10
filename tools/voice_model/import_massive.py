"""Reminders from Amazon's MASSIVE dataset (CC BY 4.0) as training memos.

MASSIVE has the same 16.5k assistant requests in English and in Tagalog,
with the event, date and time marked. "remind me to [event_name : pick up
the laundry] next [date : monday]" becomes a to-do with the task "Pick up
the laundry" and when "next monday". Only reminder-like calendar requests
with an event are used; rows that fail the written-memo checks are dropped.

    python import_massive.py --src ~/ml/datasets/massive/1.1/data \
        --out data/massive_train.jsonl --test-out data/massive_test.jsonl

MASSIVE: FitzGerald et al. 2022, https://github.com/alexa/massive
(CC BY 4.0). Its "train" partition is used for training, "test" only for
scoring.
"""

from __future__ import annotations

import argparse
import json
import re
from pathlib import Path

from teacher_gen import valid

SLOT = re.compile(r"\[(\w+) : ([^\]]+)\]")
WHEN_SLOTS = {"date", "time", "timeofday"}

# Requests that ask about the calendar rather than add to it.
QUESTION = re.compile(
    r"^(?:find|check|what|when|show|is|do|does|can you find|look|tell me|"
    r"hanap|ano|kailan|ipakita|tingnan|sabihin|may\b|mayroon ba)", re.I)
WAKE = re.compile(r"\b(?:hey\s+)?(?:olly|alexa|google|siri)\b[,]?\s*", re.I)
RECURRING = {"general_frequency"}
JUNK = re.compile(r"\b(?:every|each|tuwing|repeat\w*|this event|"
                  r"minutes? before|minuto bago|bago ang)\b", re.I)
GLUE = re.compile(r"(?:(?:with|and|at|in|to|for|my|the|a|kasama|sina|si|"
                  r"kay|kina|ni|sa|ng|at|aking|ang|ko|mo)\s*)*", re.I)

_NUM = {"one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6,
        "seven": 7, "eight": 8, "nine": 9, "ten": 10, "eleven": 11,
        "twelve": 12}


def speechify(s: str) -> str:
    """How a phone recogniser writes it: "two p. m." -> "2 pm"."""
    s = re.sub(r"\bp\.\s*m\.", "pm", s)
    s = re.sub(r"\ba\.\s*m\.", "am", s)
    # Tagalog abbreviations in MASSIVE: n. u. / n. t. / n. h. / n. g.
    s = re.sub(r"\bn\.\s*u\.", "ng umaga", s)
    s = re.sub(r"\bn\.\s*t\.", "ng tanghali", s)
    s = re.sub(r"\bn\.\s*h\.", "ng hapon", s)
    s = re.sub(r"\bn\.\s*g\.", "ng gabi", s)
    s = re.sub(r"\b(" + "|".join(_NUM) + r")(?=\s+(?:pm|am|o'clock)\b)",
               lambda m: str(_NUM[m.group(1)]), s)
    return re.sub(r"\s{2,}", " ", s).strip()


def convert(row: dict) -> dict | None:
    if row["intent"] not in ("calendar_set", "alarm_set"):
        return None
    annot = WAKE.sub("", row["annot_utt"]).strip()
    slots = [(m.group(1), m.group(2), m.start(), m.end())
             for m in SLOT.finditer(annot)]
    names = {k for k, *_ in slots}
    if "event_name" not in names or names & RECURRING:
        return None
    plain = SLOT.sub(lambda m: m.group(2), annot)
    if QUESTION.match(plain):
        return None

    # Rebuild the transcript, remembering where each slot lands.
    out, spans, pos = "", {}, 0
    for k, v, a, b in slots:
        out += annot[pos:a]
        spans.setdefault(k, []).append((len(out), len(out) + len(v)))
        out += v
        pos = b
    out += annot[pos:]

    if JUNK.search(out):
        return None
    people = [v for k, v, *_ in slots if k == "person"]
    # The task is the event plus who and where, when they follow it
    # closely: "meeting with mona", "pulong sa aking guro".
    ea, eb = spans["event_name"][0]
    ctx = sorted(s for k in ("person", "relation", "place_name")
                 for s in spans.get(k, []))
    for a2, b2 in ctx:
        gap = out[eb:a2]
        if a2 >= eb and len(gap.split()) <= 3 and GLUE.fullmatch(gap.strip()):
            eb = b2
    event = out[ea:eb]
    if len(event.split()) < 2:
        return None  # "Meeting", "Pangalan": no context to learn from
    when = ""
    w = sorted(s for k in WHEN_SLOTS for s in spans.get(k, []))
    if w and not (w[0][0] < spans["event_name"][0][1]
                  and w[-1][1] > spans["event_name"][0][0]):
        a, b = w[0][0], w[-1][1]
        # One phrase only: what lies between the parts is short glue.
        if len(out[a:b].split()) <= 7:
            pre = re.search(
                r"(?:\b(?:on|at|by|this|next|before|sa susunod na|sa|ng|"
                r"noong|nang|bago ang|bago)\s+)+$", out[:a])
            if pre:
                a = pre.start()
            when = out[a:b]
    transcript = speechify(out)
    when = speechify(when)
    if when and when not in transcript:
        return None

    text = speechify(event)
    for p in people:
        text = re.sub(rf"\b{re.escape(p)}\b", p.title(), text)
    text = text[:1].upper() + text[1:]
    title = " ".join(text.split()[:5])
    return {"transcript": transcript,
            "label": {"kind": "todo", "title": title,
                      "tasks": [{"text": text, "when": when}], "note": ""}}


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--src", required=True)
    ap.add_argument("--locales", default="en-US,tl-PH")
    ap.add_argument("--out", required=True)
    ap.add_argument("--test-out", required=True)
    a = ap.parse_args()

    kept = {"train": [], "test": []}
    seen: set[str] = set()
    for loc in a.locales.split(","):
        for line in open(Path(a.src).expanduser() / f"{loc}.jsonl",
                         encoding="utf-8"):
            row = json.loads(line)
            part = "test" if row["partition"] == "test" else "train"
            ex = convert(row)
            if not ex or ex["transcript"] in seen:
                continue
            if not valid({"transcript": ex["transcript"],
                          "output": ex["label"]}):
                continue
            seen.add(ex["transcript"])
            ex["source"] = f"massive/{loc}"
            kept[part].append(ex)
    for part, path in (("train", a.out), ("test", a.test_out)):
        with open(path, "w", encoding="utf-8") as f:
            for ex in kept[part]:
                f.write(json.dumps(ex, ensure_ascii=False) + "\n")
        print(part, len(kept[part]), "->", path)
