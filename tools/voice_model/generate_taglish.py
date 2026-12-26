"""Synthetic Taglish voice memos, built from parts so the label is known.

The English generator (generate_data.py) has no Tagalog. Filipino speakers
mix freely ("need ko bayaran yung Meralco bukas, tapos i-text si Mama"), so
this builds memos the same way: clean task parts with a known label, joined
and roughened like a phone's recogniser output. Labels keep the speaker's
own words and language (written/SPEC.md); `when` is the Tagalog or English
phrase exactly as said, from phrases `lib/voice/when_parser.dart` reads.
Every example must pass the written-memo checks (teacher_gen.valid).

    python generate_taglish.py --n 1500 --out data/taglish_template.jsonl
"""

from __future__ import annotations

import argparse
import json
import random

from teacher_gen import valid

PEOPLE = ["Mama", "Papa", "Ate Joy", "Kuya Ben", "Tita Nena", "Lola",
          "Bea", "Paolo", "Jomar", "Cha", "Sir Dante", "Ma'am Cruz",
          "Migs", "Trisha", "Carlo", "Bunso", "Tito Ramon", "Kat"]
ITEMS = ["bigas", "itlog", "gatas", "kape", "asukal", "sardinas", "noodles",
         "toyo", "suka", "bawang", "sibuyas", "sabon panlaba", "shampoo",
         "toothpaste", "tissue", "pandesal", "dog food", "diapers ni Bunso",
         "yelo", "softdrinks", "load", "baterya", "alcohol", "vitamins"]
BILLS = ["Meralco", "tubig", "internet", "PLDT", "credit card", "renta",
         "tuition", "Netflix", "Globe postpaid", "dorm fee", "Pag-IBIG",
         "SSS", "PhilHealth"]
THINGS = ["package sa LBC", "laundry sa laundromat", "salamin sa optical",
          "ID sa school", "cake sa Red Ribbon", "gamot sa Mercury",
          "padala sa Palawan", "sapatos sa repair", "printed na thesis"]
DOCS = ["report", "timesheet", "slides", "requirements", "thesis chapter",
        "liquidation", "reimbursement", "proposal", "DTR", "lesson plan"]
CHORES = [("maglaba", "Maglaba"), ("maglinis ng CR", "Maglinis ng CR"),
          ("maglinis ng kwarto", "Maglinis ng kwarto"),
          ("magluto ng adobo", "Magluto ng adobo"),
          ("magluto ng sinigang", "Magluto ng sinigang"),
          ("mamalengke", "Mamalengke"), ("magdilig ng halaman",
                                          "Magdilig ng halaman"),
          ("plantsahin yung uniform", "Plantsahin yung uniform"),
          ("ilabas yung basura", "Ilabas yung basura")]
TOPICS = ["reunion", "outing", "birthday ni Lola", "project", "meeting",
          "reservation", "Christmas party", "binyag", "despedida"]
WHEN = ["bukas", "mamaya", "mamayang gabi", "ngayon", "sa makalawa",
        "sa Lunes", "sa Martes", "sa Miyerkules", "sa Huwebes",
        "sa Biyernes", "sa Sabado", "sa Linggo", "ngayong Sabado",
        "sa susunod na linggo", "bukas ng umaga", "bukas ng hapon",
        "bukas alas tres", "bukas alas diyes", "sa Sabado ng umaga",
        "alas singko", "bukas ng tanghali", "tomorrow", "this weekend",
        "by Friday", "next week", "tonight", "after work", "sa Biyernes ng gabi"]
FILLERS = ["ano", "uhm", "ay", "eh", "parang", "so ayun", "ay oo nga pala",
           "teka", "okay so", "hmm"]
CUES = ["kailangan ko {}", "need ko {}", "dapat {}", "wag kalimutan {}",
        "remind me {}", "{}", "{}", "{} pala", "{} ha"]


def pick(xs):
    return random.choice(xs)


def task():
    """(spoken clause, label text) for one task."""
    kind = random.random()
    if kind < 0.22:
        item = pick(ITEMS)
        return pick([(f"bumili ng {item}", f"Bumili ng {item}"),
                     (f"bili ng {item}", f"Bili ng {item}"),
                     (f"buy {item}", f"Buy {item}")])
    if kind < 0.38:
        bill = pick(BILLS)
        return pick([(f"bayaran yung {bill}", f"Bayaran yung {bill}"),
                     (f"magbayad ng {bill}", f"Magbayad ng {bill}"),
                     (f"i-pay yung {bill}", f"I-pay yung {bill}"),
                     (f"pay the {bill}", f"Pay the {bill}")])
    if kind < 0.54:
        p, topic = pick(PEOPLE), pick(TOPICS)
        return pick([(f"tawagan si {p}", f"Tawagan si {p}"),
                     (f"i-text si {p} about sa {topic}",
                      f"I-text si {p} about sa {topic}"),
                     (f"i-message si {p} tungkol sa {topic}",
                      f"I-message si {p} tungkol sa {topic}"),
                     (f"call {p} about the {topic}",
                      f"Call {p} about the {topic}")])
    if kind < 0.66:
        t = pick(THINGS)
        return pick([(f"kunin yung {t}", f"Kunin yung {t}"),
                     (f"i-pick up yung {t}", f"I-pick up yung {t}")])
    if kind < 0.82:
        return pick(CHORES)
    d, p = pick(DOCS), pick(PEOPLE)
    return pick([(f"i-submit yung {d}", f"I-submit yung {d}"),
                 (f"tapusin yung {d}", f"Tapusin yung {d}"),
                 (f"i-email kay {p} yung {d}", f"I-email kay {p} yung {d}"),
                 (f"finish the {d}", f"Finish the {d}")])


def roughen(parts: list[str]) -> str:
    out = []
    for i, part in enumerate(parts):
        if random.random() < 0.2:
            part = f"{pick(FILLERS)} {part}"
        if i and random.random() < 0.6:
            part = f"{pick(['tapos', 'tsaka', 'and', 'also', 'saka'])} {part}"
        out.append(part)
    text = pick([", ", " ", ". "]).join(out)
    if random.random() < 0.45:
        text = text.lower().replace(".", "").replace(",", "")
    else:
        text = text[:1].upper() + text[1:]
        if not text.endswith((".", "?", "!")):
            text += "."
    return text


def memo_tasks() -> dict:
    n = random.choices([1, 2, 3, 4], [0.35, 0.35, 0.2, 0.1])[0]
    spoken, tasks, seen = [], [], set()
    lead = random.random() < 0.15
    lead_when = pick(["bukas", "mamaya", "ngayon", "this weekend",
                      "sa Sabado"]) if lead else ""
    while len(tasks) < n:
        say, text = task()
        if text in seen:
            continue
        seen.add(text)
        when = "" if lead else (pick(WHEN) if random.random() < 0.45 else "")
        clause = say if not when else f"{say} {when}"
        if not tasks and not lead:
            clause = pick(CUES).format(clause)
        spoken.append(clause)
        tasks.append({"text": text, "when": when or lead_when})
    note = ""
    if random.random() < 0.25:
        p = pick(PEOPLE)
        other = pick([f"si {p} na bahala sa {pick(TOPICS)}",
                      f"sabi ni {p} siya na bibili ng {pick(ITEMS)}",
                      f"si {p} daw mag-aasikaso ng {pick(TOPICS)}"])
        spoken.insert(random.randrange(len(spoken) + 1), other)
        note = other[:1].upper() + other[1:] + "."
    transcript = roughen(spoken)
    if lead:
        transcript = f"{pick(['para ', 'for ', ''])}{lead_when}: {transcript}"
        title = lead_when[:1].upper() + lead_when[1:]
    else:
        title = tasks[0]["text"] if n == 1 else pick(
            ["Mga gagawin", "To do", "Errands", "Lakad", "Bayarin",
             "Reminders"])
        title = " ".join(title.split()[:5])
    return {"transcript": transcript,
            "label": {"kind": "todo", "title": title, "tasks": tasks,
                      "note": note}}


REFLECTIONS = [
    ("pagod na pagod ako today, ang daming ginawa sa office",
     "Pagod na pagod ako today, ang daming ginawa sa office.", "Pagod today"),
    ("grabe yung traffic sa C5 kanina, almost two hours",
     "Grabe yung traffic sa C5 kanina, almost two hours.", "Traffic sa C5"),
    ("ang saya ng dinner with the barkada, namiss ko sila",
     "Ang saya ng dinner with the barkada, namiss ko sila.",
     "Dinner with the barkada"),
    ("hindi ako makatulog, ang dami kong iniisip about sa work",
     "Hindi ako makatulog, ang dami kong iniisip about sa work.",
     "Hindi makatulog"),
    ("nanalo yung team ni Migs sa liga kanina, proud ako sa kanya",
     "Nanalo yung team ni Migs sa liga kanina, proud ako sa kanya.",
     "Liga ni Migs"),
    ("ang sarap nung bagong kainan sa Maginhawa, babalikan ko yun",
     "Ang sarap nung bagong kainan sa Maginhawa, babalikan ko yun.",
     "Kainan sa Maginhawa"),
    ("nag-away kami ni Kat kanina pero okay na kami ngayon",
     "Nag-away kami ni Kat kanina pero okay na kami ngayon.", "Kami ni Kat"),
    ("first day ko sa bagong work, mababait naman sila",
     "First day ko sa bagong work, mababait naman sila.", "First day sa work"),
]
HEDGES = [
    ("parang gusto ko mag-enroll sa driving school someday",
     "Gusto ko mag-enroll sa driving school someday."),
    ("baka mag-ipon ako para sa Japan trip next year",
     "Baka mag-ipon ako para sa Japan trip next year."),
    ("siguro dapat mas maaga na ako matulog",
     "Siguro dapat mas maaga na ako matulog."),
    ("pwede rin siguro mag-business ng milk tea",
     "Pwede rin siguro mag-business ng milk tea."),
    ("iniisip ko kung lilipat ako ng condo malapit sa office",
     "Iniisip ko kung lilipat ako ng condo malapit sa office."),
    ("dapat talaga mag-exercise ako regularly",
     "Dapat talaga mag-exercise ako regularly."),
]


def memo_note() -> dict:
    say, clean, title = pick(REFLECTIONS)
    spoken, note, tasks = [say], [clean], []
    if random.random() < 0.5:
        h_say, h_clean = pick(HEDGES)
        spoken.append(h_say)
        note.append(h_clean)
    if random.random() < 0.4:
        t_say, t_text = task()
        when = pick(WHEN) if random.random() < 0.5 else ""
        spoken.append(pick(CUES).format(f"{t_say} {when}".strip()))
        tasks.append({"text": t_text, "when": when})
    return {"transcript": roughen(spoken),
            "label": {"kind": "note", "title": title, "tasks": tasks,
                      "note": " ".join(note)}}


def example() -> dict | None:
    ex = memo_tasks() if random.random() < 0.7 else memo_note()
    if not valid({"transcript": ex["transcript"], "output": ex["label"]}):
        return None
    return {"transcript": ex["transcript"],
            "output": json.dumps(ex["label"], ensure_ascii=False)}


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--n", type=int, default=1500)
    ap.add_argument("--out", required=True)
    ap.add_argument("--seed", type=int, default=3)
    a = ap.parse_args()
    random.seed(a.seed)
    kept = tried = 0
    seen: set[str] = set()
    with open(a.out, "w", encoding="utf-8") as f:
        while kept < a.n and tried < a.n * 5:
            tried += 1
            ex = example()
            if ex and ex["transcript"] not in seen:
                seen.add(ex["transcript"])
                f.write(json.dumps(ex, ensure_ascii=False) + "\n")
                kept += 1
    print(f"kept {kept} of {tried}")
