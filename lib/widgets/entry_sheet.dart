import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';
import '../models/money_entry.dart';
import '../theme/app_colors.dart';
import '../theme/app_metrics.dart';
import '../utils/date_format.dart';
import '../utils/finance_utils.dart';
import '../utils/id.dart';
import '../utils/note_kind.dart';

const List<String> kDefaultCategories = [
  'Food',
  'Transport',
  'Groceries',
  'Bills',
  'Health',
  'Shopping',
  'Entertainment',
  'Other',
  'Pamasahe',
  'Load',
  'Padala',
  'Merkado',
  'Kuryente',
  'Tubig',
];

const List<String> kDefaultPaymentMethods = [
  'Cash',
  'GCash',
  'Maya',
  'Credit Card',
  'Bank Transfer',
];

const List<String> kCurrencies = ['PHP', 'USD', 'EUR', 'GBP', 'JPY', 'INR'];

class EntrySheet extends StatefulWidget {
  final MoneyEntry? entry;
  final void Function(MoneyEntry) onSave;
  final String currencySymbol;
  final String? noteCurrency;
  final String? noteType;
  final List<String> customCategories;
  final List<String> recentCategories;
  final void Function(String category)? onCategoryUsed;

  /// Where this entry will be saved, e.g. "Finance — September 2026".
  /// Null hides the destination row entirely (edit flows, non-finance callers).
  final String? destinationLabel;

  /// Returns the newly chosen destination label, or null if the user cancelled.
  final Future<String?> Function()? onChangeDestination;

  /// Edit mode only: deletes this entry. When null the sheet shows no Delete
  /// action, so callers without a delete path keep the two-button layout.
  final VoidCallback? onDelete;

  const EntrySheet({
    super.key,
    this.entry,
    required this.onSave,
    this.currencySymbol = '',
    this.noteCurrency,
    this.noteType,
    this.customCategories = const [],
    this.recentCategories = const [],
    this.onCategoryUsed,
    this.destinationLabel,
    this.onChangeDestination,
    this.onDelete,
  });

  static Future<void> show(
    BuildContext context, {
    MoneyEntry? entry,
    required void Function(MoneyEntry) onSave,
    String currencySymbol = '',
    String? noteCurrency,
    String? noteType,
    List<String> customCategories = const [],
    List<String> recentCategories = const [],
    void Function(String category)? onCategoryUsed,
    String? destinationLabel,
    Future<String?> Function()? onChangeDestination,
    VoidCallback? onDelete,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.colors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadius.panel),
        ),
      ),
      constraints: const BoxConstraints(maxWidth: 560),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: EntrySheet(
          entry: entry,
          onSave: onSave,
          currencySymbol: currencySymbol,
          noteCurrency: noteCurrency,
          noteType: noteType,
          customCategories: customCategories,
          recentCategories: recentCategories,
          onCategoryUsed: onCategoryUsed,
          destinationLabel: destinationLabel,
          onChangeDestination: onChangeDestination,
          onDelete: onDelete,
        ),
      ),
    );
  }

  @override
  State<EntrySheet> createState() => _EntrySheetState();
}

class _EntrySheetState extends State<EntrySheet> {
  late TextEditingController _amountCtrl;
  late TextEditingController _categoryCtrl;
  late TextEditingController _noteCtrl;
  late DateTime _date;
  late FocusNode _amountFocusNode;
  String? _paymentMethod;
  String? _entryCurrency;
  bool _showCurrencyPicker = false;
  bool _isRecurring = false;
  String? _recurInterval;
  DateTime? _recurEnd;
  String? _entryType;
  String? _destinationLabel;
  bool _showMore = false;
  bool _showAllCategories = false;
  bool _isScanning = false;
  String? _amountError;
  String? _recurError;
  final ImagePicker _picker = ImagePicker();
  final TextRecognizer? _textRecognizer = kIsWeb
      ? null
      : TextRecognizer(script: TextRecognitionScript.latin);

  @override
  void initState() {
    super.initState();
    final e = widget.entry;
    _amountFocusNode = FocusNode();
    _amountCtrl = TextEditingController(
      text: e != null
          ? minorToMajor(
              e.amount,
              e.currency ?? widget.noteCurrency,
            ).toStringAsFixed(
              currencyDecimals(e.currency ?? widget.noteCurrency),
            )
          : '',
    );
    _categoryCtrl = TextEditingController(text: e?.category ?? '');
    _noteCtrl = TextEditingController(text: e?.note ?? '');
    _date = e?.date ?? DateTime.now();
    _paymentMethod = e?.paymentMethod;
    _entryCurrency = e?.currency;
    _isRecurring = e?.isRecurring ?? false;
    _recurInterval = e?.recurInterval;
    _recurEnd = e?.recurEnd;
    _entryType = e?.type ?? widget.noteType ?? 'expense';
    _destinationLabel = widget.destinationLabel;
    if (e == null && _amountCtrl.text.isEmpty) {
      _amountCtrl.selection = TextSelection.collapsed(offset: 0);
    }
  }

  @override
  void dispose() {
    try {
      _textRecognizer?.close();
    } catch (_) {}
    _amountFocusNode.dispose();
    _amountCtrl.dispose();
    _categoryCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  /// A transfer files itself; "Transfer" does not stay on as the category
  /// of an expense.
  void _setType(String type) => setState(() {
    _entryType = type;
    final category = _categoryCtrl.text.trim();
    if (type == kTransfer && category.isEmpty) {
      _categoryCtrl.text = 'Transfer';
    } else if (type != kTransfer && category == 'Transfer') {
      _categoryCtrl.clear();
    }
  });

  MoneyEntry? _doSave() {
    final amount = parseAmountToMinor(
      _amountCtrl.text,
      _entryCurrency ?? widget.noteCurrency,
    );
    if (amount == null) {
      setState(
        () => _amountError = _amountCtrl.text.trim().isEmpty
            ? 'Enter an amount to save this entry.'
            : amountFormatError(
                _entryCurrency ?? widget.noteCurrency,
                example: '250',
              ),
      );
      return null;
    }
    if (amount <= 0) {
      setState(() => _amountError = 'Amount must be greater than 0.');
      return null;
    }
    if (_isRecurring && _recurInterval == null) {
      setState(
        () => _recurError = 'Choose a repeat interval, or turn off repeat.',
      );
      return null;
    }
    if (_amountError != null || _recurError != null) {
      setState(() {
        _amountError = null;
        _recurError = null;
      });
    }
    final category = _categoryCtrl.text.trim().isEmpty
        ? (_entryType == kTransfer ? 'Transfer' : 'Uncategorized')
        : _categoryCtrl.text.trim();
    final noteText = _noteCtrl.text.trim();
    final entry = MoneyEntry(
      id: widget.entry?.id ?? generateId('m'),
      amount: amount,
      category: category,
      date: _date,
      note: noteText.isEmpty ? null : noteText,
      paymentMethod: _paymentMethod,
      currency: _entryCurrency,
      type: _entryType,
      isRecurring: _isRecurring,
      recurInterval: _isRecurring ? _recurInterval : null,
      recurEnd: _isRecurring ? _recurEnd : null,
      // Keep the generation anchor even when recurrence is toggled off;
      // dropping it re-anchors to the master date on re-enable and
      // duplicates the whole series.
      lastGenerated: _isRecurring
          ? _lastGeneratedFor(widget.entry)
          : widget.entry?.lastGenerated,
    );
    widget.onSave(entry);
    // "Transfer" is not something to budget for or pick as an expense.
    if (category != 'Transfer') widget.onCategoryUsed?.call(category);
    return entry;
  }

  /// The series' generation cursor after this save. Moving a series' date
  /// while no copies exist yet (cursor still on the old date) moves the
  /// cursor with it; otherwise moving it earlier skipped occurrences — Oct 16
  /// moved to Sep 16 never produced October's copy. Once copies exist the
  /// cursor stays put so they are not generated twice.
  DateTime _lastGeneratedFor(MoneyEntry? previous) {
    final last = previous?.lastGenerated;
    if (previous == null || last == null) return _date;
    final untouched = DateUtils.isSameDay(last, previous.date);
    if (untouched && !DateUtils.isSameDay(_date, previous.date)) return _date;
    return last;
  }

  void _save() {
    if (_doSave() != null) Navigator.pop(context);
  }

  Future<void> _saveAndNext() async {
    if (_isRecurring && _recurInterval != null) {
      // Rapid-fire saving would otherwise create N masters, each generating
      // its own full series on the next launch.
      final choice = await showDialog<String>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('This entry is recurring'),
          content: const Text(
            '“Add & Next” keeps the recurrence settings. Each save creates '
            'a separate recurring series from this date.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, 'once'),
              child: const Text('Save once'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, 'recurring'),
              child: const Text('Keep recurring'),
            ),
          ],
        ),
      );
      if (choice == null || !mounted) return;
      if (choice == 'once') _isRecurring = false;
    }
    if (_doSave() == null) return;
    setState(() {
      _amountCtrl.text = '';
    });
    _amountFocusNode.requestFocus();
  }

  // ponytail: scan receipt via camera, run OCR, parse out the largest
  // currency-shaped number, pre-fill amount + note. Best-effort —
  // the user reviews everything before saving.
  // Disabled on web: google_mlkit_text_recognition has no web implementation.
  Future<void> _scanReceipt() async {
    if (_isScanning || kIsWeb || _textRecognizer == null) return;
    setState(() => _isScanning = true);
    try {
      final picked = await _picker.pickImage(source: ImageSource.camera);
      if (picked == null) return;
      final inputImage = InputImage.fromFilePath(picked.path);
      final result = await _textRecognizer.processImage(inputImage);
      final text = result.text.trim();
      if (text.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('No text detected in image'),
              duration: Duration(seconds: 2),
            ),
          );
        }
        return;
      }
      // ponytail: match currency-shaped numbers like 1,234.56 or 1234.56,
      // optionally preceded by ₱, PHP, Total, etc. Pick the largest.
      final matches = RegExp(
        r'(?:[\u20B1]|PHP\s*|Total[:\s]*)?(\d{1,3}(?:[,\s]\d{3})*(?:\.\d{2})|\d+(?:\.\d{2}))',
        caseSensitive: false,
      ).allMatches(text);
      double largest = 0;
      String? bestRaw;
      for (final m in matches) {
        final raw = (m.group(1) ?? '').replaceAll(',', '').replaceAll(' ', '');
        final v = double.tryParse(raw);
        if (v != null && v > largest) {
          largest = v;
          bestRaw = raw;
        }
      }
      if (!mounted) return;
      final approved = await _reviewScan(
        text: text,
        amount: largest,
        rawAmount: bestRaw,
      );
      if (approved != true || !mounted) return;
      if (largest > 0) {
        _amountCtrl.text = bestRaw!;
      }
      // Append the raw text to the note field if it's empty
      if (_noteCtrl.text.trim().isEmpty) {
        _noteCtrl.text = text.length > 200
            ? '${text.substring(0, 200)}...'
            : text;
      }
      setState(() {
        _amountError = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            largest > 0
                ? 'Scanned — found ${widget.currencySymbol}${largest.toStringAsFixed(2)}'
                : 'Scanned — no amount detected, text added to note',
          ),
          duration: const Duration(seconds: 3),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Scan failed: $e'),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isScanning = false);
    }
  }

  Future<bool?> _reviewScan({
    required String text,
    required double amount,
    required String? rawAmount,
  }) {
    final preview = text.length > 240 ? '${text.substring(0, 240)}...' : text;
    return showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Review scanned receipt'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              amount > 0
                  ? 'Detected amount: ${widget.currencySymbol}${amount.toStringAsFixed(2)}'
                  : 'No amount was detected.',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            if (rawAmount != null) ...[
              const SizedBox(height: 4),
              const Text(
                'Review the amount field after applying. OCR can mistake totals, dates, or tax values.',
                style: TextStyle(fontSize: AppType.t12),
              ),
            ],
            const SizedBox(height: 12),
            Text(
              preview,
              maxLines: 8,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: AppType.t12),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Apply scan'),
          ),
        ],
      ),
    );
  }

  String _capitalize(String s) =>
      s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';

  Widget _inlineError(String msg) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Text(
        msg,
        style: TextStyle(
          fontSize: AppType.t12,
          color: context.colors.destructive,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.entry != null;

    final allCats = <String>{
      ...kDefaultCategories,
      ...widget.customCategories,
      if (_categoryCtrl.text.trim().isNotEmpty) _categoryCtrl.text.trim(),
    }.toList();
    allCats.sort((a, b) {
      final aDef = kDefaultCategories.contains(a) ? 0 : 1;
      final bDef = kDefaultCategories.contains(b) ? 0 : 1;
      if (aDef != bDef) return aDef.compareTo(bDef);
      return a.compareTo(b);
    });

    final recent = widget.recentCategories.isNotEmpty
        ? widget.recentCategories
              .where((c) => allCats.contains(c))
              .take(6)
              .toList()
        : kDefaultCategories.take(6).toList();
    final displayCats = _showAllCategories ? allCats : recent;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // -- Drag handle --
            Center(
              child: Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: context.colors.border,
                  borderRadius: BorderRadius.circular(AppRadius.chip),
                ),
              ),
            ),

            // -- Title --
            Text(
              isEdit ? 'Edit entry' : 'Add entry',
              style: TextStyle(
                fontSize: AppType.t15,
                fontWeight: FontWeight.w600,
                color: context.colors.fg,
                letterSpacing: 0.01,
              ),
            ),
            const SizedBox(height: 16),

            // -- Expense / Income / Transfer Toggle --
            if (_entryType != null)
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _TypeToggleChip(
                    label: 'Expense',
                    active: _entryType == 'expense',
                    activeColor: context.colors.destructive,
                    onTap: () => _setType('expense'),
                  ),
                  const SizedBox(width: 8),
                  _TypeToggleChip(
                    label: 'Income',
                    active: _entryType == 'income',
                    activeColor: context.colors.income,
                    onTap: () => _setType('income'),
                  ),
                  const SizedBox(width: 8),
                  _TypeToggleChip(
                    label: 'Transfer',
                    active: _entryType == kTransfer,
                    activeColor: context.colors.fg,
                    onTap: () => _setType(kTransfer),
                  ),
                ],
              ),
            const SizedBox(height: 16),

            // -- Amount field --
            SheetField(
              label:
                  'Amount · ${_entryCurrency ?? widget.noteCurrency ?? 'PHP'}',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: _amountCtrl,
                    focusNode: _amountFocusNode,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: kAmountInputFormatters,
                    autofocus: !isEdit,
                    decoration: _inputDeco(
                      widget.currencySymbol.isNotEmpty
                          ? '${widget.currencySymbol}0.00'
                          : '0.00',
                      error: _amountError != null,
                    ),
                    onChanged: (_) {
                      if (_amountError != null) {
                        setState(() => _amountError = null);
                      }
                    },
                    style: TextStyle(
                      fontSize: AppType.t15,
                      fontWeight: FontWeight.w500,
                      color: context.colors.fg,
                    ),
                  ),
                  if (_amountError != null) _inlineError(_amountError!),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // -- Category section --
            SheetField(
              label: 'Category · optional',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: displayCats.map((cat) {
                      final selected = _categoryCtrl.text.trim() == cat;
                      return InkWell(
                        onTap: () {
                          setState(() => _categoryCtrl.text = cat);
                        },
                        borderRadius: BorderRadius.circular(AppRadius.panel),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: selected
                                ? context.colors.accentDim
                                : context.colors.listBg,
                            borderRadius: BorderRadius.circular(
                              AppRadius.panel,
                            ),
                            border: Border.all(
                              color: selected
                                  ? context.colors.accent
                                  : context.colors.border,
                            ),
                          ),
                          child: Text(
                            cat,
                            style: TextStyle(
                              fontSize: AppType.t12,
                              color: selected
                                  ? context.colors.accent
                                  : context.colors.fg,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  if (!_showAllCategories && allCats.length > 6)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: InkWell(
                        onTap: () => setState(() => _showAllCategories = true),
                        borderRadius: BorderRadius.circular(AppRadius.chip),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 4,
                          ),
                          child: Text(
                            'More Categories',
                            style: TextStyle(
                              fontSize: AppType.t12,
                              fontWeight: FontWeight.w500,
                              color: context.colors.accent,
                            ),
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _categoryCtrl,
                    decoration: _inputDeco('Or type your own'),
                    onChanged: (_) => setState(() {}),
                    style: TextStyle(
                      fontSize: AppType.t13_5,
                      color: context.colors.fg,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Date
            SheetField(
              label: 'Date',
              child: InkWell(
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _date,
                    firstDate: DateTime(2000),
                    lastDate: DateTime(2100),
                  );
                  if (picked != null) {
                    setState(() {
                      _date = picked;
                      // An end date before the start would save a series
                      // that never generates; drop it rather than keep it.
                      if (_recurEnd != null && _recurEnd!.isBefore(picked)) {
                        _recurEnd = null;
                      }
                    });
                  }
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    color: context.colors.listBg,
                    borderRadius: BorderRadius.circular(AppRadius.card),
                    border: Border.all(color: context.colors.border),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.calendar_today_outlined,
                        size: 14,
                        color: context.colors.muted,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        _formatDate(_date),
                        style: TextStyle(
                          fontSize: AppType.t13_5,
                          color: context.colors.fg,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),

            // -- More options toggle --
            InkWell(
              onTap: () => setState(() => _showMore = !_showMore),
              borderRadius: BorderRadius.circular(AppRadius.chip),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _showMore ? Icons.expand_less : Icons.expand_more,
                      size: 16,
                      color: context.colors.muted,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      _showMore ? 'Hide details' : 'Show details',
                      style: TextStyle(
                        fontSize: AppType.t12,
                        color: context.colors.muted,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // -- Collapsible more options --
            if (_showMore) ...[
              const SizedBox(height: 12),

              // Currency
              SheetField(
                label: 'Currency',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    InkWell(
                      onTap: () => setState(
                        () => _showCurrencyPicker = !_showCurrencyPicker,
                      ),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 14,
                        ),
                        decoration: BoxDecoration(
                          color: context.colors.listBg,
                          borderRadius: BorderRadius.circular(AppRadius.card),
                          border: Border.all(color: context.colors.border),
                        ),
                        child: Row(
                          children: [
                            Text.rich(
                              TextSpan(
                                style: TextStyle(
                                  fontSize: AppType.t13_5,
                                  color: context.colors.fg,
                                ),
                                children: [
                                  currencySpan(
                                    _entryCurrency ?? widget.noteCurrency,
                                    null,
                                  ),
                                  TextSpan(
                                    text: _entryCurrency != null
                                        ? ' $_entryCurrency'
                                        : ' (note default)',
                                  ),
                                ],
                              ),
                            ),
                            const Spacer(),
                            Icon(
                              Icons.arrow_drop_down,
                              size: 16,
                              color: context.colors.muted,
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (_showCurrencyPicker)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: kCurrencies.map((code) {
                            final selected = _entryCurrency == code;
                            return InkWell(
                              onTap: () => setState(() {
                                _entryCurrency = selected ? null : code;
                                _showCurrencyPicker = false;
                              }),
                              borderRadius: BorderRadius.circular(
                                AppRadius.panel,
                              ),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: selected
                                      ? context.colors.accentDim
                                      : context.colors.listBg,
                                  borderRadius: BorderRadius.circular(
                                    AppRadius.panel,
                                  ),
                                  border: Border.all(
                                    color: selected
                                        ? context.colors.accent
                                        : context.colors.border,
                                  ),
                                ),
                                child: Text.rich(
                                  TextSpan(
                                    style: TextStyle(
                                      fontSize: AppType.t12,
                                      color: selected
                                          ? context.colors.accent
                                          : context.colors.fg,
                                    ),
                                    children: [
                                      currencySpan(code, null),
                                      const TextSpan(text: ' '),
                                      TextSpan(text: code),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // Notes
              SheetField(
                label: 'Notes',
                child: TextField(
                  controller: _noteCtrl,
                  decoration: _inputDeco(''),
                  style: TextStyle(
                    fontSize: AppType.t13_5,
                    color: context.colors.fg,
                  ),
                  maxLines: 2,
                ),
              ),
              const SizedBox(height: 12),

              // Payment method
              SheetField(
                label: 'Payment method',
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: kDefaultPaymentMethods.map((pm) {
                    final selected = _paymentMethod == pm;
                    return InkWell(
                      onTap: () =>
                          setState(() => _paymentMethod = selected ? null : pm),
                      borderRadius: BorderRadius.circular(AppRadius.panel),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: selected
                              ? context.colors.accentDim
                              : context.colors.listBg,
                          borderRadius: BorderRadius.circular(AppRadius.panel),
                          border: Border.all(
                            color: selected
                                ? context.colors.accent
                                : context.colors.border,
                          ),
                        ),
                        child: Text(
                          pm,
                          style: TextStyle(
                            fontSize: AppType.t12,
                            color: selected
                                ? context.colors.accent
                                : context.colors.fg,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 12),

              // Scan Receipt
              if (!kIsWeb)
                SheetField(
                  label: 'Receipt',
                  child: InkWell(
                    onTap: _isScanning ? null : _scanReceipt,
                    borderRadius: BorderRadius.circular(AppRadius.card),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 14,
                      ),
                      decoration: BoxDecoration(
                        color: context.colors.listBg,
                        borderRadius: BorderRadius.circular(AppRadius.card),
                        border: Border.all(color: context.colors.border),
                      ),
                      child: Row(
                        children: [
                          _isScanning
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : Icon(
                                  Icons.document_scanner_outlined,
                                  size: 18,
                                  color: context.colors.muted,
                                ),
                          const SizedBox(width: 8),
                          Text(
                            _isScanning ? 'Scanning...' : 'Scan Receipt',
                            style: TextStyle(
                              fontSize: AppType.t13_5,
                              color: context.colors.fg,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              if (!kIsWeb) const SizedBox(height: 12),

              // Recurring
              SheetField(
                label: 'Recurring',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          'Repeat this entry',
                          style: TextStyle(
                            fontSize: AppType.t13_5,
                            color: context.colors.fg,
                          ),
                        ),
                        const Spacer(),
                        Switch(
                          value: _isRecurring,
                          onChanged: (v) => setState(() => _isRecurring = v),
                          activeThumbColor: context.colors.accent,
                        ),
                      ],
                    ),
                    if (_isRecurring) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: const ['daily', 'weekly', 'monthly', 'yearly']
                            .map((iv) {
                              final selected = _recurInterval == iv;
                              return InkWell(
                                onTap: () => setState(() {
                                  _recurInterval = selected ? null : iv;
                                  _recurError = null;
                                }),
                                borderRadius: BorderRadius.circular(
                                  AppRadius.panel,
                                ),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: selected
                                        ? context.colors.accentDim
                                        : context.colors.listBg,
                                    borderRadius: BorderRadius.circular(
                                      AppRadius.panel,
                                    ),
                                    border: Border.all(
                                      color: selected
                                          ? context.colors.accent
                                          : context.colors.border,
                                    ),
                                  ),
                                  child: Text(
                                    _capitalize(iv),
                                    style: TextStyle(
                                      fontSize: AppType.t12,
                                      color: selected
                                          ? context.colors.accent
                                          : context.colors.fg,
                                    ),
                                  ),
                                ),
                              );
                            })
                            .toList(),
                      ),
                      if (_recurError != null) _inlineError(_recurError!),
                      const SizedBox(height: 8),
                      InkWell(
                        onTap: () async {
                          // initialDate must not precede firstDate (an
                          // assertion): clamp both the stored end date and
                          // the one-year default to the entry's own date.
                          final first = DateTime(
                            _date.year,
                            _date.month,
                            _date.day,
                          );
                          final fallback = DateTime(
                            first.year + 1,
                            first.month,
                            first.day,
                          );
                          var initial = _recurEnd ?? fallback;
                          if (initial.isBefore(first)) initial = fallback;
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: initial,
                            firstDate: first,
                            lastDate: DateTime(2100),
                          );
                          if (picked != null) {
                            setState(() => _recurEnd = picked);
                          }
                        },
                        child: Row(
                          children: [
                            Icon(
                              Icons.event_outlined,
                              size: 14,
                              color: context.colors.muted,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              _recurEnd != null
                                  ? 'Ends ${_formatDate(_recurEnd!)}'
                                  : 'No end date',
                              style: TextStyle(
                                fontSize: AppType.t13_5,
                                color: context.colors.fg,
                              ),
                            ),
                            if (_recurEnd != null) ...[
                              const SizedBox(width: 6),
                              InkWell(
                                onTap: () => setState(() => _recurEnd = null),
                                child: Icon(
                                  Icons.close,
                                  size: 14,
                                  color: context.colors.muted,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],

            // -- Submit buttons --
            const SizedBox(height: 16),
            if (_destinationLabel != null) ...[
              Semantics(
                label: 'Saving to $_destinationLabel',
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: context.colors.listBg,
                    borderRadius: BorderRadius.circular(AppRadius.card),
                    border: Border.all(color: context.colors.border),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.folder_outlined,
                        size: 15,
                        color: context.colors.muted,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: 'Saving to: ',
                                style: TextStyle(
                                  fontSize: AppType.t12,
                                  color: context.colors.muted,
                                ),
                              ),
                              TextSpan(
                                text: _destinationLabel,
                                style: TextStyle(
                                  fontSize: AppType.t12,
                                  color: context.colors.fg,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (widget.onChangeDestination != null) ...[
                        const SizedBox(width: 8),
                        Tooltip(
                          message: 'Choose a different note',
                          child: InkWell(
                            onTap: () async {
                              final picked =
                                  await widget.onChangeDestination!();
                              if (picked != null && mounted) {
                                setState(() => _destinationLabel = picked);
                              }
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              child: Text(
                                'Change',
                                style: TextStyle(
                                  fontSize: AppType.t12,
                                  color: context.colors.accent,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: context.colors.border),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    child: Text(
                      'Cancel',
                      style: TextStyle(
                        color: context.colors.fg,
                        fontSize: AppType.t13_5,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                if (!isEdit)
                  Expanded(
                    flex: 3,
                    child: OutlinedButton.icon(
                      onPressed: _saveAndNext,
                      icon: const Icon(Icons.add_circle_outline, size: 16),
                      label: const Text(
                        'Add & Next',
                        style: TextStyle(fontSize: AppType.t12),
                      ),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: context.colors.accent),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        foregroundColor: context.colors.accent,
                      ),
                    ),
                  ),
                if (isEdit && widget.onDelete != null)
                  Expanded(
                    flex: 3,
                    child: OutlinedButton.icon(
                      onPressed: () {
                        widget.onDelete!();
                        Navigator.pop(context);
                      },
                      icon: const Icon(Icons.delete_outline, size: 16),
                      label: const Text(
                        'Delete',
                        style: TextStyle(fontSize: AppType.t12),
                      ),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: context.colors.destructive),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        foregroundColor: context.colors.destructive,
                      ),
                    ),
                  ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: ElevatedButton(
                    onPressed: _save,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: context.colors.accent,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    child: Text(
                      isEdit ? 'Update' : 'Add Entry',
                      style: TextStyle(
                        color: context.colors.onAccent,
                        fontSize: AppType.t13_5,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  InputDecoration _inputDeco(String hint, {bool error = false}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(
        color: context.colors.muted,
        fontSize: AppType.t13_5,
        // The UI fonts have no ₱ glyph; without an explicit fallback the
        // "₱0.00" placeholder drew a tofu box.
        fontFamilyFallback: const ['Roboto', 'Noto Sans', 'sans-serif'],
      ),
      filled: true,
      fillColor: context.colors.listBg,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
        borderSide: BorderSide(color: context.colors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
        borderSide: BorderSide(
          color: error ? context.colors.destructive : context.colors.border,
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
        borderSide: BorderSide(
          color: error ? context.colors.destructive : context.colors.accent,
        ),
      ),
    );
  }

  String _formatDate(DateTime d) => mediumDate(d);
}

/// A label over one control in a money sheet.
class SheetField extends StatelessWidget {
  final String label;
  final Widget child;
  const SheetField({super.key, required this.label, required this.child});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: AppType.t12,
            fontWeight: FontWeight.w500,
            color: context.colors.muted,
            letterSpacing: 0.04,
          ),
        ),
        const SizedBox(height: 6),
        child,
      ],
    );
  }
}

class _TypeToggleChip extends StatelessWidget {
  final String label;
  final bool active;
  final Color activeColor;
  final VoidCallback onTap;
  const _TypeToggleChip({
    required this.label,
    required this.active,
    required this.activeColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.panel),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: active ? activeColor.withAlpha(30) : context.colors.listBg,
          borderRadius: BorderRadius.circular(AppRadius.panel),
          border: Border.all(
            color: active ? activeColor : context.colors.border,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: AppType.t12,
            fontWeight: active ? FontWeight.w600 : FontWeight.w500,
            color: active ? activeColor : context.colors.muted,
          ),
        ),
      ),
    );
  }
}
