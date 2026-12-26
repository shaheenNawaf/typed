/// Money said out loud: "spent 250 on lunch", "grab 180", "gumastos ako ng
/// 250 sa lunch", "sahod 15000", "withdraw 2000". Plain rules, no model:
/// amounts are the one thing speech recognisers reliably write as digits.
class VoiceSpend {
  /// The amount as spoken, in major units ("250", "1200.50"); the app turns
  /// it into minor units in the destination's currency.
  final String amount;

  /// Short description: "Lunch at Jollibee".
  final String note;

  /// One of the finance categories (see kDefaultCategories).
  final String category;

  /// "expense", "income" or "transfer" (money moved between the user's own
  /// places: neither spent nor earned).
  final String type;

  const VoiceSpend({
    required this.amount,
    required this.note,
    required this.category,
    this.type = 'expense',
  });

  VoiceSpend copyWith({String? amount, String? note, String? category}) =>
      VoiceSpend(
        amount: amount ?? this.amount,
        note: note ?? this.note,
        category: category ?? this.category,
        type: type,
      );

  /// The same money as another [type], filed where that type belongs.
  VoiceSpend switchedTo(String type) => VoiceSpend(
    amount: amount,
    note: note,
    category: categoryForType(note, type),
    type: type,
  );
}

// ── amounts ───────────────────────────────────────────────────────────────

RegExp _re(String pattern) => RegExp(pattern, caseSensitive: false);

final _amount = _re(
  // Not part of a clock time ("9:15") or a decimal.
  r"(?<![\w.:])(?:(?<pre>₱|php|p|\$|usd|us\$)\s?)?"
  r"(?<num>\d{1,3}(?:,\d{3})+(?:\.\d{1,2})?|\d+(?:\.\d{1,2})?)"
  r"(?<k>k\b)?"
  r"(?:\s?(?<post>pesos?|php|bucks|dollars?|usd))?(?![\w])",
);

/// Words that make a number a time, a date or a count, not money.
final _notMoneyAfter = _re(
  r"^\s*(?:(?:am|pm|a\.m|p\.m|o'?clock|minutes?|mins?|hours?|hrs?|days?|nights?|weeks?|months?|years?|kids?|adults?|pax|persons?|guests?|times|percent|st|nd|rd|th|kilos?|kg|km|people|items?|pieces?|pcs"
  r"|minuto|oras|araw|buwan|taon|taong|anyos|beses|tao|katao|kilong|piraso|pirasong"
  // "bus 21 leaves at 5"; "98 to 95" is a score or a range.
  r"|to\s+\d+|leaves?|leaving|arrives?|arriving|departs?|departing)\b(?!-)|%)",
);
final _notMoneyBefore = _re(
  r"(?:\bat|\bby|\bbefore|\bafter|\buntil|\bon\s+the|\bthe|\bin|\bchapter|\bpage|\broom|\bnumber|\bno\.?|\balas|\bpassword(?:\s+is)?|\bpin|\botp|\bcode|\d\s+to)\s*$",
);

/// "gate 14", "seat 22": the number names the thing.
final _label = _re(
  r"\b(?:gate|seat|building|bldg|floor|unit|table|terminal|platform|level|grade|batch|season|episode|version|exit|aisle|row|block|blk|lot|phase|section|channel|locker|route|size|plate)\s*$",
);

/// "sahod sa 15", "every 15", "december 12": a day of the month.
final _dayBefore = _re(
  r"\b(?:sa|on|every|tuwing|kada|january|jan|february|feb|march|mar|april|apr|may|june|jun|july|jul|august|aug|september|sept?|october|oct|november|nov|december|dec)\.?\s*$",
);

final _hourBefore = _re(
  r"\b(?:kumain|umalis|dumating|nag(?!bayad|bigay|padala)[-\s]?[a-z]+)\b(?:\s+\w+){0,4}\s+(?:ng|nang)\s*$",
);

// The Tagalog forms that say it already happened.
const _paidTagalog =
    r"gumastos|nagastos|ginastos|bumili|binili|nabili|nakabili|binilhan"
    r"|nagbayad|binayaran|nabayaran|nakabayad|ipinambayad|pinambayad"
    r"|nagpadala|pinadala|ipinadala|pinadalhan"
    r"|nagbigay|binigay|ibinigay|binigyan|umorder";

final _spendVerb = _re(
  r"\b(?:spent|spend|spending|paid|pay|bought|buy|cost|costs|was|for|on|worth|price|bayad|gastos|"
  '$_paidTagalog)\\b',
);

/// Said of going somewhere or having something: money only next to a
/// familiar thing ("had lunch with Joy 250", "nag grocery ako … 1200").
final _didVerb = _re(
  r"\b(?:had|ate|took|rode|drank|ordered|went|kumain|uminom|sumakay|nakuha|pumasok|dumating|nag(?:pa)?[-\s]?[a-z]+)\b",
);

const _pronouns =
    r"na|ko|ako|kami|tayo|namin|natin|siya|sya|niya|nya|sila|nila|po|lang|rin|din|ulit|pala|pa|muna";

final _quantity = _re(
  r"\b(?:buy|bought|get|grab|pick up|need|order|ordered)\s*$"
  // "bumili ako ng 12 itlog", "nagbigay si mama ng 12 regalo".
  r"|\b(?:bumili|bili|binili|nabili|kumuha|kumain|umorder|nagpadala|nagbigay|nag[-\s]?(?:order|send))\b"
  '(?:(?:\\s+(?:$_pronouns))*|(?:\\s+\\w+){0,4}\\s+(?:ng|nang))\\s*\$',
);
final _thingAfter = _re(
  r"^\s+(?!(?:on|for|at|in|from|with|and|then|plus|also|to|home|back|today|yesterday|pesos?|php|bucks|dollars?|usd"
  r"|tapos|tas|saka|pagkatapos|sa|kay|ni|na|yung|ang|lang|po|pala|kanina|kahapon|kagabi|ngayon|papunta|papuntang|pauwi|pabalik"
  // "bumili ako ng 100 load" is ₱100 of it.
  r"|worth|load|gas|gasolina|pamasahe)\b)[a-z]",
);

/// "12 na itlog": a count, whatever the verb. Not "250 na lang".
final _countAfter = _re(
  '^\\s+na\\s+(?!(?:$_pronouns|nga|yung|ang|sa|ng|si|kay|kanina|kahapon|agad|lahat|total|load|gas|gasolina|pamasahe)\\b)[a-z]',
);

/// "bought one for 450", "2 at 99 each": a count, the price comes next.
/// Not "250 at 1pm": that is a time.
final _priceNext = _re(
  r'^\s*(?:pcs?|pieces?|x)?\s*(?:for|at|@)\s*(?:₱|php|\$)?\s*\d+(?![\d:]|\s*[ap]\.?m\b)',
);

/// "grab" is also the ride. After a fare-sized amount a plain English
/// plural is still a count ("grab 180 chairs"); one thing ("grab 180 lunch
/// 250") is the next entry.
final _rideBefore = _re(r'\bgrab\s*$');
final _paidRide = _re(
  r'\d[\d,.]*k?\s*(?:pesos?|php)?\s+(?:(?:on|for|sa)\s+)?grab\s*$',
);
final _counted = _re(
  r'^(?:eggs|itlog|books|tickets|games|pandesal|tinapay|saging|baso|plato|bote|upuan)$',
);
final _plural = _re(r'^[a-z]+(?<![su])s$');
final _notPlural = _re(
  '^(?:$_things|jeans|pants|shorts|fries|meds|supplies|fees|toys|dues)\$',
);

final _notSpent = _re(
  r"\b(?:need|needs|needed|bring|prepare|save|saving|budget|owe|owes|borrow|lend|lent|ask(?:ed)? for|nakatipid|natipid|kailangan|dapat|balak|plano|gusto|sana|magkano|how much)\b",
);

/// Still to come, or it did not happen: "babayaran ko si Joy 500 bukas",
/// "hindi ko pa nabayaran", "magbayad ng 500".
final _notYet = _re(
  r"\b(?:babayaran|magbabayad|mababayaran|bibili|bibilhin|mabibili|gagastos|gagastusin|magagastos"
  r"|ibebenta|magbebenta|ibibigay|magbibigay|bibigyan|ipapadala|magpapadala|papadalhan"
  r"|matatanggap|makakatanggap|makukuha|sasahod|susweldo|susuweldo|kikita|iwi-?withdraw|idedeposit|bayaran|bilhin)\b"
  r"|\bmag[-\s]?(?:wi-?|de)?(?:bayad|withdraw|deposit|padala|bigay|grocery|load|transfer|cash)\b"
  r"|\b(?:will|gonna|going\s+to|about\s+to)\s+(?:pay|buy|spend|give|send|get|receive|withdraw|deposit)\b"
  r"|\b(?:didn'?t|haven'?t|hasn'?t|did\s+not|have\s+not|never)\s+(?:\w+\s+)?(?:pay|paid|buy|bought|spend|spent|get|got|receive|received)\b"
  r"|\bwala\s+pa(?:ng)?\b"
  '|\\b(?:hindi|di)\\s+(?:(?:$_pronouns)\\s+)*(?:pa\\b|(?:$_paidTagalog|nag\\w*)\\b)',
);
final _unpaid = _re(
  r"\bunpaid\b|\b(?:hindi|di|wala)\s+pa(?:ng)?\s+(?:\w+\s+)?(?:bayad|nababayaran|nabayaran|nakakabayad)\b",
);

/// "utang ni Jon 500", "Jon owes me 500": a debt, not spending, unless it
/// is being paid off ("bayad utang 500").
final _debt = _re(
  r"\b(?:utang|inutang|pautang|hiram|hiniram|pinahiram|owes?|owed)\b",
);
final _debtPaid = _re(r"\b(?:paid|bayad|nagbayad|binayaran|bayaran)\b");
final _spentWord = _re(
  r"\b(?:spent|paid|bought|cost|costs|got paid|received|earned)\b",
);
final _spentTagalog = _re('\\b(?:$_paidTagalog)\\b');

// ── income ────────────────────────────────────────────────────────────────

/// Money that came to the speaker. Whole phrases, for the direction:
/// "binigyan ako" came in, "binigyan ko" went out.
final _incomeVerb = _re(
  r"\b(?:got paid|received|receive|earned|earn|income(?!\s+tax)|sold|refund(?:ed)?|cashback|reimbursed|reimbursement|won|nanalo|commission|komisyon|pension|ayuda|raket|sideline"
  r"|sumahod|sumweldo|sumuweldo"
  r"|natanggap|nakatanggap|tumanggap|kinita|kumita|kita\s+ko|nagbenta|nakabenta"
  r"|(?:benta|binenta|nabenta|naibenta)(?!\s+(?:(?:niya|nya|nila)\s+)?(?:sa\s+akin|sakin|saken))"
  r"|(?:binigyan|binayaran|pinadalhan|inabutan)\s+(?:(?:na|ulit|din|rin|niya|nya|nila|mo)\s+)*(?:ako|kami)"
  r"|(?:bigay|binigay|padala|pinadala)\s+(?:na\s+)?(?:ni|nina|nila|niya|nya)"
  // Not "bayad ni Papa sa meralco".
  '|bayad\\s+(?:na\\s+)?(?:ni|nina)\\b(?!.*\\b(?:$_things)\\b)'
  r"|(?:bigay|binigay|padala|pinadala|nagpadala|nagbigay|nagbayad|binalik)\s+(?:\w+\s+){0,4}?(?:sa\s+akin|sakin|saken|sa\s+amin|samin)"
  r"|(?:gave|sent|paid|handed|transferred)\s+me)\b",
);

const _salaryWords =
    r"salary(?!\s+(?:loan|deduction))|sahod|sweldo|suweldo|payday(?!\s+sale)|1[34]th\s+month|thirteenth\s+month";

/// Up to a day of the month: "sahod 15 and 30", not "sahod 15000 jeep 13".
final _paydayBefore = _re('\\b(?:$_salaryWords)\\b(?:\\D|\\b\\d{1,2}\\b)*\$');
const _giftWords =
    r"bonus(?!\s+(?:meal|pack|item|size))|allowance|aginaldo|pamasko";
final _salary = _re('\\b(?:$_salaryWords|sumahod|sumweldo|sumuweldo)\\b');
final _incomeNoun = _re('\\b(?:$_salaryWords|$_giftWords)\\b');

/// Money going out: "bonus" or "salary" next to it is what was used, or
/// what was paid to someone.
final _outVerb = _re(
  r"\b(?<!got\s)(?:spent|paid|bought|gave|bayad|gastos|binili|"
  '$_paidTagalog)\\b',
);

/// "allowance ni Joy", "bonus ng staff", "Joy's allowance", "sahod ni
/// yaya": it names who the money is for. Not "bonus ng company" (who it is
/// from) or "allowance for December".
final _forSomeone = _re(
  '\\b(?:$_giftWords)\\s+(?:(?:ni|nina|nila|kay|kina|para\\s+(?:kay|kina))\\b'
  r"|(?:ng|of|for|para\s+sa)\s+(?:the\s+|mga\s+)?(?!(?:company|work|trabaho|office|opisina|boss|employer|client|me|akin|amin|today|this|next|week|month|year|school|january|february|march|april|may|june|july|august|september|october|november|december)\b)\w)"
  r"|(?<!\b(?:today|month|week|year|company|boss))'s\s+(?:\w+\s+)?"
  '(?:$_giftWords)\\b'
  '|\\b(?:his|her|their|kanyang|nilang)\\s+(?:\\w+\\s+)?(?:$_giftWords)\\b'
  '|\\b(?:$_salaryWords)\\s+(?:pay\\s+)?(?:ni|ng|of|for|para\\s+(?:kay|sa))\\s+(?:the\\s+|mga\\s+)?'
  r"(?:yaya|nanny|kasambahay|helpers?|maid|katulong|labandera|manang|driver|guard|staff|tauhan|crew|employees?|empleyado|workers?|trabahador)\b",
);

/// A ninong gives an aginaldo; everyone else gets one.
final _fromElder = _re(
  r"\b(?:aginaldo|pamasko)\s+(?:ni|nina)\s+(?:ninong|ninang|lolo|lola|tito|tita|mama|papa|nanay|tatay|mommy|daddy|boss)\b",
);

bool _isIncome(String span) {
  if (_incomeVerb.hasMatch(span)) return true;
  if (!_incomeNoun.hasMatch(span) || _outVerb.hasMatch(span)) return false;
  // Read without the amount: "allowance 2000 para kay Joy".
  final said = span.replaceAll(_amount, ' ').replaceAll(RegExp(r'\s+'), ' ');
  return _fromElder.hasMatch(said) || !_forSomeone.hasMatch(said);
}

// ── transfers ─────────────────────────────────────────────────────────────

const _ownPlaces =
    r"savings?|ipon|bank|alkansya|gcash|maya|bdo|bpi|metrobank|unionbank|gotyme|seabank|maribank|landbank|emergency\s+fund|time\s+deposit|mp2";

/// Money moved between the user's own places: "withdraw 2000", "nag
/// deposit ako 5000", "cash in gcash 500", "transferred 5000 to savings".
/// A fee for it is spending, and so is a deposit paid to someone.
final _transfer = _re(
  r"\b(?:(?:nag|na)?[-\s]?withdr(?:aw|ew|awn|awal)|winithdraw|(?:nag|na)?[-\s]?deposit(?:ed)?|dineposit|cash(?:ed)?[-\s]?(?:in|out)|(?:nag[-\s]?)?ipon|savings)\b"
  r"|\b(?:nag[-\s]?)?(?:transfer(?:red)?|moved?|put|lipat|nilipat|inilipat|nilagay|naglagay|tinabi|itinabi)\b.*\b(?:to|into|in|sa)\s+(?:my\s+)?"
  '(?:$_ownPlaces)\\b',
);
final _notTransfer = _re(
  r"\b(?:fees?|charges?|penalty)\b"
  r"|\b(?:security|rental|rent|advance|reservation)\s+(?:and\s+)?deposit\b"
  r"|\bdeposit\s+(?:for|para|ng|(?:sa|on|to)\s+(?:the\s+|my\s+)?(?:apartment|condo|bahay|house|room|unit|venue|upa|rent|hotel|landlord|resort|dorm))\b",
);

bool _isTransfer(String span) {
  final said = span.replaceAll(_amount, ' ').replaceAll(RegExp(r'\s+'), ' ');
  return _transfer.hasMatch(said) &&
      !_notTransfer.hasMatch(said) &&
      !_outVerb.hasMatch(said);
}

// ── reading a clause ──────────────────────────────────────────────────────

/// Names with a number in them, hidden while amounts are read.
final _numberedName = _re(
  r"\b(?:(?:7|seven)[-\s]*eleven|7[-/]11|forever\s*(?:21|twenty[-\s]?one)|7[-\s]?up)\b",
);
const _nameMark = '\uE000';

typedef _Found = ({int start, int end, String number, bool currency});

/// Money in [input], or empty. A number counts as money only with a
/// currency, a spending word, or as a short plain entry ("grab 180", or a
/// run of them: "kape 160 lunch 250 jeep 13").
List<VoiceSpend> parseSpends(String input) {
  final names = <String>[];
  // "two hundred fifty pesos" → "250 pesos": recognisers don't always
  // write numbers as digits. Only used for money, never the memo text.
  final clause = wordsToDigits(
    input.replaceAllMapped(_numberedName, (m) {
      names.add(m[0]!);
      return _nameMark;
    }),
  );
  if (_debt.hasMatch(clause) && !_debtPaid.hasMatch(clause)) return const [];
  if (_unpaid.hasMatch(clause)) return const [];

  final found = <_Found>[];
  var labels = false;
  final amounts = _amount.allMatches(clause).toList();
  for (var i = 0; i < amounts.length; i++) {
    final m = amounts[i];
    if (_label.hasMatch(clause.substring(0, m.start))) labels = true;
    final next = i + 1 < amounts.length ? amounts[i + 1].start : null;
    final f = _readAmount(clause, m, next);
    if (f != null) found.add(f);
  }
  if (found.isEmpty) return const [];

  final sure =
      _spendVerb.hasMatch(clause) ||
      _incomeVerb.hasMatch(clause) ||
      _transfer.hasMatch(clause) ||
      _sentTo.hasMatch(clause) ||
      (!labels && _wordCount(clause) <= 5);
  if (!sure && !_readsAsEntries(clause, found, labels)) {
    found.removeWhere((f) => !f.currency);
  }

  // Each amount gets its own slice of the clause, so "spent 250 for
  // foodpanda and I spent 465 for chicken" gives two descriptions, not two
  // copies of the whole sentence.
  return [
    for (final (f, start, end) in _slices(clause, found))
      _entry(clause.substring(start, end), f, start, names),
  ];
}

VoiceSpend _entry(String span, _Found f, int start, List<String> names) {
  final type = _typeOf(span);
  var note = _describe(span, f.start - start, f.end - start);
  if (note.contains(_nameMark)) {
    note = note.replaceAllMapped(
      _nameMark,
      (_) => names.isEmpty ? '' : names.removeAt(0),
    );
    if (note.isNotEmpty) note = note[0].toUpperCase() + note.substring(1);
  }
  return VoiceSpend(
    amount: f.number,
    note: note,
    category: categoryForType(span, type),
    type: type,
  );
}

String _typeOf(String span) => _isTransfer(span)
    ? 'transfer'
    : _isIncome(span)
    ? 'income'
    : 'expense';

/// The number [m] as money, or null when it is a time, a date, a count, a
/// label or money that was not spent. [next] is where the next number is.
_Found? _readAmount(String clause, RegExpMatch m, int? next) {
  final before = clause.substring(0, m.start);
  final after = clause.substring(m.end);
  if (_notMoneyAfter.hasMatch(after) || _notMoneyBefore.hasMatch(before)) {
    return null;
  }
  final currency = m.namedGroup('pre') != null || m.namedGroup('post') != null;
  if (_priceNext.hasMatch(after)) return null;
  // "9:15": the hour of a clock time.
  if (after.startsWith(':')) return null;
  // "they need 200 pesos", "I owe Sam 500": money mentioned, not spent.
  if (_notSpent.hasMatch(before) &&
      !_spentWord.hasMatch(clause) &&
      !_spentTagalog.hasMatch(clause)) {
    return null;
  }
  if (_notYet.hasMatch(before)) return null;
  var number = m.namedGroup('num')!.replaceAll(',', '');
  final value = double.tryParse(number);
  if (value == null || value <= 0) return null;
  if (m.namedGroup('k') != null) {
    number = (value * 1000).toStringAsFixed(value * 1000 % 1 == 0 ? 0 : 2);
  } else if (!currency) {
    // A bare single digit is almost never money ("2 eggs", "on the 3rd, 2
    // nights") unless a real spending word comes right before it.
    if (value < 10 && !_spentWord.hasMatch(before)) return null;
    // "sahod sa 15", "sahod 15 and 30": payday, not ₱15.
    if (value <= 31 &&
        (_dayBefore.hasMatch(before) || _paydayBefore.hasMatch(before))) {
      return null;
    }
    // "nag lunch kami ng 12": the time.
    if (value <= 12 && _hourBefore.hasMatch(before)) return null;
    if (value < 1000 &&
        _label.hasMatch(before) &&
        !_spentWord.hasMatch(clause)) {
      return null;
    }
    // "buy 12 eggs": a number between a buying word and a thing is a count.
    if (_countAfter.hasMatch(after)) return null;
    if (_quantity.hasMatch(before) &&
        _thingAfter.hasMatch(after) &&
        !(value >= 40 &&
            _isFare(before, clause.substring(m.end, next), next))) {
      return null;
    }
  }
  return (start: m.start, end: m.end, number: number, currency: currency);
}

/// "grab 180 lunch 250": the 180 is a fare. [thing] is what follows it, up
/// to the [next] number.
bool _isFare(String before, String thing, int? next) {
  if (!_rideBefore.hasMatch(before)) return false;
  final words = thing.trim().split(RegExp(r'\s+'));
  bool counted(String w) =>
      _counted.hasMatch(w) || (_plural.hasMatch(w) && !_notPlural.hasMatch(w));
  if (counted(words.first)) return false;
  // "grab 50 lunch boxes 5000".
  if (words.length > 1 && counted(words[1])) return false;
  return next != null || _paidRide.hasMatch(before);
}

int _wordCount(String s) => s.trim().split(RegExp(r'\s+')).length;

/// Whether a longer clause with no currency or spending word still reads as
/// entries: short "thing amount" items, most of them familiar ("kape 160
/// lunch 250 jeep 13"), or one familiar thing with its price at the end
/// ("nag lunch kami sa jollibee kanina 250"). "Flight 512 gate 14" is not.
bool _readsAsEntries(String clause, List<_Found> found, bool labels) {
  if (labels && found.length > 1) return false;
  var familiar = 0;
  for (final (f, start, end) in _slices(clause, found)) {
    final item = clause.substring(start, end);
    final known = _familiar.hasMatch(item) || _incomeNoun.hasMatch(item);
    if (known) familiar++;
    final closes =
        _tidy(clause.substring(f.end, end)).isEmpty ||
        _tidy(clause.substring(start, f.start)).isEmpty ||
        // "lunch 250 sa jollibee kape 160"
        (found.length > 1 &&
            _placeAfter.hasMatch(clause.substring(f.end, end)));
    final plain = found.length > 1 && _wordCount(item) <= 6;
    final told =
        known &&
        !_ahead.hasMatch(item) &&
        (_didVerb.hasMatch(item) || _familiarFirst.hasMatch(_tidy(item)));
    if (!closes || !(plain || told)) return false;
  }
  return familiar * 2 >= found.length;
}

/// Each amount with the part of the clause that is about it.
List<(_Found, int, int)> _slices(String clause, List<_Found> found) {
  if (found.isEmpty) return const [];
  // "180 grab 250 lunch": the amount comes first, so what follows is its.
  final amountFirst =
      _tidy(clause.substring(0, found.first.start)).isEmpty &&
      _tidy(clause.substring(found.last.end)).isNotEmpty;
  final out = <(_Found, int, int)>[];
  var start = 0;
  for (var i = 0; i < found.length; i++) {
    final end = i + 1 < found.length
        ? _boundary(clause, found[i].end, found[i + 1].start, amountFirst)
        : clause.length;
    out.add((found[i], start, end));
    start = end;
  }
  return out;
}

/// "… and I spent …", "… tapos bumili ako …" starts the next entry.
final _nextSpend = _re(
  r"(?:[,;.]\s*)?\b(?:(?:and|at|tapos|tas|saka)\s+)?(?:then\s+)?(?:i\s+)?(?:also\s+)?(?:just\s+)?(?:spent|paid|bought|got paid|received|earned|"
  '$_paidTagalog|nakatanggap|natanggap)\\b',
);
final _strongSeparator = _re(
  r"[,;.]|\b(?:and\s+then|then|tapos|pagkatapos|tas|saka)\b",
);
final _separator = _re(r"\b(?:and|plus|also)\b");

/// "lunch 250 sa jollibee kape 160": where the first amount was spent.
final _placeAfter = _re(
  '^\\s*(?:sa|with|kasama|kay)\\s+(?:(?:$_things)(?![a-z])|\\w+)',
);

/// Where the text between two amounts splits: before the next spending
/// verb, else at the last comma or "tapos", else at the last "and", else
/// next to the amount: after it ("lunch 250 coffee 120"), or before the
/// next one when amounts come first ("250 lunch 120 coffee").
int _boundary(String clause, int from, int to, bool amountFirst) {
  final gap = clause.substring(from, to);
  final verb = _nextSpend.firstMatch(gap);
  if (verb != null) return from + verb.start;
  final strong = _strongSeparator.allMatches(gap).toList();
  if (strong.isNotEmpty) return from + strong.last.start;
  final seps = _separator.allMatches(gap).toList();
  if (seps.isNotEmpty) return from + seps.last.start;
  if (amountFirst) return to;
  final place = _placeAfter.firstMatch(gap);
  if (place != null) {
    final next = _familiar.firstMatch(gap.substring(place.end));
    if (next != null) return from + place.end + next.start;
  }
  return from;
}

// ── names ─────────────────────────────────────────────────────────────────

/// Words that say nothing about what the money was for.
final _noise = _re(
  r"\b(?:(?:gave|sent|paid|handed|transferred)\s+me|hey|hi|hello|okay|ok|so|um+|uh+|er+|like|basically|actually|really|just|i|i've|i'm|we|spent|spend|paid|pay|bought|got paid|received|earned|cost|costs|it was|was|worth|about|around|roughly|approximately|more or less|pesos?|php|bucks|dollars?|usd|today|yesterday|earlier|this morning|this afternoon|this evening|tonight|last night"
  r"|kanina|kaninang\s+(?:umaga|tanghali|hapon|gabi)|kahapon|kagabi|ngayon|ngayong\s+(?:umaga|tanghali|hapon|gabi|araw)|sa\s+akin|sakin|saken)\b"
  // The verb goes with the small words that hang off it: "bumili ako ng".
  '|\\b(?:nag[-\\s]+)?(?:$_paidTagalog|gastos|bayad(?!\\s+ni\\b)|pumasok|dumating|kumain|uminom|sumakay|kinita|kumita|natanggap|nakatanggap|tumanggap|nakuha)\\b'
  '(?:\\s+(?:$_pronouns)\\b)*(?:\\s+(?:ng|nang|yung|iyong|ang|mga)\\b)*',
);

/// Connectors that only dangle at the edges ("for Jollibee", "lunch at",
/// "sa lunch", "lunch ko"), or are all there is ("spent 180 for").
final _edge = _re(
  r"^(?:at|the|a|an|and|then|also|plus|for|on|to|from|with|in|of|had|took"
  r"|sa|ng|nang|ni|nina|kay|kina|si|sina|yung|iyong|ang|mga|para|galing|mula|tapos|pagkatapos|tas|saka|"
  '$_pronouns)(?:\\s+|\$)|^pang[-\\s]+'
  r"|(?:^|(?<!\bcash)\s+)(?:at|the|a|an|and|then|also|plus|for|on|to|from|with|in|of"
  r"|sa|ng|nang|ni|nina|kay|kina|si|yung|iyong|ang|mga|para|tapos|pagkatapos|tas|saka|"
  '$_pronouns)\$',
);

/// "ng" and "for" right before the amount belong to it.
final _dangling = _re(r"\s+(?:ng|nang|na|for|of|worth|mga)\s*$");

/// "nag-grocery ako", "nagpaload", "pa-load": the thing itself. The bare
/// prefix is only split off a familiar thing.
final _prefixed = _re(
  '\\b(?:(?:nagpa|nag)(?:[-\\s]+|(?=(?:$_things)\\b))|pa(?:[-\\s]+(?=(?:$_things)\\b)|(?=(?:load|gas)\\b)))'
  '([a-z]\\w*)(?:\\s+(?:$_pronouns)\\b)*',
);

String _plain(String s) => s.replaceAllMapped(_prefixed, (m) => m[1]!);

String _tidy(String text) {
  var s = _plain(text.replaceAll(_amount, ' ').replaceAll(_noise, ' '));
  s = s
      .replaceAll(RegExp(r"[₱$,.;!?]"), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  String prev;
  do {
    prev = s;
    s = s.replaceAll(_edge, '').trim();
  } while (s != prev);
  return s;
}

String _describe(String span, int amountStart, int amountEnd) {
  final before = span.substring(0, amountStart).replaceFirst(_dangling, ' ');
  // Any other amount left in the slice is not part of the description.
  final s = _tidy('$before ${span.substring(amountEnd)}');
  return s.isEmpty ? '' : s[0].toUpperCase() + s.substring(1);
}

// ── categories ────────────────────────────────────────────────────────────

/// "nagpadala ako kay mama", "nag gcash ako kay mama": money sent to
/// someone.
final _sentTo = _re(
  r"\b(?:nagpadala|pinadala|ipinadala|padala|nagpasa|(?:nag[-\s]?)?(?:g-?cash|maya|send|transfer)|sent|transferred)\b"
  r"(?:\s+\S+){0,4}?\s+(?:kay|kina)\b"
  r"|\bpinadalhan\b"
  r"|\bsent\s+(?:\S+\s+)?(?:to\s+)?(?:my\s+)?(?:mama|mom|mommy|papa|dad|daddy|nanay|tatay|ate|kuya|lola|lolo|tita|tito|parents|family)\b",
);

/// The category an entry about [text] gets as [type] ("expense", "income"
/// or "transfer").
String categoryForType(String text, String type) => switch (type) {
  'transfer' => 'Transfer',
  'income' => _salary.hasMatch(text) ? 'Salary' : 'Income',
  _ => _sentTo.hasMatch(text) ? 'Padala' : categoryFor(text),
};

const _categoryWords = <String, List<String>>{
  'Food': [
    'lunch',
    'dinner',
    'breakfast',
    'brunch',
    'snack',
    'snacks',
    'coffee',
    'cafe',
    'food',
    'meal',
    'pizza',
    'burger',
    'jollibee',
    'mcdo',
    'mcdonalds',
    'starbucks',
    'milk tea',
    'milktea',
    'restaurant',
    'eat',
    'takeout',
    'delivery',
    'foodpanda',
    'food panda',
    'potato corner',
    'chicken',
    'chooks',
    'inasal',
    'mang inasal',
    'chowking',
    'kfc',
    'grabfood',
    'drinks',
    'beer',
    'kape',
    'almusal',
    'tanghalian',
    'hapunan',
    'merienda',
    'meryenda',
    'ulam',
    'pandesal',
    'kumain',
    'pagkain',
  ],
  'Transport': [
    'grab',
    'taxi',
    'uber',
    'angkas',
    'joyride',
    'gas',
    'fuel',
    'petrol',
    'gasolina',
    'parking',
    'toll',
    'bus',
    'train',
    'mrt',
    'lrt',
    'tricycle',
    'car',
  ],
  'Pamasahe': ['jeep', 'jeepney', 'fare', 'pamasahe'],
  'Groceries': [
    'groceries',
    'grocery',
    'supermarket',
    'puregold',
    'sm market',
    'savemore',
    'eggs',
    'rice',
    'vegetables',
    'fruit',
    'bigas',
    'itlog',
    'gulay',
    'prutas',
  ],
  'Merkado': ['palengke', 'market', 'merkado'],
  'Kuryente': ['electric', 'electricity', 'meralco', 'kuryente', 'power bill'],
  'Tubig': ['water bill', 'tubig', 'maynilad', 'manila water'],
  'Load': ['load', 'prepaid', 'gcash load', 'data'],
  'Padala': ['padala', 'remittance', 'sent to', 'send money'],
  'Bills': [
    'bill',
    'bills',
    'rent',
    'upa',
    'internet',
    'wifi',
    'subscription',
    'netflix',
    'spotify',
    'insurance',
    'phone bill',
    'postpaid',
  ],
  'Health': [
    'medicine',
    'pharmacy',
    'mercury',
    'doctor',
    'clinic',
    'dentist',
    'hospital',
    'vitamins',
    'gamot',
    'checkup',
  ],
  'Entertainment': ['movie', 'cinema', 'concert', 'game', 'games', 'tickets'],
  'Shopping': [
    'shopping',
    'shoes',
    'sapatos',
    'shirt',
    'clothes',
    'damit',
    'lazada',
    'shopee',
    'mall',
    'gift',
    'regalo',
    'book',
    'books',
  ],
};

/// Every familiar thing, longest first, for use inside a pattern.
final familiarThings = _things;
final _things = () {
  final all = [for (final words in _categoryWords.values) ...words]
    ..sort((a, b) => b.length.compareTo(a.length));
  return all.map(RegExp.escape).join('|');
}();
final _familiar = _re('(?<![a-z])(?:nag|nagpa|pa)?(?:$_things)(?![a-z])');

/// Opens with a familiar thing, not one that is also something to do
/// ("book the dentist").
final _familiarFirst = _re(
  '^(?!(?:book|eat|train|load)\\b)(?:$_things)(?![a-z])',
);
final _ahead = _re(r'\b(?:bukas|tomorrow|mamaya|later|next|soon)\b');

/// The best category for [text], or 'Other'.
String categoryFor(String text) {
  final low = ' ${_plain(text).toLowerCase()} ';
  // Longest keyword wins, so "water bill" beats "bill".
  String best = 'Other';
  var bestLen = 0;
  _categoryWords.forEach((category, words) {
    for (final w in words) {
      if (w.length > bestLen &&
          RegExp('(?<![a-z])${RegExp.escape(w)}(?![a-z])').hasMatch(low)) {
        best = category;
        bestLen = w.length;
      }
    }
  });
  return best;
}

// ── spoken numbers ────────────────────────────────────────────────────────

const _units = {
  'zero': 0,
  'one': 1,
  'two': 2,
  'three': 3,
  'four': 4,
  'five': 5,
  'six': 6,
  'seven': 7,
  'eight': 8,
  'nine': 9,
};
const _teens = {
  'ten': 10,
  'eleven': 11,
  'twelve': 12,
  'thirteen': 13,
  'fourteen': 14,
  'fifteen': 15,
  'sixteen': 16,
  'seventeen': 17,
  'eighteen': 18,
  'nineteen': 19,
};
const _tens = {
  'twenty': 20,
  'thirty': 30,
  'forty': 40,
  'fifty': 50,
  'sixty': 60,
  'seventy': 70,
  'eighty': 80,
  'ninety': 90,
};

/// Number words in a row. "And" only joins after "hundred" or "thousand"
/// ("three thousand and five"), "a" only stands before them ("a hundred"),
/// and digits only when they are counted in them ("15 thousand").
final _numberRun = () {
  final word =
      '(?:${[..._units.keys, ..._teens.keys, ..._tens.keys].join('|')}'
      r'|hundred|thousand|(?:a|(?<![\d.,])\d{1,3})(?=[\s-]+(?:hundred|thousand)\b))';
  return _re(
    '\\b$word\\b(?:(?:[\\s-]+|(?<=hundred|thousand)\\s+and\\s+)$word\\b)*',
  );
}();

/// Number words to digits: "two hundred fifty" → "250", "two fifty" →
/// "250", "fifteen hundred" → "1500", "15 thousand" → "15000", "1.5k" →
/// "1500". Runs that do not make one number ("one two three") are left as
/// they are.
String wordsToDigits(String text) {
  final out = text.replaceAllMapped(_re(r'\b(\d+(?:\.\d+)?)\s?k\b'), (m) {
    final v = double.parse(m[1]!) * 1000;
    return v % 1 == 0 ? v.toInt().toString() : v.toStringAsFixed(2);
  });
  return out.replaceAllMapped(_numberRun, (m) => _runValue(m[0]!) ?? m[0]!);
}

String? _runValue(String run) {
  var total = 0;
  var current = 0;
  // The size of the word before: what may follow it depends on it.
  var last = 0;
  for (final w in run.toLowerCase().split(RegExp(r'[\s-]+'))) {
    if (w == 'and') continue;
    if (w == 'hundred') {
      if (last >= 100) return null;
      current = (current == 0 ? 1 : current) * 100;
      last = 100;
    } else if (w == 'thousand') {
      if (last == 1000) return null;
      total += (current == 0 ? 1 : current) * 1000;
      current = 0;
      last = 1000;
    } else if (w == 'a') {
      if (last != 0) return null;
    } else if (_units[w] case final n?) {
      if (last != 0 && last != 20 && last < 100) return null;
      current += n;
      last = 1;
    } else if (_teens[w] ?? _tens[w] case final n?) {
      // "one eighty", "two fifty": the digit is the hundreds.
      if (last == 1 && current < 10) {
        current *= 100;
      } else if (last != 0 && last < 100) {
        return null;
      }
      current += n;
      last = n < 20 ? 10 : 20;
    } else {
      if (last != 0) return null;
      current = int.parse(w);
      last = 1;
    }
  }
  return '${total + current}';
}

/// Every number written in [text], in digits or words, with its currency:
/// where it is and what it comes to. For lighting up what was understood.
List<({int start, int end, double value})> numbersIn(String text) {
  final out = <({int start, int end, double value})>[];
  for (final m in _numberRun.allMatches(text)) {
    final value = double.tryParse(_runValue(m[0]!) ?? '');
    if (value == null) continue;
    final unit = _re(
      r'^\s?(?:pesos?|php|bucks|dollars?|usd)\b',
    ).firstMatch(text.substring(m.end));
    out.add((start: m.start, end: m.end + (unit?.end ?? 0), value: value));
  }
  for (final m in _amount.allMatches(text)) {
    if (out.any((r) => m.start < r.end && r.start < m.end)) continue;
    final value = double.tryParse(m.namedGroup('num')!.replaceAll(',', ''));
    if (value == null) continue;
    out.add((
      start: m.start,
      end: m.end,
      value: m.namedGroup('k') == null ? value : value * 1000,
    ));
  }
  return out..sort((a, b) => a.start.compareTo(b.start));
}
