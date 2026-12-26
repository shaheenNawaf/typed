# Money lines the app gets wrong

**Written 25 December 2026, for a fresh chat that will fix this.** Everything here was run against the code on that date. No app code has been changed yet.

## Summary

Typed turns a spoken or typed line ("grab 180, lunch 250") into money entries using written rules, with no AI model involved. Those rules get many everyday Taglish lines wrong. Out of 98 lines tested, **37 came out right and 61 did not**:

| What goes wrong | Lines | Example | Result today |
|---|---|---|---|
| Income saved as an expense | 19 | `sahod 15000` | ₱15,000 **expense** |
| Nothing is saved as money | 23 | `gumastos ako ng 250 sa lunch` | No entry |
| One of the amounts disappears | 7 | `grab 180 lunch 250` | Only ₱250 |
| Right amount, untidy name | 6 | `bumili ako ng kape 160` | Named "Bumili ako ng kape" |
| Wrong category or name | 3 | `₱180 grab ₱250 lunch` | ₱180 has no name |
| Money that isn't money | 3 | `sahod sa 15` (payday on the 15th) | ₱15 expense |

These 98 lines were chosen to look for problems, so this is not the failure rate a normal user would see. A smaller second set found two more bugs: "lunch two fifty" is saved as **₱52**, and "7-eleven 120" adds an extra **₱11** expense.

**Why it matters:** the "₱ a day" card adds up expenses only. A ₱15,000 payday saved as an expense counts as ₱15,000 spent. With a budget set, that can push the card to ₱0 a day. The launch videos also invite people to talk to the app this way. The line in the money ad ("Paid 180 for Grab, then lunch 250, then kape 140") saves correctly, but close variations of it do not.

## Current state

| Version | "sahod" as income | "grab 180 then lunch 250" | "grab 180 lunch 250" |
|---|---|---|---|
| Released beta, `v0.3.4-beta.1` | Wrong | Wrong: drops ₱180 | Wrong |
| Branch `rich-notes`, committed (`c570c33`) | Wrong | Right, since commit `f3963c6` | Wrong |
| Working files, 25 December | Wrong | Right | Wrong |

- An earlier chat said the "then" fix was uncommitted. That was wrong: it is committed on `rich-notes`, but has not been released.
- The working files also have uncommitted changes in `spend_parser.dart` (debts such as "utang ni Jon 500" are no longer spending, and "250 at 1pm" is handled). Keep them.
- The typing screen (`type_sheet.dart`, `typed_capture.dart`) is uncommitted and not in the beta.

## How a line becomes money

1. `cleanSpeech` in [speech_cleanup.dart](../lib/voice/speech_cleanup.dart) removes "um", "hey" and similar.
2. `shapeVoiceMemo` in [voice_shaper.dart](../lib/voice/voice_shaper.dart) splits the text into clauses with `_clauses`, using `_joins` and `_moneyStart`. Each clause is then a task, money or a note.
3. `parseSpends` in [spend_parser.dart](../lib/voice/spend_parser.dart) finds the amounts in one clause, decides income or expense, and picks a name and category.
4. `guessCapture` in [typed_capture.dart](../lib/voice/typed_capture.dart) does the same for typed lines. It calls `shapeVoiceMemo`, so most fixes cover both.
5. `_logVoiceSpends` in [home_screen.dart](../lib/screens/home_screen.dart) saves the entries. It trusts the type and category it is given.

**Test through `shapeVoiceMemo` and `guessCapture`, not `parseSpends` alone.** Calling `parseSpends` directly on a full sentence skips step 2 and reports bugs the app doesn't have.

The optional voice model does not help here. [llm_shaper.dart](../lib/voice/llm_shaper.dart) leaves all money to these rules.

**What the user can do about it today:** after a voice memo, the review screen lets them tap the icon to switch between expense and income. The typing screen shows the cards but has no such switch, so a wrong typed entry can only be undone or edited later in Finance.

## The bugs and their causes

I tested these causes with a rough fix in a throwaway copy. It took the 98 lines from 37 right to 92, and the 95 existing tests I ran there still passed. It also broke some lines that work today, listed under "Traps", so it should not be reused as is.

### 1. Payday and other income saved as an expense

**Cause:** `_incomeVerb` in `spend_parser.dart` knows "sweldo", "salary" and "got paid", but not "sahod", "sumahod", "suweldo", "payday", "13th month", "aginaldo", "benta", "naibenta", "kinita", "natanggap", "nakatanggap", "binigyan ako", "binayaran ako" or "bigay ni". Anything it doesn't know is an expense. A second, smaller pattern inside `parseSpends` decides between the categories Salary and Income, and needs the salary words too.

**Fix:** add the words to both patterns.

**Watch for:**
- **Direction.** "binigyan **ako** ni mama 500" is income, but "binigyan **ko** si mama 500" is spending. Match the whole phrase, not just the verb.
- **Dates.** "sahod sa 15" and "sahod na sa 30" mean payday is on that day. Neither should save money.

### 2. "grab 180 lunch 250" loses the ₱180

**Cause:** "grab" is in the `_quantity` list, so "grab 180 lunch" is read like "grab 12 eggs": 180 is taken as a count and skipped. "180 grab 250 lunch" loses the ₱250 the same way. "kape 160 lunch 250" works because "kape" isn't on the list.

"Grab" is both the ride app and an English verb, so taking it off the list would break "grab 12 eggs". In the rough fix, "grab" plus 40 or more counted as a fare when another amount followed. That fixed the ride lines but broke "grab 180 chairs and 20 tables" and "grab 100 cups 250". One option is to also check whether the next words are something you'd pay for separately.

### 3. Three or more items without pauses save nothing

**Cause:** with no currency sign or spending word, `parseSpends` accepts bare numbers only when the whole clause is five words or fewer (`words.length <= 5`). "kape 160 lunch 250 jeep 13" has six.

This matters most for voice, because speech recognition often leaves out commas.

**Fix:** judge the length per item instead of for the whole clause. Require a familiar item or category word, because the simple version turned "flight 512 gate 14 seat 22" into three expenses.

### 4. Tagalog spending sentences are ignored

**Cause:** `_spendVerb` has "bayad" and "gastos", but not "gumastos", "nagastos", "ginastos", "bumili", "binili", "nagbayad", "binayaran", "kumain", or forms such as "nag-grocery" and "nagpaload". Without a known verb or a currency (₱, pesos), only lines of five words or fewer are accepted.

**Fix:** add the verbs to `_spendVerb`, and the past-tense ones to `_spentWord`.

**Watch for:** once "bumili" is a spending verb, "bumili ako ng 12 na itlog" (12 eggs) becomes ₱12. `_quantity` only knows English verbs, so it needs the Tagalog ones too.

### 5. Untidy names

**Cause:** `_noise` and `_edge` only remove English filler, so names keep "ako", "ko", "ng", "sa", "para", "yung" and the verb. "250 sa lunch" is named "Sa lunch".

**Fix:** add the Tagalog particles to `_edge` and the spending verbs to `_noise`.

### 6. Some joining words and number formats don't split a line

**Causes:**
- `_joins` knows "tapos" and "pagkatapos", but not "tas" or "saka".
- `_separator` in `spend_parser.dart` doesn't know "tapos" at all.
- `_moneyStart` needs an amount to start with two digits, so "groceries 1,200" and "groceries 1.5k" don't count as a new item.
- `_moneyStart` also expects the thing before the amount, so "tapos ₱250 lunch" and "tapos 250 sa lunch" don't split.
- When the amount comes first ("₱180 grab ₱250 lunch"), `_boundary` splits right after the first amount and gives "grab" to the wrong one.

**Watch for:** don't add "at" as a joining word. It means "and" in Tagalog but "at" in English, and "lunch 250 at jollibee" works today.

### 7. Spoken numbers add up wrongly

**Cause:** `wordsToDigits` adds the parts together, so "two fifty" is 2 + 50 = 52 and "one eighty" is 81.

**Fix:** a single digit followed by a ten or a teen means hundreds. Reset after "hundred" and "thousand": my first attempt turned "two hundred fifty" into 20050, and an existing test caught it.

**Not confirmed:** how often the phone writes these as words instead of digits. Tagalog number words ("dalawang daan", "bente", "sandaan") aren't understood either. Check on a real phone before spending time on those; the tests leave them out.

### 8. "7-eleven 120" adds an extra ₱11

**Cause:** `wordsToDigits` turns "eleven" into 11, which is then read as an amount. "seven eleven" becomes ₱18.

**Fix:** protect the store name before converting number words.

### 9. Wrong names flash while someone is still talking

**Cause:** the listening screen redraws its cards from `shapeVoiceMemo` after every word:

| Heard so far | Card shown |
|---|---|
| "spent 180 for" | For, ₱180 |
| "spent 180 for grab then lunch" | Grab then lunch, ₱180 |
| "remind me to pay meralco bukas, tapos" | Task: "Pay meralco , tapos" |

`_edge` can't remove a joining word when it is the only word left, and a new item isn't split off until its amount is heard. The final result is right, but it looks broken, and it is visible in several launch videos.

**Fix:** drop a leftover joining word, and hide the words after "then" or "tapos" until their amount arrives. This applies to task names too.

## Decisions for the owner

The tests use the suggested answer where they cover it. Lines marked * were left out of the tests until decided.

| Question | Suggested answer |
|---|---|
| Is "13th month" Salary or Income? | Salary |
| "bonus 5000" and "allowance 2000" * | Income, unless it names who it's for ("allowance ni Joy", "bonus ng staff") |
| "baon 200" * | Expense. A student may mean income, so the switch matters |
| Money sent to family ("nagpadala ako kay mama ng 1000", "nag gcash ako kay mama 1000") | Expense, in Padala |
| "withdraw 2000", "nag deposit ako 5000" * | Not spending. Both are saved as expenses today |
| Add an income/expense switch to the typing screen? | Yes, to match voice review |

## Traps: lines a quick fix will break

| Line | Must stay |
|---|---|
| `flight 512 gate 14 seat 22` | No money |
| `room 204 building 12 floor 15` | No money |
| `bumili ako ng 12 na itlog` | No money (12 eggs) |
| `grab 180 chairs and 20 tables` | No money |
| `grab 100 cups 250` | ₱250 only |
| `grab 12 eggs 96` | ₱96 only |
| `binigyan ko si mama 500` | Expense |
| `babayaran ko si joy 500 bukas` | No money yet |
| `hindi ko pa nabayaran meralco 2500` | No money yet |
| `lunch 250 at jollibee` | One ₱250 entry |

The rough fix broke the first five.

## Suggested order

1. Add the tests from the end of this report and confirm the numbers match: **50 pass, 65 fail**.
2. Bug 1 (income). It does the most damage and is the simplest.
3. Bugs 2, 3 and 6 together. They all concern splitting a line into items.
4. Bugs 4 and 5 together. They need the same word lists.
5. Bugs 7 and 8 (number words).
6. Bug 9 (names while talking).
7. Update [voice_highlight.dart](../lib/voice/voice_highlight.dart). It has its own copy of the money rules, so "gumastos ako ng 250 sa lunch" would save correctly but not light up green.

## Done when

- All the tests at the end of this report pass, and so does the full existing suite.
- The word lists cover words, not whole test sentences. Try at least ten new lines that aren't in this report.
- Money lights up in the same places it is saved.
- It has been tried on a phone or emulator: speak and type "sahod 15000", "grab 180 lunch 250" and "gumastos ako ng 250 sa lunch". Check the saved entries and the "₱ a day" card.

## Rules for working in this project

- **Don't commit or push unless the owner asks.** Never use `git add -A`: there are local deletions in `tools/voice_model` that must not be staged.
- **Other work is in progress.** Many files under `lib/` and `test/` have uncommitted changes, some from other chats. Check `git status` first, change only what this needs, and don't revert or reformat the rest. Don't run the formatter on `home_screen.dart`.
- **Keep the rules instant and offline.** No model and no network.
- **When unsure, save a note.** It keeps the words. A wrong amount is worse than a missing one.
- Lines already saved wrongly won't fix themselves. The owner may want to look through Finance for "Sahod" entries marked as expenses.

Tests to run, from the project folder (143 passed on 25 December):

```
flutter test test/spend_parser_test.dart test/voice_shaper_test.dart test/typed_capture_test.dart test/speech_cleanup_test.dart test/voice_highlight_test.dart test/when_parser_test.dart
flutter test test/voice_memo_test.dart test/capture_example_test.dart test/llm_shaper_test.dart test/voice_type_instead_test.dart
```

**Not tested for this report:** real speech on a real phone, and the full test suite. The lines were fed in as text.

## Every line that failed

Results from the working files on 25 December, through `shapeVoiceMemo`.

### Income saved as an expense (19)

| Line | Today | Should be |
|---|---|---|
| `sahod 15000` | ₱15000 expense, Other, "Sahod" | ₱15000 income, Salary |
| `sahod ko 15000` | ₱15000 expense, Other, "Sahod ko" | ₱15000 income, Salary |
| `sumahod na ako 15000` | ₱15000 expense, Other, "Sumahod na ako" | ₱15000 income, Salary |
| `natanggap ko sahod 15000` | ₱15000 expense, Other, "Natanggap ko sahod" | ₱15000 income, Salary |
| `suweldo 15000` | ₱15000 expense, Other, "Suweldo" | ₱15000 income, Salary |
| `sahod 15k` | ₱15000 expense, Other, "Sahod" | ₱15000 income, Salary |
| `payday 15000` | ₱15000 expense, Other, "Payday" | ₱15000 income, Salary |
| `13th month 12000` | ₱12000 expense, Other, "13th month" | ₱12000 income, Salary |
| `13th month pay 12000` | ₱12000 expense, Other, "13th month" | ₱12000 income, Salary |
| `bonus 5000` | ₱5000 expense, Other, "Bonus" | ₱5000 income, Income |
| `christmas bonus 5000` | ₱5000 expense, Other, "Christmas bonus" | ₱5000 income, Income |
| `allowance 2000` | ₱2000 expense, Other, "Allowance" | ₱2000 income, Income |
| `binigyan ako ni mama 500` | ₱500 expense, Other, "Binigyan ako ni mama" | ₱500 income, Income |
| `bigay ni mama 500` | ₱500 expense, Other, "Bigay ni mama" | ₱500 income, Income |
| `binayaran ako ni joy 500` | ₱500 expense, Other, "Binayaran ako ni joy" | ₱500 income, Income |
| `benta 300` | ₱300 expense, Other, "Benta" | ₱300 income, Income |
| `naibenta ko yung sapatos 800` | ₱800 expense, Other, "Naibenta ko yung sapatos" | ₱800 income, Income |
| `kinita ko 1200 sa raket` | ₱1200 expense, Other, "Kinita ko sa raket" | ₱1200 income, Income |
| `aginaldo 500` | ₱500 expense, Other, "Aginaldo" | ₱500 income, Income |

### An amount disappears (7)

| Line | Today | Should be |
|---|---|---|
| `grab 180 lunch 250` | ₱250 expense, Food, "Grab lunch" | ₱180 expense, Transport **+** ₱250 expense, Food |
| `180 grab 250 lunch` | ₱180 expense, Food, "Grab lunch" | ₱180 expense, Transport **+** ₱250 expense, Food |
| `grab 180 tas lunch 250` | ₱250 expense, Food, "Grab tas lunch" | ₱180 expense, Transport **+** ₱250 expense, Food |
| `grab 180 saka lunch 250` | ₱250 expense, Food, "Grab saka lunch" | ₱180 expense, Transport **+** ₱250 expense, Food |
| `grab 180 then groceries 1,200` | ₱1200 expense, Groceries, "Grab then groceries" | ₱180 expense, Transport **+** ₱1200 expense, Groceries |
| `grab 180 tapos groceries 1.5k` | ₱1500 expense, Groceries, "Grab tapos groceries" | ₱180 expense, Transport **+** ₱1500 expense, Groceries |
| `grab 180 tapos ₱250 lunch` | ₱250 expense, Food, "Grab tapos lunch" | ₱180 expense, Transport **+** ₱250 expense, Food |

### Nothing saved as money (23)

| Line | Should be |
|---|---|
| `nakuha ko na sahod ko 15000` | ₱15000 income, Salary |
| `nakatanggap ako ng 1000 kay tita` | ₱1000 income, Income |
| `grab 180 lunch 250 kape 160` | ₱180 expense, Transport **+** ₱250 expense, Food **+** ₱160 expense, Food |
| `kape 160 grab 180 lunch 250` | ₱160 expense, Food **+** ₱180 expense, Transport **+** ₱250 expense, Food |
| `kape 160 lunch 250 jeep 13` | ₱160 expense, Food **+** ₱250 expense, Food **+** ₱13 expense, Pamasahe |
| `lunch 250 pamasahe 26 kape 160 load 100` | ₱250 expense, Food **+** ₱26 expense, Pamasahe **+** ₱160 expense, Food **+** ₱100 expense, Load |
| `lunch sa jollibee 250 grab pauwi 180` | ₱250 expense, Food **+** ₱180 expense, Transport |
| `gumastos ako ng 250 sa lunch` | ₱250 expense, Food, "Lunch" |
| `nagastos ko 250 sa lunch kanina` | ₱250 expense, Food, "Lunch" |
| `gumastos ako ng 180 sa grab tapos 250 sa lunch` | ₱180 expense, Transport, "Grab" **+** ₱250 expense, Food, "Lunch" |
| `bumili ako ng kape sa starbucks 160` | ₱160 expense, Food |
| `bumili ako ng gatas at tinapay 180` | ₱180 expense, Other |
| `binili ko yung sapatos 1500 sa shopee` | ₱1500 expense, Shopping |
| `nagbayad ako ng 2500 sa meralco` | ₱2500 expense, Kuryente, "Meralco" |
| `binayaran ko yung meralco 2500 kanina` | ₱2500 expense, Kuryente, "Meralco" |
| `nag lunch kami sa jollibee kanina 250` | ₱250 expense, Food |
| `kumain kami sa jollibee kanina 450` | ₱450 expense, Food |
| `nag grocery ako kanina sa puregold 1200` | ₱1200 expense, Groceries |
| `nagpadala ako kay mama ng 1000` | ₱1000 expense, Padala |
| `nag gcash ako kay mama 1000` | ₱1000 expense, Padala |
| `dalawang daan sa lunch` | ₱200 expense, Food |
| `had lunch with joy at jollibee 250` | ₱250 expense, Food |
| `took a grab to the office 180` | ₱180 expense, Transport |

### Wrong category or name (3)

| Line | Today | Should be |
|---|---|---|
| `₱180 grab ₱250 lunch` | ₱180 expense, Other, "" **+** ₱250 expense, Food, "Grab lunch" | ₱180 expense, Transport **+** ₱250 expense, Food |
| `spent 180 on grab tapos 250 sa lunch` | ₱180 expense, Other, "" **+** ₱250 expense, Food, "Grab tapos sa lunch" | ₱180 expense, Transport **+** ₱250 expense, Food |
| `nagpaload ako 100` | ₱100 expense, Other, "Nagpaload ako" | ₱100 expense, Load |

### Untidy name (6)

| Line | Today | Should be |
|---|---|---|
| `gastos ko 250 sa lunch` | ₱250 expense, Food, "Gastos ko sa lunch" | ₱250 expense, Food, "Lunch" |
| `bumili ako ng kape 160` | ₱160 expense, Food, "Bumili ako ng kape" | ₱160 expense, Food, "Kape" |
| `nagbayad ako ng meralco 2500` | ₱2500 expense, Kuryente, "Nagbayad ako ng meralco" | ₱2500 expense, Kuryente, "Meralco" |
| `250 sa lunch` | ₱250 expense, Food, "Sa lunch" | ₱250 expense, Food, "Lunch" |
| `250 para sa lunch` | ₱250 expense, Food, "Para sa lunch" | ₱250 expense, Food, "Lunch" |
| `lunch ko kanina 250` | ₱250 expense, Food, "Lunch ko" | ₱250 expense, Food, "Lunch" |

### Money that isn't money (3)

| Line | Today | Should be |
|---|---|---|
| `bus 21 leaves at 5` | ₱21 expense, Transport, "Bus leaves" | nothing |
| `sahod sa 15` | ₱15 expense, Other, "Sahod sa" | nothing |
| `sahod na sa 30` | ₱30 expense, Other, "Sahod na sa" | nothing |

## Test file

Save as `test/money_lines_test.dart`. It covers 114 lines, each checked for both voice and typing, plus one test for half-said sentences. `?` means the category is not checked.

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:typed/voice/typed_capture.dart';
import 'package:typed/voice/voice_shaper.dart';

/// Everyday money lines, as spoken or typed. Expected value per entry:
/// 'amount type category Note'; '?' skips the category, no note skips the
/// name, [] means no money at all.
final _now = DateTime(2026, 12, 22, 9);

const _lines = <String, Map<String, List<String>>>{
  'income': {
    'sahod 15000': ['15000 income Salary'],
    'sahod ko 15000': ['15000 income Salary'],
    'sumahod na ako 15000': ['15000 income Salary'],
    'nakuha ko na sahod ko 15000': ['15000 income Salary'],
    'natanggap ko sahod 15000': ['15000 income Salary'],
    'pumasok na yung sweldo 15000': ['15000 income Salary'],
    'sweldo 15000': ['15000 income Salary'],
    'suweldo 15000': ['15000 income Salary'],
    'sahod 15k': ['15000 income Salary'],
    'payday 15000': ['15000 income Salary'],
    'salary 15000': ['15000 income Salary'],
    'got paid 15000': ['15000 income Income'],
    '13th month 12000': ['12000 income Salary'],
    '13th month pay 12000': ['12000 income Salary'],
    'binigyan ako ni mama 500': ['500 income Income'],
    'bigay ni mama 500': ['500 income Income'],
    'nakatanggap ako ng 1000 kay tita': ['1000 income Income'],
    'binayaran ako ni joy 500': ['500 income Income'],
    'benta 300': ['300 income Income'],
    'naibenta ko yung sapatos 800': ['800 income Income'],
    'kinita ko 1200 sa raket': ['1200 income Income'],
    'aginaldo 500': ['500 income Income'],
    'cashback 50': ['50 income Income'],
    'refund 300 sa shopee': ['300 income Income'],
  },
  'run-on': {
    'grab 180 lunch 250': ['180 expense Transport', '250 expense Food'],
    'lunch 250 grab 180': ['250 expense Food', '180 expense Transport'],
    'kape 160 lunch 250': ['160 expense Food', '250 expense Food'],
    'grab 180 lunch 250 kape 160': ['180 expense Transport', '250 expense Food', '160 expense Food'],
    'kape 160 grab 180 lunch 250': ['160 expense Food', '180 expense Transport', '250 expense Food'],
    'kape 160 lunch 250 jeep 13': ['160 expense Food', '250 expense Food', '13 expense Pamasahe'],
    'lunch 250 pamasahe 26 kape 160 load 100': ['250 expense Food', '26 expense Pamasahe', '160 expense Food', '100 expense Load'],
    'lunch sa jollibee 250 grab pauwi 180': ['250 expense Food', '180 expense Transport'],
    '₱180 grab ₱250 lunch': ['180 expense Transport', '250 expense Food'],
    '180 grab 250 lunch': ['180 expense Transport', '250 expense Food'],
    'grab 180 pesos lunch 250 pesos': ['180 expense Transport', '250 expense Food'],
  },
  'joined': {
    'grab 180 then lunch 250': ['180 expense Transport', '250 expense Food'],
    'grab 180 tapos lunch 250': ['180 expense Transport', '250 expense Food'],
    'grab 180 tas lunch 250': ['180 expense Transport', '250 expense Food'],
    'grab 180 at lunch 250': ['180 expense Transport', '250 expense Food'],
    'grab 180 saka lunch 250': ['180 expense Transport', '250 expense Food'],
    'grab 180 and lunch 250': ['180 expense Transport', '250 expense Food'],
    'grab 180, lunch 250': ['180 expense Transport', '250 expense Food'],
    'grab 180 then lunch 250 then kape 160': ['180 expense Transport', '250 expense Food', '160 expense Food'],
    'grab 180 then groceries 1,200': ['180 expense Transport', '1200 expense Groceries'],
    'grab 180 tapos groceries 1.5k': ['180 expense Transport', '1500 expense Groceries'],
    'grab 180 tapos ₱250 lunch': ['180 expense Transport', '250 expense Food'],
    'jeep 13 tapos jeep 13': ['13 expense Pamasahe', '13 expense Pamasahe'],
    'spent 180 on grab tapos 250 sa lunch': ['180 expense Transport', '250 expense Food'],
  },
  'tagalog': {
    'gumastos ako ng 250 sa lunch': ['250 expense Food Lunch'],
    'gumastos ako ng 250': ['250 expense Other'],
    'gastos ko 250 sa lunch': ['250 expense Food Lunch'],
    'nagastos ko 250 sa lunch kanina': ['250 expense Food Lunch'],
    'gumastos ako ng 180 sa grab tapos 250 sa lunch': ['180 expense Transport Grab', '250 expense Food Lunch'],
    'bumili ako ng kape 160': ['160 expense Food Kape'],
    'bumili ako ng kape sa starbucks 160': ['160 expense Food'],
    'bumili ako ng gatas at tinapay 180': ['180 expense Other'],
    'binili ko yung sapatos 1500 sa shopee': ['1500 expense Shopping'],
    'nagbayad ako ng meralco 2500': ['2500 expense Kuryente Meralco'],
    'nagbayad ako ng 2500 sa meralco': ['2500 expense Kuryente Meralco'],
    'binayaran ko yung meralco 2500 kanina': ['2500 expense Kuryente Meralco'],
    'nag grab ako 180': ['180 expense Transport'],
    'nag lunch ako 250': ['250 expense Food'],
    'nag lunch kami sa jollibee kanina 250': ['250 expense Food'],
    'kumain kami sa jollibee kanina 450': ['450 expense Food'],
    '250 sa lunch': ['250 expense Food Lunch'],
    '250 para sa lunch': ['250 expense Food Lunch'],
    'lunch ko kanina 250': ['250 expense Food Lunch'],
    'nagpa gas ako 500': ['500 expense Transport'],
    'nagpaload ako 100': ['100 expense Load'],
    'nag grocery ako kanina sa puregold 1200': ['1200 expense Groceries'],
    'nagpadala ako kay mama ng 1000': ['1000 expense Padala'],
    'nag gcash ako kay mama 1000': ['1000 expense Padala'],
  },
  'english': {
    'spent 250 on lunch at Jollibee': ['250 expense Food Lunch at Jollibee'],
    'I got lunch at jollibee for 250 pesos': ['250 expense Food'],
    'had lunch with joy at jollibee 250': ['250 expense Food'],
    'coffee this morning was 160': ['160 expense Food'],
    'grab home 180': ['180 expense Transport'],
    'took a grab to the office 180': ['180 expense Transport'],
  },
  'notmoney': {
    'buy 12 eggs': [],
    'grab 12 eggs': [],
    'grab 2 coffees': [],
    'grab 10 chairs for the event': [],
    'get 24 bottles of water': [],
    'order 15 burgers for the team': [],
    'utang ni joy 500': [],
    'meet at 10': [],
    'bus 21 leaves at 5': [],
    'sahod sa 15': [],
    'sahod na sa 30': [],
    'sahod on the 15th': [],
    'kailangan ko ng 500 para sa baon': [],
    'room 204': [],
    'remind me to pay meralco 2500': [],
  },
  'names-with-numbers': {
    '7-eleven 120': ['120 expense ?'],
    '7 eleven 120': ['120 expense ?'],
    'seven eleven 120': ['120 expense ?'],
  },
  'number-words': {
    'grab one eighty': ['180 expense Transport Grab'],
    'lunch two fifty': ['250 expense Food Lunch'],
    'one twenty five for kape': ['125 expense Food Kape'],
    'lunch two hundred fifty': ['250 expense Food Lunch'],
    'fifteen hundred for groceries': ['1500 expense Groceries Groceries'],
  },
  'traps': {
    'flight 512 gate 14 seat 22': [],
    'room 204 building 12 floor 15': [],
    'bumili ako ng 12 na itlog': [],
    'bumili ng 12 na itlog': [],
    'grab 180 chairs and 20 tables': [],
    'grab 12 eggs 96': ['96 expense ?'],
    'grab 100 cups 250': ['250 expense ?'],
    'babayaran ko si joy 500 bukas': [],
    'hindi ko pa nabayaran meralco 2500': [],
    'budget ko 500 sa lunch': [],
    'lunch 250 at jollibee': ['250 expense Food'],
    'binigyan ko si mama 500': ['500 expense ?'],
    'pinadalhan ko si mama 2000': ['2000 expense ?'],
  },
};

void main() {
  _lines.forEach((group_, lines) {
    group(group_, () {
      lines.forEach((line, want) {
        test('"$line"', () {
          final got = shapeVoiceMemo(line, now: _now).spends;
          expect(got.map((s) => s.amount), want.map((w) => w.split(' ')[0]));
          for (var i = 0; i < want.length; i++) {
            final w = want[i].split(' ');
            expect(got[i].type, w[1], reason: 'type');
            if (w[2] != '?') expect(got[i].category, w[2], reason: 'category');
            if (w.length > 3) {
              expect(got[i].note, w.sublist(3).join(' '), reason: 'name');
            }
          }
          // Typing must agree with voice.
          final typed = guessCapture(line, now: _now);
          final logs = typed.kind == CaptureKind.money ||
              typed.kind == CaptureKind.both;
          expect(logs, want.isNotEmpty, reason: 'typed as ${typed.kind.name}');
        });
      });
    });
  });

  // While someone is still talking, no card may be named after a joining
  // word ("For") or run two things together ("Grab then lunch").
  test('half-said sentences never show a wrong name', () {
    const joins = r'(?:for|on|then|tapos|tas|and|also|sa|ng)';
    final bad = RegExp('^$joins\$|\\s$joins\$|\\b(?:then|tapos|tas)\\b',
        caseSensitive: false);
    for (final said in [
      'spent 180 for grab then lunch 250 then kape 160',
      'gumastos ako ng 180 sa grab tapos 250 sa lunch',
      'remind me to pay meralco bukas, tapos grab 180',
    ]) {
      final words = said.split(' ');
      for (var i = 1; i <= words.length; i++) {
        final heard = words.take(i).join(' ');
        final d = shapeVoiceMemo(heard, now: _now);
        for (final name in [
          ...d.spends.map((s) => s.note),
          ...d.tasks.map((t) => t.text),
        ]) {
          expect(bad.hasMatch(name), isFalse, reason: '"$heard" → "$name"');
        }
      }
    }
  });
}
```
