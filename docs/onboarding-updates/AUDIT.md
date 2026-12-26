# Audit: first run and updates

2026-12-25, on branch `rich-notes` with its uncommitted work (typed capture, type sheet).
Baseline: `flutter analyze` clean, 610 tests pass.

How it was checked: `lib/screens/home_screen.dart`, onboarding, storage, backup,
notifications, settings, voice sheet, type sheet, payday sheets and the Android manifest
were read. Tasks, note list, finance, editor, sidebar and palette were surveyed by their
text and entry points, not line by line. First launch was walked in the web build.

## What the app does today

| Area | Features |
|---|---|
| Home | Month title, foldable week strip, money line or payday card, now line, Up next, Anytime/Morning/Afternoon/Evening, evening leftovers and Tomorrow, Recent, Monday recap, payday summary |
| Capture | + menu (Speak, Task, Expense, Note), hold + to speak, typing sheet that sorts a line into task/money/note, templates |
| Voice | On-device recogniser, live cards, review, optional 444 MB model (v3), language choice, local log |
| Notes | Rich text, lists with subtasks, tags, pins, archive, trash (30 days), images, receipt OCR |
| Tasks | One grouped view, swipes, dates, ranges, reminders for spoken tasks |
| Finance | Simple/Advanced, budgets, recurring entries, currencies, To review, CSV, payday and cutoff budget |
| Android | Six widgets, quick-settings tile, three app shortcuts, scheduled reminders |
| Settings | Voice, name, backup (JSON), payday, budget, theme, font, reminders, welcome note, replay intro |

## First run

| # | Finding | Where |
|---|---|---|
| F1 | **The intro teaches removed features**: Markdown, slash commands, tables, code, `[[links]]`, Preview/Edit, Raw mode. All went on Dec 18–20. | `onboarding_screen.dart` `_writingPage`, `_gettingAroundPage` |
| F2 | It never shows the main idea: say or type a line and it sorts itself. | same |
| F3 | Money setup is one crowded page: finance depth, payday, budget and an examples checkbox. Paydays other than three presets can't be set. No "about ₱X a day" feedback. | `_financePage` |
| F4 | The first example says "Hold + and say…" on the web too, where voice isn't offered. | `utils/onboarding.dart` |
| F5 | On a phone without on-device speech, that first action ends at Close / Try again. Typing isn't offered. | `voice_memo_sheet.dart` `_problemView` |
| F6 | **Data loss**: your own tasks added to "Try these" are deleted by Clear examples, and silently at launch once everything is ticked. Voice offers that list as a destination. | `_removeSampleData`, `_retireFinishedStarter` |

## Returning after an update

| # | Finding | Where |
|---|---|---|
| R1 | Updates are silent. Nothing stores the last version seen, there are no notes in the app, and no screen shows the version. | whole app |
| R2 | **Replay introduction resets settings**: even Skip writes payday 15/30 and Simple finance over the user's own. | `_completeOnboarding`, `OnboardingScreen._finish` |
| R3 | "Show Welcome Note" opens the old Markdown-era note for people who installed before Dec 18, and can open one that is in the trash. | `_showOnboarding` |
| R4 | A better voice model is only announced inside Settings → Smarter voice memos. | `VoiceModel.hasUpdate` |
| R5 | Moved features are not pointed out: the capture box left Home, and typing is now + → Task. | — |

## Found on the way, outside this work

| # | Finding |
|---|---|
| X1 | Android's automatic backup has a 25 MB limit per app and the voice model (444 MB) sits in backed-up storage, so phones with the model probably get no automatic backup. Not tested. |
| X2 | The JSON backup leaves out payday, the cutoff budget, name, theme and reminders. |
| X3 | Settings → "Add your name" has no effect: the greeting that used it is gone. |
| X4 | Desktop has no typed capture; the + menu exists only on phones. |
| X5 | Typed tasks with a time get no reminder; spoken ones do. |
| X6 | Unused widgets: `HomeToday`, `HomePaydayCard`, `HomeResurfaceCard`. |
| X7 | The README still advertises Markdown and slash commands. |
