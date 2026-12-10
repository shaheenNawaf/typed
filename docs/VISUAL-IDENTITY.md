# Typed visual identity (locked)

Locked on 2026-12-10. This is the look every screen follows. The reference is the
combined Home prototype in [`home-redesign/final/index.html`](home-redesign/final/index.html)
(open it in a browser; the top phone is the locked Home). When a screen and this
document disagree, the screen changes.

Brand marks, the wordmark and palettes stay as in [`BRANDING.md`](../BRANDING.md).
This document covers everything inside the app.

---

## 1. Principles

1. **One scale, no in-between values.** Every size, radius and spring comes from the
   tokens below. A value that isn't in a token table is a bug.
2. **The screen tidies itself.** Nothing should need a tap just to stay readable:
   finished things leave on their own after a beat, and folding is never required.
3. **Frequent actions are quick and quiet; rare moments get the delight.** A tick is a
   pop and a drawn check. Only finishing the whole day gets a celebration.
4. **Every touch answers with motion.** No jump cuts: things enter, move and leave on
   springs, and anything a finger moves can be grabbed again mid-flight.
5. **Say it once.** A time, a date or an amount appears once per row, in its slot,
   never repeated in the title.

## 2. Type

DM Sans for everything (users can pick another font in settings; the scale stays).
The ₱ glyph comes from Roboto via `fontFamilyFallback` (`main.dart`), because DM Sans
has none.

| Token | Size / weight | Use |
|---|---|---|
| `AppType.t28` | 28 / 700, −0.5 tracking | The page title: "Thursday", "Notes", "Tasks", "Finance". One per screen. |
| `AppType.t22` | 22 / 600, −0.3 | The Up next title, sheet titles, big amounts |
| `AppType.t15` | 15 / 500 (600 for amounts) | Row titles, the money line |
| `AppType.t13_5` | 13.5 / 400 | Supporting lines: "Free until 2:00 PM", done lines, buttons |
| `AppType.t12` | 12 / 400, tabular figures | Times, dates, meta above a title |
| `AppType.t11` | 11 / 600, +0.08em, caps | Section labels: ANYTIME, AFTERNOON, RECENT |
| `AppType.t10` | 10 | Badges only |

Weights: 700 only for the page title, 600 for amounts and labels, 500 for task titles,
400 for everything else.

## 3. Shape and space

| Token | Value | Use |
|---|---|---|
| `AppRadius.panel` | 14 | Cards, sheets, the Up next card, the money line |
| `AppRadius.card` | 10 | Rows, buttons, inputs |
| `AppRadius.chip` | 6 | Count chips, tags, the "now" time pill |
| Full | — | Capsules, check circles, the + button, the dock |

Spacing follows `AppSpacing` (4, 6, 8, 12, 16, 20, 24, 32). The screen gutter is 18 on
phones.

## 4. Colour roles (Cream dark shown)

| Role | Value | Use |
|---|---|---|
| bg (Home) | `#181B1E` | Page |
| card | `#232629` | Cards, Up next, money line |
| fg / muted | `#E8EAEC` / `#8A929A` | Text |
| accent | `#7C7CE8` | The + button, ticks, capsules, countdowns, "now" |
| income | `#3CA06B` | Money in, spending dots, pace ring |
| warning | `#E8B451` | Overdue, Tomorrow |
| expense | `#E0634F` | Over budget only; never a fill for ordinary spending |

Done state = accent fill (not ink). One accent per screen does the talking.

## 5. Motion

Springs are Material 3 Expressive tokens: a damping ratio and a stiffness, not a
duration. Flutter: `SpringDescription.withDampingRatio(mass: 1, stiffness: k, ratio: z)`
with `SpringSimulation`.

| Token | Ratio / stiffness | Use |
|---|---|---|
| fast spatial | 0.6 / 800 | Presses, ticks, swipe release, chevrons, the + menu |
| default spatial | 0.8 / 380 | Rows making room, the voice sheet growing out of + |
| slow spatial | 0.8 / 200 | Rings and progress filling |
| standard fast spatial | 0.9 / 1400 | Heights collapsing, sheets closing (no visible bounce) |
| effects | ease-out `Cubic(0.23, 1, 0.32, 1)`, 150 to 230 ms | Colour, opacity, the strike line. Never bounces. |

Rules: presses squeeze to 0.92 to 0.98 in 90 ms and spring back; nothing scales from 0
(start at 0.9 or more); exits are quicker than entrances; Home's entrance is 8 px and
300 ms with a 40 ms stagger. Reduce motion makes everything snap
(`AppMotion.duration`).

## 6. Patterns

**Task row.** Capsule on the spine (icon, height by duration), meta line above the
title (`2:00 – 2:30 PM` in t12), title in t15 / 500, check circle on the right.
Overdue meta is warning-coloured: "Due yesterday · Errands".

**Tick.** The circle squeezes to 0.82 and pops back (fast spatial), fills accent, the
check draws (220 ms), a strike draws left to right (250 ms), the capsule turns accent,
`HapticFeedback.lightImpact`. The section's count updates at once with a small bounce.
The task stays 1.2 s, then its height collapses and it joins the section's done line.

**Done line.** "✓ 2 done · Buy eggs, Call the dentist" at the end of its section, in
t13.5. Tap to look back; never needed.

**Swipe.** Right = Done (accent), left = Tomorrow (warning), with Undo in a snackbar.
Armed at 80 px or by a flick over 600 px/s; follows the finger 1:1, resists past 140 px;
releases with the finger's speed on fast spatial; `HapticFeedback.selectionClick` when
armed. Lists that aren't tasks keep their own meanings (notes: right archive, left
delete), but the same feel.

**Up next card.** The next timed task, on a card: countdown in accent ("in 3 h 40 min"),
time range, title in t22 / 600, Done (accent) and Tomorrow (outline). Finishing it glows
the next task in. The countdown appears only here.

**Sections.** ANYTIME, MORNING, AFTERNOON, EVENING labels in t11 with an icon and a count
chip. They never need a tap: no chevrons, no folding.

**Now line.** An accent pill "10:20" on the spine with "Free until 2:00 PM" (t13.5) and
a hairline. Money spent by voice sits under it as a green dot.

**Money line.** A mini pace ring, "₱1,068 a day" (t15 / 600; the digits roll when the
value changes), "5 days to payday · ₱5,340 left" in t12. Whole pesos on glance surfaces;
centavos only in ledgers and the editor, drawn small.

**The + button.** Tap: it shrinks to 56 and turns into ×; Speak (primary, largest), Task,
Expense and Note spring out of its corner as labelled pills, 25 ms apart. Hold: a ring
fills around it for 0.38 s, then the voice sheet grows out of the button.

**Voice sheet.** Words fade up out of a blur; parsed words light up (accent for tasks,
green for money); each result pops in as a card; ✓ lights up when there's something to
add. Confirming drops the cards, shrinks the sheet back into +, and lands the new rows
with a glow while the others make room.

## 7. Home, top to bottom (locked)

1. Top bar: `t.` and a Search pill.
2. "Thursday" (t28) with "DECEMBER" (t11 caps) on the right, and a ••• that folds the week.
3. The week strip (weekday t11, dates t15 / 600, dots for what's on each day).
4. The money line.
5. The now line, then spending.
6. UP NEXT card.
7. ANYTIME, MORNING, AFTERNOON, EVENING, each with its done line.
8. RECENT (3 latest notes, lists and voice memos).
9. The dock and the + button.
