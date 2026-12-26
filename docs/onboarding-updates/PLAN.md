# Plan: first run and updates

Repo root: `c:\Users\shahe\personal-projects\typed`. All paths below are relative to it. Decisions A–F from the brief are taken as given, and audit numbers (F1, R2, X4…) refer to `docs/onboarding-updates/AUDIT.md`.

**What was checked.** Every existing symbol named here was read in the current working tree. I only read files; I ran no tests and no analyzer. The audit's "610 tests pass, analyze clean" is the baseline. The result of parsing the example sentence was traced by hand, not run, and a test in item 1 pins it.

## Order and ownership

| Item | What | When |
|---|---|---|
| 1 | Intro, extracted payday and budget widgets, capture example, "Type instead" | In parallel with 2 |
| 2 | Version constants, release notes, Home row, "What's new" sheet | In parallel with 1 |
| 3 | Home, Settings, examples and guide data, flow tests | After 1 and 2 |

**Expected gap:** after item 1 and before item 3, `flutter analyze` shows exactly one error: `lib/screens/home_screen.dart`, at `OnboardingScreen(onFinish: _completeOnboarding)`. Until item 3 lands, tests that import `home_screen.dart` do not compile. Items 1 and 2 therefore run only their own tests.

## Rules for every builder

- Edit only the files listed for your item. The tree holds the user's uncommitted work, so edit in place. Never run `git add`, `commit`, `checkout`, `stash` or `restore`.
- Run `dart format` only on files you create and on `lib/screens/onboarding_screen.dart`. Never run it on `home_screen.dart` or `notifications.dart`. In other existing files, match the surrounding style by hand.
- Add no packages.
- Use only `AppType`, `AppRadius`, `AppSpacing`, `AppColors` (`context.colors`) and `AppMotion` (`AppMotion.duration(context, …)`).
- Copy strings are exact. They use typographic quotes: `’ “ ”`.
- Tests that pump `HomeScreen` never call `pumpAndSettle`, because the shimmer repeats. Use fixed pumps.
- Line numbers are hints. Find code by symbol name.
- If the code contradicts the plan, stop and report it. Do not improvise.

**Standard test host**
```dart
MaterialApp(theme: ThemeData(useMaterial3: true,
  extensions: <ThemeExtension<dynamic>>[kPalettes.first.light]), home: …)
```
- Size: `tester.view.devicePixelRatio = 1.0; tester.view.physicalSize = const Size(390, 844); addTearDown(tester.view.reset);`
- Large text: `tester.platformDispatcher.textScaleFactorTestValue = 1.3; addTearDown(tester.platformDispatcher.clearAllTestValues);`

---

## Item 1: Intro and extracted widgets

**Files owned**
- Edit: `lib/screens/onboarding_screen.dart`, `lib/widgets/payday_sheets.dart`, `lib/widgets/quiet_choice.dart`, `lib/widgets/voice_memo_sheet.dart`, `lib/widgets/type_sheet.dart`
- New: `lib/widgets/capture_example.dart`
- Tests: `test/onboarding_pages_test.dart` (rewrite), `test/payday_sheets_test.dart` (add only), new `test/capture_example_test.dart`, new `test/voice_type_instead_test.dart`

### 1.1 `QuietChoice` (`quiet_choice.dart`)
Add `final double minHeight;` with constructor default `this.minHeight = 0`. In the `AnimatedContainer`:
- Add `constraints: BoxConstraints(minHeight: minHeight)`.
- Wrap the `Text` in `Align(widthFactor: 1, heightFactor: 1, child: …)`.
- Use radius `minHeight > 0 ? 22 : 18` in both the `InkWell` and the decoration.

Existing callers keep their current look.

### 1.2 Public pieces in `payday_sheets.dart`

```dart
class PaydayPicker extends StatefulWidget {
  /// The setting it opened with; a pair that is not a preset stays offered.
  final PaydaySettings initial;
  final PaydaySettings value;
  final DateTime now;
  final ValueChanged<PaydaySettings> onChanged;
  const PaydayPicker({super.key, required this.initial, required this.value,
    required this.now, required this.onChanged});
}
```
- Move `_presets`, `_key`, `_choose`, `_stepDay`, the `custom` option, the stepper row and the "Next payday" `_Hint` out of `_PaydaySheetState` unchanged. Everything between `SizedBox(height: 16)` and `SizedBox(height: 18)` becomes the picker's `Column(crossAxisAlignment: stretch)`.
- The state holds only `_monthlyDay`: `widget.value.days.length == 1 ? widget.value.days.first : 15`.
- `_key` reads `widget.value`. The `'custom'` choice returns `widget.initial`. `_stepDay` calls `setState` for `_monthlyDay`, then `onChanged(PaydaySettings([_monthlyDay]))`.
- Pass `minHeight: 44` to its `QuietChoice`.
- `_PaydaySheetState` keeps `_picked` and renders `PaydayPicker(initial: widget.current, value: _picked, now: widget.now, onChanged: (p) => setState(() => _picked = p))`. Its text and buttons do not change.

```dart
/// The typed budget in minor units; null when it is not an amount above 0.
int? cutoffBudgetAmount(String text, String currency);
/// What the field starts with: whole units, or '' without a budget.
String cutoffBudgetText(CutoffBudget? budget);

class CutoffBudgetField extends StatelessWidget {
  final TextEditingController controller;
  final String currency;
  final int cutoffDays;
  final int lastSpent;
  final String? error;
  final bool autofocus;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onSubmitted;
  const CutoffBudgetField({super.key, required this.controller,
    required this.currency, required this.cutoffDays, this.lastSpent = 0,
    this.error, this.autofocus = false, this.onChanged, this.onSubmitted});
}
```
- `cutoffBudgetAmount` is the body of today's `_amount` getter. `cutoffBudgetText` is today's initial text expression, using `budget.currency`.
- The field renders the amount box, the error text, `SizedBox(height: 12)` and the `_Hint`, with the text it has today. Keep `symbolStyle` with its Roboto family and fallback.
- Build the `_Hint` inside `ListenableBuilder(listenable: controller, …)`, so callers need no listener.
- Wrap the `TextField` as `MergeSemantics(child: Semantics(label: 'Budget amount', child: TextField(…)))`. Pass `onSubmitted: onSubmitted == null ? null : (_) => onSubmitted!()`.
- `_BudgetSheetState` uses the field with `autofocus: widget.current == null`, `error: _error`, `onSubmitted: _save`, and an `onChanged` that clears `_error` as today. Remove its `initState` listener and its `_amount` getter.

### 1.3 Shared lit text and card label (`type_sheet.dart`)
Refactor with no visual change. Add these top-level private members:
- `List<TextSpan> _litSpans(String text, AppColors c, {bool hidden = false})`: the body of `_LitController.lit`, which now returns `_litSpans(text, c, hidden: hidden)`.
- `List<(int, int, Color)> _litMarks(String text, AppColors c)`: the inline `marks:` list, which now becomes `marks: _litMarks(_ctrl.text, c)`.
- `class _CardLabel extends StatelessWidget` with `const _CardLabel(this.text)`: replaces `_TypeSheetState._label`.
- `String _spendTitle(VoiceSpend e)`: move the method out of the state class unchanged.

Leave the voice sheet's `_sectionLabel` alone.

### 1.4 `CaptureExample` (new `lib/widgets/capture_example.dart`)
Add `part 'capture_example.dart';` above `part 'type_sheet.dart';` in `voice_memo_sheet.dart`.

```dart
part of 'voice_memo_sheet.dart';

/// One line and what it becomes, made by the real sorter. The clock is
/// fixed, so it reads the same at any hour.
class CaptureExample extends StatelessWidget {
  const CaptureExample({super.key});
  static const line = 'Call Mama at 3, spent 180 on lunch';
  static final _at = DateTime(2026, 1, 5, 9);
  static final _capture = guessCapture(line, now: _at);
}
```
`build`, from the outside in:
1. `Semantics(container: true, excludeSemantics: true, label: 'Example. “Call Mama at 3, spent 180 on lunch” becomes a task, Call Mama, today at 3 PM, and an expense, Lunch, 180 pesos.')`
2. `Container`: `c.surface`, border `c.border`, radius `AppRadius.panel`, padding 16.
3. `Column(crossAxisAlignment: stretch, mainAxisSize: min)` with:
   - `_LitText(span: TextSpan(children: _litSpans(line, c)), marks: _litMarks(line, c), style: TextStyle(fontSize: AppType.t22, height: 1.45, letterSpacing: 0.25, color: c.fg))`
   - `SizedBox(height: 8)`, then `_CardLabel('TASK')`.
   - For each of `_capture.besideMoney`: `_ResultCard(key: ValueKey('example-task-$i'), index: 0, child: _CardBody(icon: taskIcon(t.text), tint: c.accent, title: t.text, subtitle: t.when == null ? 'Any time' : taskWhenMeta(t.when!, _at).text))`.
   - `SizedBox(height: 4)`, then `_CardLabel('MONEY')`.
   - For each of `_capture.spends`: `_ResultCard(key: ValueKey('example-money-$i'), index: 0, child: _CardBody(icon: categoryIcon(s.category), tint: c.income, title: _spendTitle(s), subtitle: '${s.category} · Today', trailing: '₱${s.amount}'))`.

If the parser returns something other than the test expects, report it. Do not hard-code the cards.

### 1.5 "Type instead" (`voice_memo_sheet.dart`)
- Add `final VoidCallback? onTypeInstead;` to `VoiceMemoSheet` (optional) and `VoidCallback? onTypeInstead` to `show(…)`, and pass it through.
- Doc comment: `/// Offered when the phone can't listen; null while dictating into a note.`
- In `_problemView`, when it is null, keep today's `Row` exactly.
- When it is set, replace that `Row` with `Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, runSpacing: 4)` containing:
  1. `TextButton` "Close", as today.
  2. `TextButton` "Try again": `foregroundColor: c.fg`, `onPressed: _listen`.
  3. `_InkButton(label: 'Type instead', onPressed: () { Navigator.of(context).pop(); widget.onTypeInstead!(); })`.

### 1.6 `OnboardingScreen`

```dart
/// What the introduction changed; null means leave it alone. [budget] is in
/// minor units, and 0 means the user cleared an existing budget.
typedef OnOnboardingFinish = void Function({PaydaySettings? payday, int? budget});

const OnboardingScreen({super.key, required this.onFinish,
  this.initialPayday = PaydaySettings.standard, this.initialBudget, this.now});
// final PaydaySettings initialPayday; final CutoffBudget? initialBudget; final DateTime? now;
```
**State**, captured in `initState` and never re-read from `widget` afterwards:
- `_startPayday`, `_payday`, `_startBudget = cutoffBudgetText(widget.initialBudget)`
- `_budget = TextEditingController(text: _startBudget)`
- `_currency = widget.initialBudget?.currency ?? 'PHP'`
- `_now = widget.now ?? DateTime.now()`, `_finished = false`, and `_keys = FocusNode()` for the existing `Focus(autofocus: true)`

```dart
void _finish() {
  if (_finished) return;
  _finished = true;
  final text = _budget.text.trim();
  widget.onFinish(
    payday: _payday == _startPayday ? null : _payday,
    // By text: the field shows whole units, so an untouched one must not
    // round the centavos away.
    budget: text == _startBudget ? null
        : text.isEmpty ? 0 : cutoffBudgetAmount(text, _currency),
  );
}
```
**Behaviour**
- `_pageCount = 3`. Skip and Escape call `_finish`. Enter calls `_next`, as today.
- `onPageChanged`: set `_page`, then `_keys.requestFocus()`. This closes the keyboard and keeps Enter and Escape working.
- Wrap the scaffold in `PopScope(canPop: _page == 0, onPopInvokedWithResult: (didPop, _) { if (!didPop) _controller.previousPage(duration: AppMotion.duration(context, AppMotion.page), curve: AppMotion.emphasized); })`. Back on page 1 leaves the app, as today.
- Dispose the controllers and `_keys`.

**Layout**
- Keep `_PaperGridPainter`, Skip at the top right, and the footer.
- Each page is `Center > SingleChildScrollView(padding: EdgeInsets.symmetric(horizontal: 24, vertical: 24)) > ConstrainedBox(maxWidth: 520) > Column`.
- Give Skip and the footer button `minimumSize: const Size(64, 44)`.
- Wrap the dots in `Semantics(container: true, label: 'Page ${_page + 1} of 3', excludeSemantics: true)`.

| Page | Content, in order |
|---|---|
| Welcome (centred) | `BrandMark(size: 56, fg: c.fg, accent: c.accent)`; "Typed" (t28, w700, letterSpacing −0.6); "Notes, tasks and money, in one quiet place." (t15, fg); `CaptureExample()`; "No account. Everything stays on this device." (t13_5, muted) |
| Payday (start-aligned) | "When’s payday?" (t22, w600); "Home counts down to it." (t13_5, muted); `PaydayPicker(initial: _startPayday, value: _payday, now: _now, onChanged: …)` |
| Budget (start-aligned) | "Budget until payday" (t22, w600); "Optional. Home shows what’s left, and how much that is a day." (t13_5, muted); `CutoffBudgetField(controller: _budget, currency: _currency, cutoffDays: cutoffFor(_payday, _now).totalDays)` with no autofocus and no `onSubmitted` |

- Spacing: 24 after the mark, 8 between title and line, 20 before and after the example or control.
- Buttons: "Skip", "Next" (with the arrow), "Get started".
- Delete `_writingPage`, `_financePage`, `_gettingAroundPage`, `_modeCard`, `_featureRow`, `_paydayChoices`, `_financeMode` and `_includeSamples`.

### 1.7 Tests

`test/capture_example_test.dart`

| Test | Arrange / act | Expect |
|---|---|---|
| `the example sorts itself into a task and money` | Host in `Scaffold(body: SingleChildScrollView(child: CaptureExample()))`; pump 1 s | One each of `CaptureExample.line`, `TASK`, `Call Mama`, `Today · 3:00 PM`, `MONEY`, `Lunch`, `Food · Today`, `₱180` |
| `it reads as one sentence to a screen reader` | `ensureSemantics()`, dispose after | `find.bySemanticsLabel(<the exact label>)` finds one |
| `it fits a small phone at large text` | 360x640, scale 1.3 | `tester.takeException()` is null |

`test/onboarding_pages_test.dart` replaces the old test, whose four pages and callback no longer exist. The helper collects calls in `List<({PaydaySettings? payday, int? budget})>` and uses `now: DateTime(2026, 11, 7)`.

| Test | Act | Expect |
|---|---|---|
| `three pages: welcome, payday, budget` | Next, Next | Each page's title in turn; the last page shows "Get started" |
| `changing nothing passes nothing` | Next, Next, Get started | One call, `(null, null)` |
| `skip on the first page passes nothing` | Skip | `(null, null)` |
| `a picked payday survives a skip on the next page` | Next, "10th & 25th", Next, Skip | payday `[10, 25]`, budget null |
| `once a month steps to any day` | Next, "Once a month", tooltip "Later", Skip | payday `[16]` |
| `a budget shows its daily amount and is passed in minor units` | Page 3, enter `16000` | Text containing `₱1,000`; after Get started, budget `1600000` |
| `a replay shows the current settings and leaves them alone` | Payday `[10,25]`, `CutoffBudget(1234567, 'PHP')`; go to the end | Field text `12346`; call `(null, null)` |
| `emptying the budget on a replay removes it` | Same start, enter `''`, Get started | budget `0` |
| `a double tap finishes once` | On page 3, tap Get started twice without a pump | One call |
| `back goes to the page before` | Next, then `tester.binding.handlePopRoute()` | "Typed" shown; no call |
| `enter goes on, escape skips` | `sendKeyEvent(enter)`, then `escape` | "When’s payday?", then one call |
| `every page fits a small phone at large text` | 360x640, scale 1.3 | No exception on any page; the footer button is hittable |

`test/payday_sheets_test.dart`: the three existing tests must pass unchanged. Add:
- `a pair that is not a preset stays offered`: current `[5, 20]`; tap "10th & 25th", then "5th & 20th", then Save. Result days are `[5, 20]`.
- `payday choices are at least 44 tall`: the height of the first `InkWell` ancestor of "15th & 30th" is ≥ 44.

`test/voice_type_instead_test.dart`: copy a minimal `FakeTranscriber` from `test/voice_memo_test.dart`, with `prepare` returning `TranscriberProblem.unavailable`. Mock prefs, set `VoiceMemo.createTranscriber`, and call `VoiceMemo.reset()` in tearDown. Open through `VoiceMemoSheet.show` from a button and use fixed pumps.
- `a phone that cannot listen offers typing`: tap "Type instead". The callback runs once and the sheet is gone.
- `dictating into a note offers only Close and Try again`: `appendTo: const VoiceAppendTarget('A note', isList: false)`. "Type instead" is absent.
- `the three choices fit a narrow phone at large text`: 320x640, scale 1.3. No exception.

**Acceptance:** those four test files pass, plus `test/typed_capture_test.dart` and `test/voice_highlight_test.dart`. Analyze shows only the expected error.

---

## Item 2: Version, release notes, sheet and row

**Files owned (all new):** `lib/utils/app_version.dart`, `lib/utils/release_notes.dart`, `lib/widgets/whats_new.dart`, `test/app_version_test.dart`, `test/release_notes_test.dart`, `test/whats_new_test.dart`. Do not touch `pubspec.yaml`.

### 2.1 `app_version.dart`
```dart
/// The version in pubspec.yaml. Change both together; a test compares them.
const String kAppVersion = '0.3.4';
const int kAppBuild = 13;
```

### 2.2 `release_notes.dart`
```dart
class ReleaseItem {
  final IconData icon;
  final String title;
  final String body;
  /// Where something went, when it moved.
  final String? moved;
  const ReleaseItem(this.icon, this.title, this.body, {this.moved});
}
class Release {
  final int build;
  final String version;
  final List<ReleaseItem> items;
  const Release(this.build, this.version, this.items);
}
/// Newest first.
const List<Release> kReleases = [ … ];
/// The releases this build contains, newest first.
List<Release> releasesUpTo(int build);
/// What to show after an update. No record of a last build: the newest only.
List<Release> unseenReleases({required int? lastSeen, required int build});
```
`unseenReleases`: with `all = releasesUpTo(build)`, null `lastSeen` returns `all.take(1).toList()`; otherwise return those with `r.build > lastSeen`. A downgrade gives an empty list.

| Build | Icon | Title | Body | Moved |
|---|---|---|---|---|
| 14, `0.3.5` | `short_text_rounded` | Say it or type it in one line | Tasks and money in the same line each go where they belong. | On a phone, typing moved from Home to +, then Task. |
| | `view_timeline_outlined` | Your day in order | Home lists tasks by time, with how long they take, their steps, and the free hours between. | |
| | `text_format_rounded` | Notes without symbols | Bold, headings and lists look like themselves while you write. | Formatting is under Aa, below the note. Preview and the / menu are gone. |
| | `slideshow_outlined` | A shorter introduction | Replay it from Settings to change payday or your budget, and nothing else changes. | |
| 13, `0.3.4` | `bolt_rounded` | Up next | Home puts your next timed task on its own card, with a countdown. | |
| | `add_rounded` | One + for everything | Tap + for Speak, Task, Expense or Note, or hold it to start talking. | |
| | `swipe_rounded` | Swipe tasks | Right finishes a task, left moves it to tomorrow, and Undo takes it back. | |
| 12, `0.3.3` | `calendar_today_outlined` | Dates in Taglish | Say “bukas”, “sa Lunes” or “alas-singko” and the task gets that day or time. | |
| | `graphic_eq_rounded` | A better voice model | An optional download that writes cleaner tasks and titles, in Settings under Smarter voice memos. | |
| 11, `0.3.2` | `calendar_view_week_outlined` | Your week at the top | Home shows seven days with marks for tasks and spending; tap a day to read it. | |
| | `language_rounded` | Voice language | Settings lists the languages this phone can hear on its own. | |
| | `add_card_outlined` | Log an expense from the app icon | Hold the Typed icon and pick Log expense. | |
| 9, `0.3.0` | `savings_outlined` | Money until payday | With a budget set, Home shows what is left and how much that is a day. | |
| | `widgets_outlined` | A Today widget | Today’s tasks and your money until payday, on the home screen. | |
| | `nights_stay_outlined` | Evenings and Mondays | After six, Home looks at tomorrow, and on Mondays it looks back at last week. | |

These facts were checked against the code and git history. Do not add claims. In particular, do not mention a "To review" queue: nothing in the app creates its items.

### 2.3 `whats_new.dart`

**`HomeUpdateRow({super.key, required String version, required VoidCallback onOpen, required VoidCallback onDismiss})`**
- `Material(color: c.surface, borderRadius: AppRadius.panel, clipBehavior: Clip.antiAlias)` holding a `Row`:
  - `Expanded` with `Semantics(button: true, label: 'Updated to $version. See what’s new', onTap: onOpen, excludeSemantics: true)`. Keep `onTap` there, because `excludeSemantics` drops the InkWell's own.
  - Inside it, `InkWell(onTap: onOpen)` > `ConstrainedBox(minHeight: 48)` > `Padding(14, 10, 8, 10)` > `Row` of `Icon(Icons.new_releases_outlined, size: 18, color: c.muted)`, 10 px, and `Expanded(Wrap(spacing: 8, runSpacing: 2))`.
  - The `Wrap` holds `Text('Updated to $version')` (t13_5, w500, fg) and `Text('See what’s new')` (t13_5, w600, accent).
  - Last, `IconButton(tooltip: 'Dismiss', constraints: BoxConstraints(minWidth: 44, minHeight: 44), icon: Icon(Icons.close_rounded, size: 18, color: c.muted), onPressed: onDismiss)`.

**The sheet**
```dart
Future<void> showWhatsNewSheet(BuildContext context, {
  required List<Release> releases,
  required List<Release> earlier,
  Future<bool> Function()? hasVoiceUpdate,
  VoidCallback? onVoiceModel,
});
```
- `showModalBottomSheet<void>` with `isScrollControlled: true`, `useSafeArea: true`, `backgroundColor: context.colors.surface`, `maxWidth: 560` and a panel-radius top. The body is a private `StatefulWidget`.
- Layout: `SafeArea(top: false)` > `Column(mainAxisSize: min, stretch)`, in this order:
  1. Handle: 36x4, `c.border`, radius 2, centred.
  2. "What’s new" (t22, w700).
  3. `Flexible(SingleChildScrollView)` with the content below.
  4. A full-width `FilledButton` "Done" (accent, `minimumSize: Size(88, 44)`) that pops the sheet.
- Scroll content:
  1. Each release: the label `Typed <version>` (t11, w600, letterSpacing 0.9, muted), then its items.
  2. An item is a `Row(crossAxisAlignment: start)`: icon 20 muted, 12 px, then a `Column` with title (t15, w600), body (t13_5, height 1.4, muted) and, if set, `moved` (t13_5, fg) after `Icon(Icons.east_rounded, size: 14, color: c.muted)`.
  3. When `onVoiceModel != null`, a `FutureBuilder<bool>` on a future created once in `initState` from `hasVoiceUpdate?.call()`. Only when `snapshot.data == true`, show an `InkWell` row, min height 48: `Icons.graphic_eq_rounded`, "A better voice model is ready", chevron. Tapping pops, then calls `onVoiceModel`. An error shows nothing.
  4. If `earlier` is not empty, an `InkWell` row, min height 48, "Earlier updates" with `expand_more_rounded`/`expand_less_rounded` and `Semantics(button: true, expanded: _open)`. Tapping toggles the earlier releases below it.

The sheet does not import `VoiceModel`; Home passes the check in. This keeps file access out of widget tests.

### 2.4 Tests

`test/app_version_test.dart`
- `the app knows its own version`: the `version:` line of `File('pubspec.yaml')` equals `version: $kAppVersion+$kAppBuild`. Reason text: `Change lib/utils/app_version.dart with pubspec.yaml, and add the release to release_notes.dart`.

`test/release_notes_test.dart`

| Test | Expect |
|---|---|
| `newest first and short` | Builds strictly descend; each release has 1–4 items; title ≤ 36 characters, body ≤ 110, moved ≤ 90 |
| `the entry for this build carries this version` | For every entry with `build == kAppBuild`, `version == kAppVersion` |
| `a build never shows notes from a later one` | `releasesUpTo(13).first.build == 13` |
| `no record shows only the newest` | `lastSeen: null, build: 14` gives `[14]` |
| `everything since the last build seen` | `lastSeen: 11, build: 14` gives `[14, 13, 12]` |
| `nothing when up to date, after a downgrade, or on an unknown build` | `(14,14)`, `(14,13)`, `(14,15)` and `(null,5)` all give `[]` |

`test/whats_new_test.dart` (`pumpAndSettle` is fine here)
- `the row opens and dismisses`: each tap calls only its own callback; the "Dismiss" button is at least 44x44.
- `the row is one button to a screen reader`: the exact semantics label is found.
- `the row wraps on a narrow phone at large text`: 320 wide, scale 1.3; no exception.
- `the sheet lists the new releases and hides the rest`: releases `[14]`, earlier `[13]`; "Up next" is absent until "Earlier updates" is tapped.
- `no earlier updates, no expander`.
- `a voice update is offered only when there is one`: with `() async => true` the row shows, and a tap closes the sheet and calls back. With `() async => false` or no callback it is absent.
- `a failed voice check shows nothing`: `() async => throw Exception()`; no exception, no row.
- `the sheet scrolls on a small phone at large text`: 360x640, scale 1.3, all releases expanded; the last item can be scrolled to, "Done" is hittable, no exception.

**Acceptance:** the three files pass and analyze is clean for the new files.

---

## Item 3: Home, Settings, examples, guide and flows

**Files owned**
- Edit: `lib/screens/home_screen.dart` (no dart format), `lib/widgets/settings_sheet.dart`, `lib/utils/onboarding.dart`, `test/utils_test.dart`
- New: `test/flutter_test_config.dart`, `test/examples_test.dart`, `test/onboarding_flow_test.dart`, `test/updates_flow_test.dart`
- One added line each, nothing else: `integration_test/app_flow_test.dart`, `integration_test/store_shots_test.dart`, `tool/launch_video/demo_main.dart`

**Uses from item 1:** `OnboardingScreen(onFinish, initialPayday, initialBudget, now)`, `OnOnboardingFinish`, `VoiceMemoSheet.show(onTypeInstead:)`.
**Uses from item 2:** `kAppVersion`, `kAppBuild`, `Release`, `releasesUpTo`, `unseenReleases`, `HomeUpdateRow`, `showWhatsNewSheet`.

### 3.1 `lib/utils/onboarding.dart`
- Make each example text a private const and list them all in:
```dart
/// Every line the example list has ever started with, dates left out.
const Set<String> kExampleTasks = {
  'Hold + and say what’s on your mind', 'Tap + and type what’s on your mind',
  'Swipe me right to finish', 'Swipe me left to move me to tomorrow',
  'Plan the weekend', 'Tap “2 subtasks” to see the steps',
  'Tick a step on its own',
};
```
- New signatures:
  - `Note createStarterTasks(DateTime now, {required bool voice})`: the first line is "Hold + …" with voice and "Tap + and type …" without. The rest is unchanged.
  - `OnboardingData createOnboardingData({DateTime? at, required bool voice})`
  - `Note createGuideNote(DateTime now, {required bool voice})`: id suffix `_welcome`, title `kHowTypedWorksTitle`; used by `createOnboardingData`.
  - `String howTypedWorksContent({required bool voice})`: replaces `kHowTypedWorksContent`.
- Guide text changes. Other sections stay as they are.

| Section | New text |
|---|---|
| First, with voice | `## Say it` / `Hold + and talk, or tap +, then Task, and type: "call Mama at 3, spent 180 on lunch". Tasks land on Home at their time, spending lands in Finance.` |
| First, without voice | `## Type it` / `On a phone, tap +, then Task, and type: "call Mama at 3, spent 180 on lunch". Tasks land on Home at their time, spending lands in Finance.` |
| Money until payday | `With a budget, Home shows what is left until your next payday. Payday and the budget are in Settings: on a phone, swipe up on the dock to find it.` |
| Last line about examples | Removed |

- Example removal, importing `markdown_display.dart`:

```dart
/// The example lines in [content]: the first line matching each example.
/// Ticked and moved ones still count; an edited one is the user's own.
Set<int> _exampleLines(String content) {
  final items = parseChecklist(content);
  final found = <int>{};
  for (final text in kExampleTasks) {
    for (final i in items) {
      if (!found.contains(i.lineIndex) && stripTaskDate(i.text) == text) {
        found.add(i.lineIndex);
        break;
      }
    }
  }
  return found;
}

/// True when no example is still open.
bool examplesDone(String content) {
  final examples = _exampleLines(content);
  return !parseChecklist(content)
      .any((i) => !i.done && examples.contains(i.lineIndex));
}

/// [content] without the example lines. An example the user put a step of
/// their own under stays, so that step keeps its task.
String withoutExamples(String content) {
  final drop = _exampleLines(content);
  final lines = content.split('\n');
  int indent(String l) => l.length - l.trimLeft().length;
  for (final i in drop.toList()..sort((a, b) => b - a)) {
    for (var j = i + 1; j < lines.length; j++) {
      if (lines[j].trim().isEmpty) continue;
      if (indent(lines[j]) <= indent(lines[i])) break;
      if (!drop.contains(j)) {
        drop.remove(i);
        break;
      }
    }
  }
  if (drop.isEmpty) return content;
  return [
    for (var i = 0; i < lines.length; i++)
      if (!drop.contains(i)) lines[i],
  ].join('\n');
}
```

### 3.2 `home_screen.dart`: examples and guide
- In `_loadAndHandleIntent`, the no-data branch uses `createOnboardingData(at: HomeScreen.clock(), voice: VoiceMemo.isSupported())`.
- In `_hasSampleData` and `_hasExamples`, replace each `n.id.endsWith(kStarterSuffix)` with `(n.id.endsWith(kStarterSuffix) && withoutExamples(n.content) != n.content)`. Leave the `_finance` clause.
- `_retireFinishedStarter`:
```dart
bool _retireFinishedStarter() {
  var changed = false;
  final kept = <Note>[];
  for (final n in notes) {
    if (n.id.endsWith(kStarterSuffix) && examplesDone(n.content)) {
      final rest = withoutExamples(n.content);
      if (rest.trim().isEmpty && n.amounts.isEmpty) {
        changed = true;
        continue;
      }
      if (rest != n.content) {
        n.content = rest; // the setter keeps the other lines' formatting
        changed = true;
      }
    }
    kept.add(n);
  }
  notes = kept;
  return changed;
}
```
- `_removeSampleData()`: drop the `notify` parameter, whose only caller goes away. Replace the last `notes = …kStarterSuffix…` line with a loop over the starter notes:
  - `rest = withoutExamples(n.content)`.
  - If `rest` is blank and `n.amounts` is empty, leave the note out.
  - Else, if `rest` differs, record `(note: n, doc: n.doc, before: n.content, after: rest)` in a local list `cleared`, then set `n.content = rest`. Do not change `updatedAt`.
- In its Undo, inside the same `setState`, after the existing restore:
```dart
for (final e in cleared) {
  if (e.note.content == e.after) {
    e.note.doc = e.doc;
    e.note.content = e.before;
  } else {
    // Edited since: put back only the lines that were taken out.
    final left = e.after.split('\n');
    final removed = [
      for (final l in e.before.split('\n'))
        if (!left.remove(l)) l,
    ];
    e.note.content = '${removed.join('\n')}\n${e.note.content}';
  }
}
```
- Replace `_showOnboarding` with `void _openGuide()`:
  1. Find the first note with `id.endsWith('_welcome') && title == kHowTypedWorksTitle && !isDeleted && !isArchived`. If found, `_selectNote(id)` with no snackbar.
  2. Otherwise create `createGuideNote(DateTime.now(), voice: VoiceMemo.isSupported())`, put it first in `notes` inside `setState`, call `_persistNow()`, `_selectNote(id)`, and `_showSnackBar('Added to Notes')`.
- `_runVoiceMemo`: pass `onTypeInstead: _openQuickAdd` to `VoiceMemoSheet.show`.

### 3.3 `home_screen.dart`: intro
- Add `bool _introReplay = false;`. `_showOnboardingFlow` sets it and `_onboardingOpen` to true.
- Build: `OnboardingScreen(onFinish: _completeOnboarding, initialPayday: _payday, initialBudget: _cutoffBudget, now: HomeScreen.clock())`.
```dart
void _completeOnboarding({PaydaySettings? payday, int? budget}) {
  final first = !_introReplay;
  // 0: the budget was cleared on its page.
  final cutoffBudget = budget == null || budget == 0
      ? null
      : CutoffBudget(budget, _cutoffBudget?.currency ?? 'PHP');
  setState(() {
    _onboardingOpen = false;
    _introReplay = false;
    if (payday != null) _payday = payday;
    if (budget != null) _cutoffBudget = cutoffBudget;
    if (first) _updates = const [];
  });
  unawaited(
    SharedPreferences.getInstance().then((prefs) async {
      await prefs.setBool(_onboardingCompleteKey, true);
      if (first) await _saveUpdatesSeen(prefs);
      if (payday != null) {
        await prefs.setString(
          PaydaySettings.prefsKey, jsonEncode(payday.toJson()));
      }
      if (cutoffBudget != null) {
        await prefs.setString(
          CutoffBudget.prefsKey, jsonEncode(cutoffBudget.toJson()));
      } else if (budget != null) {
        await prefs.remove(CutoffBudget.prefsKey);
      }
      // The Today widget counts down with these.
      if ((payday != null || budget != null) && mounted) _persistNow();
    }).catchError((_) {}),
  );
  unawaited(_drainStashedActions());
}
```
Finance mode, examples and shell state are no longer touched here.

### 3.4 `home_screen.dart`: updates
- Beside `HomeScreen.clock`:
```dart
/// The build whose release notes Home offers. Tests pin it.
@visibleForTesting
static int Function() appBuild = () => kAppBuild;
```
- State:
```dart
static const _updatesSeenKey = 'updates_seen_build_v1';   // int
static const _updatesFirstKey = 'updates_row_first_v1';   // "build:epochDay"
static const _updatesDays = 7;
List<Release> _updates = const [];
```
- In `_loadAndHandleIntent`, right after the dock-hint block:
```dart
final build = HomeScreen.appBuild();
if (!hasData) {
  // A new install has nothing to catch up on.
  await _saveUpdatesSeen(prefs);
} else {
  final unseen = unseenReleases(
    lastSeen: prefs.getInt(_updatesSeenKey), build: build);
  if (unseen.isNotEmpty) {
    final today = localEpochDay(HomeScreen.clock());
    final first = (prefs.getString(_updatesFirstKey) ?? '').split(':');
    final since = first.length == 2 && first[0] == '$build'
        ? int.tryParse(first[1])
        : null;
    if (since != null && today - since >= _updatesDays) {
      await _saveUpdatesSeen(prefs);
    } else {
      if (since == null) {
        await prefs.setString(_updatesFirstKey, '$build:$today');
      }
      _updates = unseen;
    }
  }
}
```
- Helpers:
```dart
Future<void> _saveUpdatesSeen(SharedPreferences prefs) async {
  final build = HomeScreen.appBuild();
  // Never lowered, so going back a build doesn't repeat old notes.
  if ((prefs.getInt(_updatesSeenKey) ?? -1) < build) {
    await prefs.setInt(_updatesSeenKey, build);
  }
  await prefs.remove(_updatesFirstKey);
}

void _markUpdatesSeen() {
  if (_updates.isNotEmpty) setState(() => _updates = const []);
  unawaited(SharedPreferences.getInstance()
      .then(_saveUpdatesSeen).catchError((_) {}));
}

void _openWhatsNew() {
  final all = releasesUpTo(HomeScreen.appBuild());
  if (all.isEmpty) return;
  // Unseen releases are always the newest ones, so the rest are earlier.
  final shown = _updates.isEmpty ? [all.first] : _updates;
  _markUpdatesSeen();
  final voice = VoiceMemo.isSupported() && VoiceModel.isSupported();
  unawaited(showWhatsNewSheet(
    context,
    releases: shown,
    earlier: all.sublist(shown.length),
    hasVoiceUpdate: voice ? VoiceModel.hasUpdate : null,
    onVoiceModel: voice ? () => VoiceModelSheet.show(context) : null,
  ));
}
```
- `_buildHomeScreen`, between `HomeFold(…)` and the money line:
```dart
if (_updates.isNotEmpty)
  HomeUpdateRow(
    version: _updates.first.version,
    onOpen: _openWhatsNew,
    onDismiss: _markUpdatesSeen,
  ),
```
- The gap rule becomes `i <= (_updates.isEmpty ? 2 : 3) ? 16 : 28`, so the money line keeps its 16. Add "an update row for a few days after an update" to the "locked order" comment.
- The row never opens by itself, so widget, tile and shortcut launches are unaffected.

### 3.5 Settings
In `settings_sheet.dart`:
- Rename `onShowOnboarding` to `onOpenGuide` in the field, the constructor and `show`. Add `VoidCallback? onWhatsNew` in the same three places.
- The last section, under one divider, holds:
  1. "What’s new" (`Icons.new_releases_outlined`) when `onWhatsNew != null`.
  2. "How Typed works" (`Icons.tips_and_updates_outlined`) when `onOpenGuide != null`.
  3. "Replay introduction", as today.

  Show the divider when either of the first two exists. Each row pops the sheet first, like its neighbours.
- After "Done": `Padding(EdgeInsets.fromLTRB(20, 8, 20, 4))` with a centred `Text('Typed $kAppVersion ($kAppBuild)')` (t12, muted).

In `_openSettings`: `onOpenGuide: _openGuide`, and `onWhatsNew: releasesUpTo(HomeScreen.appBuild()).isEmpty ? null : _openWhatsNew`.

### 3.6 Existing tests and seeds

| File | Change | Why |
|---|---|---|
| `test/flutter_test_config.dart` (new) | `Future<void> testExecutable(FutureOr<void> Function() testMain) async { HomeScreen.appBuild = () => 0; await testMain(); }` | Existing Home tests have no last-seen key and would all gain an update row |
| `test/utils_test.dart` | `createOnboardingData(at: at, voice: true)`, `createStarterTasks(at, voice: true)`; expectations unchanged. Add `without voice the first example says to type`: `voice: false` gives focus text "Tap + and type what’s on your mind", and the guide does not contain "Hold +" | New signatures |
| The three seed files | Add `'updates_seen_build_v1': 9999,` after `'onboarding_flow_complete_v1': true,` | Otherwise the row appears in store screenshots and the launch video |

### 3.7 New tests

`test/examples_test.dart` (pure; `at = DateTime(2026, 12, 10, 9, 20)`)
- `only the example lines go`: starter content + `\n- [ ] Buy rice` becomes `- [ ] Buy rice`.
- `ticked and moved examples still count`: `- [x] Swipe me right to finish — Fri, Dec 11` is dropped.
- `an edited example is mine`: "Swipe me right to finish the report" stays.
- `a step of mine keeps the example above it`: `- [ ] Plan the weekend\n  - [ ] Book the van` is unchanged.
- `only the first of two equal lines goes`.
- `clearing twice changes nothing more`.
- `done depends only on the examples`: all examples ticked + own open task → true; one example open → false; no examples → true.
- `my formatting survives`: a `Note` whose `doc` has an example line and a line of the user's with bold; after `n.content = withoutExamples(n.content)`, `n.doc` still has that bold run.

**Harness for the two flow files:** as `pumpHome` in `test/home_engagement_test.dart`, including the two mocked channels and the clock seam. Pin `HomeScreen.clock` to today at noon unless stated otherwise, and reset clock, `appBuild` (to `() => 0`) and `VoiceMemo` in tearDown. To reach Settings:
1. Call `await ThemeController.create()` after setting mock prefs.
2. Start with `shell_state_v1` on tab `notes` and without `dock_swipe_hint_seen_v1`.
3. Tap "Swipe up for more", tap the tooltip "Settings", then `ensureVisible` the row before tapping it.

`test/onboarding_flow_test.dart`

| Test | Arrange / act | Expect |
|---|---|---|
| `a first launch: the intro, then Home with examples` | Empty prefs, voice supported, `appBuild` 14; tap Skip | "Swipe me right to finish" on Home; flow key true; no `payday_v1` or `cutoff_budget_v1`; seen build 14; no "See what’s new" |
| `payday and budget from the intro are kept` | Pick "10th & 25th", enter `5000`, Get started | `payday_v1` is `{"days":[10,25]}`; the stored budget amount is 500000 |
| `replaying and skipping changes nothing` | Payday 10/25, a budget, `financeMode` advanced; Settings → Replay introduction → Skip | Both prefs are byte-identical; `shell_state_v1` still has `"financeMode":"advanced"` |
| `emptying the budget on a replay removes it` | Same start; page 3, clear, Get started | No `cutoff_budget_v1` |
| `Clear examples keeps my task, and Undo restores everything` | Starter note + `\n- [ ] Buy rice`; tap "Clear examples" | "Buy rice" stays, examples and button gone; after Undo the stored content equals the original |
| `finished examples retire at launch, my task stays` | Every example ticked, own task open | Stored content holds only the own task |
| `a list of finished examples only goes away` | Every example ticked | No `_starter` note stored |
| `How Typed works leaves the old welcome note alone` | Note id `o_welcome`, title "Welcome to Typed"; Settings → How Typed works | A new "How Typed works" note; the old one unchanged |
| `a trashed guide is not opened` | The guide with `isDeleted: true` | A second, live guide is added |
| `a live guide is opened, not copied` | A live guide | The note count is unchanged |
| `a phone that cannot listen can type instead` | Fake transcriber `unavailable`; Create → Speak → Type instead | "What’s on your mind?" is shown |

`test/updates_flow_test.dart` (`appBuild` 14 unless stated)

| Test | Arrange / act | Expect |
|---|---|---|
| `an update shows a row that opens the notes` | Seen 13; tap "See what’s new" | "Updated to 0.3.5" before; the sheet shows "Say it or type it in one line"; seen is 14; the row is gone |
| `× puts it away for good` | Seen 13; tap "Dismiss" | Row gone; seen is 14; the first-day key is removed |
| `no record: only the newest is new` | No key; open | Build 14 items shown; "Up next" only under "Earlier updates" |
| `the row retires after seven days` | First-day key `14:<today−7>`, then `14:<today−6>` | None and seen 14; then shown |
| `a newer build restarts the seven days` | First-day key `13:0`, seen 13 | Row shown; key is `14:<today>` |
| `this build never shows the next one` | `appBuild = () => kAppBuild`; no key, then seen 13 | "Updated to 0.3.4"; then nothing |
| `going back a build shows nothing` | Seen 14, `appBuild` 13 | No row; seen stays 14 |
| `the row sits between the week and the money` | Clock `DateTime(2026, 11, 10, 12)`, a budget set, seen 13 | Top of `HomeWeekStrip` < `HomeUpdateRow` < `HomeMoneyLine` |
| `the row shows on a wide screen` | 1280x900, seen 13 | Row found |
| `the first intro counts as caught up` | Existing notes, no flow key, no seen key; Skip | Seen is 14; no row |
| `Settings has What’s new and the version` | Open Settings | Both found; What’s new opens the sheet |

**Acceptance**
- `flutter analyze` is clean and the full `flutter test` run passes. This is the first run that covers items 1 and 2 through Home.
- `git diff` on the three seed files shows one added line each on top of the user's own changes, and `home_screen.dart` has no formatting-only hunks.
- Web build at 360x640 and 1280x900: walk the three pages, skip, clear examples and undo, replay from Settings, open What’s new.
- On a phone, which tests can't cover: voice off → Type instead; ₱ drawn in Roboto; launch from the voice tile with an update row pending.

---

## Risks

| Risk | Handling |
|---|---|
| Items 1 and 2 aren't exercised through Home until item 3 | The full run is item 3's acceptance; hold the audit until then |
| Everyone on build 13 without a record sees "Updated to 0.3.4" once | As decided (E) |
| Release bump forgotten in one place | `app_version_test` fails and says what to change |
| Every test file now also compiles `home_screen.dart` through the test config | Slightly slower runs; accepted, to keep the `HomeScreen.clock` pattern |
| The list that survives keeps its starter id, so a later task of the user's named exactly "Plan the weekend" would count as an example | Rare; only one matching line goes, and Clear examples has Undo |
| `VoiceMemo.isSupported()` is true on every Android phone, so one without offline speech still reads "Hold + …" | "Type instead" covers it |
| Payday choices in the Settings sheet become slightly taller | Needed for 44 px targets; text and behaviour are the same |

## Open questions, with the default planned for

1. **"Everything stays on this device."** Android's automatic backup can copy app data to the user's Google account (X1). Default: keep the claim, as the app makes it today.
2. **Title of a surviving example list.** Default: it stays "Try these"; renaming it silently would be worse.
3. **Emptying the budget on a replay.** Default: it removes the budget, because the user changed the field.
4. **Desktop has no typed capture (X4).** Default: the texts that point to typing say "On a phone"; adding capture there is outside this work.
5. **`docs/VISUAL-IDENTITY.md` section 7** describes the locked Home order without the update row. No builder edits it, since it has the user's uncommitted changes. Suggest one sentence to the user.

### Critical Files for Implementation
- c:\Users\shahe\personal-projects\typed\lib\screens\home_screen.dart
- c:\Users\shahe\personal-projects\typed\lib\screens\onboarding_screen.dart
- c:\Users\shahe\personal-projects\typed\lib\widgets\payday_sheets.dart
- c:\Users\shahe\personal-projects\typed\lib\widgets\voice_memo_sheet.dart
- c:\Users\shahe\personal-projects\typed\lib\utils\onboarding.dart

---

## After the audit (25 December 2026)

The Opus audit confirmed eight defects in the built plan and suspected a ninth, which turned out to be real. All are fixed, so where the text above disagrees with this list, this list is right:

1. `ReleaseItem.phoneOnly` hides Android-only notes on web and desktop.
2. "Typing moved from Home to +, then Task" belongs to 0.3.4, not 0.3.5. The first 0.3.5 item is now "A task and a spend in one line".
3. At 1024 px and wider there is no + button, so the first example task is left out (`capture`).
4. Next does nothing while a page is sliding, so a double tap no longer skips the budget page.
5. "Get started" refuses a budget that is not an amount, such as 0. Skip still closes at once.
6. A replay sets a new budget in the same currency Settings would use.
7. A first day stored by a clock that was ahead is rewritten with today.
8. `withoutExamples` nests steps with `checklistSubtasks`, as Home does.
9. Undo after "Examples cleared" keeps formatting added in the meantime.
