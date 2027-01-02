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
| `AppType.t15` | 15 / 500 (600 for amounts and labels) | Row titles, the money line, section labels: Anytime, Recent, December. Sentence case, never capitals (chosen 2027-01-01): `AppType.label` |
| `AppType.t13_5` | 13.5 / 400 | Supporting lines: "Free until 2:00 PM", done lines, buttons |
| `AppType.t12` | 12 / 400, tabular figures | Times, dates, meta above a title |
| `AppType.t11` | 11 | Small print inside charts and rows |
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

**Habit and goal colours.** Five, to tell them apart, in the order they are handed out
(`lib/habits/habit_hue.dart`). Buttons, pills and ticks stay accent.

| Colour | Dark, light end to deep | Light, light end to deep |
|---|---|---|
| violet | `#B79CFF` to `#6C5CF2` | `#9C86FF` to `#5B4BE0` |
| tomato | `#FF8F6E` to `#F4623E` | `#FF8A68` to `#E4532F` |
| sky | `#A9E4FF` to `#56B4F5` | `#74C6FA` to `#2E93DC` |
| lime | `#E2F7A4` to `#B4DC5A` | `#C2E45C` to `#8FBF22` |
| teal | `#6FC7B4` to `#2C8F7F` | `#4FB3A0` to `#1E7A6C` |

A block is always lit from the top, never one flat shade, and always has an icon or a name
beside it. Goal rings are one thin stroke (5 px on 44) running deep to bright, on a neutral
grey track in dark.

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
| jelly | 0.32 / 620 | The dot's body when it lands. Nothing else. |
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
When it was the last one, the whole section leaves with it (chosen 2026-12-31).

**A question from the app** (chosen 2027-01-01). A small card at the bottom centre that
slides up 0.5 s after the screen lands. The page darkens towards it but stays usable, and a
circled X ("Not now") always puts it off until tomorrow. It never competes with the day's main button.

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

**Sections.** Anytime, Morning, Afternoon, Evening labels (`AppType.label`) with a count chip and no
icon: the word says it. They never need a tap: no chevrons, no folding.

**Now line.** An accent pill "10:20" on the spine with "Free until 2:00 PM" (t13.5) and
a hairline. Money spent by voice sits under it as a green dot.

**The dot.** The full stop of `t.` comes alive in the introduction, and only there. It is
small, always the accent, with two eyes; it hops on an arc, squashes when it lands (jelly)
and looks where it is going. It never covers anything there is to read, never blocks a
tap, never comments on anyone's money, and any touch sends it straight to its last place.
Not on Home: a finished-day version was built and rejected on 2026-12-25.

There is one dot, and it is always on screen. The introduction's pages don't slide: the old
words fade where they are, the dot crosses to its place on the next page (growing or
shrinking on the way), and the new words fade in. A title comes out of a blur word by word,
the first time only. At the end the page fades and the dot flies to the full stop of Home's
`t.`, where it is a plain full stop again; Home can be used from the first moment. If the
app is left halfway, the dot goes on from there.

Its eyes have eight states (`DotMood`): calm, wide, curious, happy, wink, strain, dizzy
and asleep. No mouth and no brows. Each state is about the dot and how it is being moved,
never about the person: the ruler's two ends get the same strained face, and it falls
asleep after 12 s at any amount. Asleep is shut, not half shut, which reads as bored. At
rest it watches the finger, a poke makes it hop, and four in a row make it dizzy.

**Sound.** The introduction only, Android only. Short CC0 recordings of real things
(`assets/sounds/CREDITS.md`): a tap, a click, two pops. No synthesized tones and no tunes.
All of them are small and light. A low thud on the big landings was tried and stood out from
the rest; a hard landing is a louder tap. Follows the phone’s silent switch, with a mute
button opposite Skip; none with reduced motion or a screen reader. The same sound at every
amount: pitch must not rise with money.

**Budget ruler.** The introduction's budget page. The amount (56, w700) rolls like an
odometer while a ruler is dragged under a fixed accent needle. The digits only pass amounts
that exist (steps of ₱500), turn the way the amount goes, and stay at full strength: speed
smears them, it never greys them. The ruler: 11 px a tick, a tall one
every ten, a light haptic on each. It starts at 0, and 0 is no budget. Tapping the amount
types it exactly; typed text is never rounded to a tick. The dot hangs under the needle
and sways with the drag, leaning up to 20° with it, the same at every amount.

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

**Typing sheet.** What + → Task opens: the voice sheet with a keyboard. The typed line is
large and lights up the same way; "Got it: 1 task, 1 expense" on top; Money, Task and Note
cards show what will be saved; × / the kinds / ✓ sit on the bottom row. The line sorts
itself with written rules, not the model. No outlined capture box anywhere.

## 7. Home, top to bottom (locked)

1. Top bar: `t.` and a Search pill.
2. "Thursday" (t28) with "December" on the right, and a ••• that folds the week.
3. The week strip (weekday t11, dates t15 / 600, dots for what's on each day).
4. The money line.
5. The now line, then spending.
6. Up next card.
7. Anytime, Morning, Afternoon, Evening, each with its done line; a part that is all done
   is gone. Habits due today sit among the tasks: the week's ring in place of the capsule,
   a + in place of the check when they are counted.
8. Recent (3 latest notes, lists and voice memos).
9. The dock and the + button.

## 8. Widgets and reminders (Android)

- Widgets use the app's violet accent; red only means over budget.
- Every widget carries the `t.` mark once, small: beside the tiles, in the corner of the week,
  as the button on Money.
- **Habits.** Short: tiles to tap, lit in the habit's colour when done. Taller: the week, one
  row a habit with its name, in true squares (never stretched), 20 in from every side. Names get the width they need.
  It starts at the top; more height shows more habits, then a New habit box fills the rest.
- **Today.** Tasks and habits only: no day or count line, no money.
- **Money.** The card is the budget: bright green for the share left, draining as it is
  spent; red only when over. Short or two by two, the whole widget is the card; taller, the
  card sits on top and the latest expenses below it. Typed's logo is the button that adds an
  expense. What is left in total shows only when wider than four cells. An amount shrinks to
  fit; it is never cut short.
- **Reminders.** A page with window light on it, in the habit's colour (a task's is violet):
  the name as large as fits, whole words, with the full stop of `t.` beside it; then one true
  line, or the cue. No guilt. Film grain in the shade only. Each more of a counted habit lets
  the light in further. Touching the page marks it.
- **Keep until done.** A switch under Remind me, off at first. The reminder sounds once and
  stays until it is done, put off or the day is over. Swiped away, it returns once, an hour
  later and silent. A task's reminder always does this.
- **Check-ins.** At most one a day, and only for someone who uses reminders. The morning after
  one missed day: "Did you stretch yesterday?". In the evening: "Two left for today", with
  every open habit in one message. Times follow the hours the person usually ticks at (9 AM
  and 8:30 PM until there are five days to go by), never the country.
- **After Done.** The light crosses the page and a marker line goes through the name, once, in
  under half a second; still when the phone has animations off. One true line ("13 days in a
  row") and Undo, silent, gone in six seconds.
- **Held back.** When a reminder comes over half an hour late or can't be shown, Home gets a
  quiet row, "A reminder was held back · Fix it", to the phone's settings. Its X is for good.

The first day of the week and the 12 or 24-hour clock come from the phone. Dates kept inside
notes stay in the 12-hour form.
