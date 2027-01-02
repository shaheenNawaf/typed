import 'dart:async';
import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../habits/goal.dart';
import '../habits/habit.dart';
import '../habits/habit_book.dart';
import '../habits/habit_dates.dart';
import '../habits/habit_storage.dart';
import '../habits/habit_widget.dart';
import '../habits/reminder_health.dart';
import '../habits/habit_words.dart' show grouped;
import '../habits/trackd_import.dart';
import '../home/spent_today.dart';
import '../home/today_plan.dart';
import '../home/week_recap.dart';
import '../home/week_strip.dart';
import '../home/review_queue.dart';
import '../models/money_entry.dart';
import '../models/note.dart';
import '../models/budget.dart';
import '../theme/app_colors.dart';
import '../theme/app_metrics.dart';
import '../theme/app_motion.dart';
import '../utils/app_version.dart';
import '../utils/backup.dart';
import '../utils/cutoff.dart';
import '../utils/date_format.dart';
import '../utils/finance_utils.dart';
import '../utils/id.dart';
import '../utils/markdown_display.dart';
import '../utils/note_kind.dart';
import '../utils/note_storage.dart';
import '../utils/notifications.dart';
import '../utils/onboarding.dart';
import '../utils/recurrence.dart';
import '../utils/region.dart';
import '../utils/release_notes.dart';
import '../utils/task_dates.dart';
import '../utils/templates.dart';
import 'habit_page.dart';
import 'habits_overview.dart';
import '../widgets/brand_mark.dart';
import '../widgets/settings_sheet.dart';
import '../widgets/sidebar.dart';
import '../widgets/note_list.dart';
import '../widgets/payday_sheets.dart';
import '../widgets/reminder_help.dart';
import '../widgets/ease_size.dart';
import '../widgets/editor.dart';
import '../widgets/mobile_nav.dart';
import '../widgets/template_picker_sheet.dart';
import '../widgets/finance_dashboard.dart';
import '../widgets/create_menu.dart';
import '../widgets/home_day.dart';
import '../widgets/land_glow.dart';
import '../widgets/home_modules.dart';
import '../widgets/habits_card.dart';
import '../widgets/week_recap_cards.dart';
import '../widgets/tasks_view.dart';
import '../widgets/workspace_sheet.dart';
import '../widgets/entry_sheet.dart';
import '../widgets/context_panel.dart';
import '../widgets/workspace_header.dart';
import '../widgets/command_palette.dart';
import '../widgets/voice_memo_sheet.dart';
import '../widgets/voice_model_sheet.dart';
import '../widgets/whats_new.dart';
import '../voice/voice_model.dart';
import '../voice/transcriber.dart';
import '../voice/spend_parser.dart';
import '../voice/typed_capture.dart' show CaptureKind;
import '../voice/voice_shaper.dart';
import '../voice/when_parser.dart';
import 'onboarding_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  /// Home's sense of "now" (greeting, evening prompt, day line). Tests pin
  /// it so time-of-day features don't flip depending on when they run.
  @visibleForTesting
  static DateTime Function() clock = DateTime.now;

  /// The build whose release notes Home offers. Tests pin it.
  @visibleForTesting
  static int Function() appBuild = () => kAppBuild;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with WidgetsBindingObserver, TickerProviderStateMixin {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  final _storage = NoteStorage();
  final _habitStorage = HabitStorage();

  /// Null while loading, and when the saved habits can't be read: then the
  /// card stays away and nothing is written over them.
  HabitBook? _habits;

  /// Tells an open habit page that something changed.
  final _habitsChanged = ValueNotifier(0);

  List<Note> notes = [];
  String? _currentNoteId;
  bool _sortDesc = true;
  String _activeFilter = 'notes';
  String _sidebarState = 'expanded';
  String _searchQuery = '';
  String _currentTab = 'home';
  String? _activeTag;
  bool _showEditor = false;
  bool _contextPanelOpen = false;
  bool _commandPaletteOpen = false;

  /// Mobile dock minimized while the page scrolls down (reading), restored
  /// on scroll up, at the top, on tab change, or by tapping it.
  bool _dockCollapsed = false;

  /// "Swipe up on the dock" pill, shown until the sheet has been opened once
  /// (or the pill is dismissed). Teaches the gesture without a snackbar that
  /// could queue in front of an Undo.
  static const _dockHintKey = 'dock_swipe_hint_seen_v1';
  static const _dockHintFirstKey = 'dock_swipe_hint_first_v1';
  static const _dockHintDays = 3;

  /// Tasks finished today, for Home's acknowledgement ("2 done today").
  /// Stored as "epochDay:count" and reset by a new day.
  static const _doneTodayKey = 'done_today_v1';
  int _doneToday = 0;
  int _doneTodayDay = -1;

  /// Tasks finished per local epoch day, for Monday's look back. Kept for
  /// five weeks.
  static const _doneLogKey = 'done_log_v1';
  final Map<int, int> _doneLog = {};

  /// Tasks finished from Home today, for each section's done line.
  static const _homeDoneKey = 'home_done_today_v1';
  List<HomeDoneItem> _homeDone = [];
  int _homeDoneDay = -1;

  /// Captured payments waiting for one tap (see [ReviewItem]).
  List<ReviewItem> _review = [];

  /// Monday's recap was hidden on this local day.
  static const _recapHiddenKey = 'recap_hidden_v1';
  int _recapHiddenDay = -1;


  /// What Home calls you ("Good evening, Sam"). Local only, optional.
  static const _displayNameKey = 'display_name_v1';
  String? _displayName;

  /// Paydays and the optional budget per cutoff ("Until payday").
  PaydaySettings _payday = PaydaySettings.standard;
  CutoffBudget? _cutoffBudget;

  /// Home's week strip, folded away with the ⋯ beside the day.
  static const _weekOpenKey = 'home_week_open_v1';
  bool _weekOpen = true;

  /// The payday card was put away ("Later") on this local day.
  static const _paydaySeenKey = 'payday_card_seen_v1';
  int _paydaySeenDay = -1;

  /// "Left from today" was waved off ("Leave it") on this local day.
  static const _leftoverHiddenKey = 'leftover_dismissed_day_v1';
  int _leftoverHiddenDay = -1;
  bool _showDockHint = false;
  bool _isLoading = true;
  Object? _loadError;
  Timer? _persistTimer;
  List<String> _customCategories = [];
  List<String> _recentCategories = [];
  Future<void> _categoryWrite = Future.value();
  String _financePeriod = 'all';
  /// Simple mode's own scope. Advanced keeps [_financePeriod]; the two are
  /// deliberately separate because their defaults differ (month vs all).
  String _financeSimplePeriod = 'month';
  String _financeCurrency = 'all';
  // 'simple' | 'advanced' — Simple is the calm this-month default; Advanced
  // is the full dashboard. The choice is made during onboarding and lives
  // in the persisted shell state.
  String _financeMode = 'simple';
  bool _onboardingOpen = false;
  static const _onboardingCompleteKey = 'onboarding_flow_complete_v1';

  /// The introduction was opened from Settings, not by a first launch.
  bool _introReplay = false;

  /// The introduction on its way out, over a Home that is already in use:
  /// its dot flies to the full stop of the header's mark.
  bool _introLeaving = false;
  GlobalKey _introKey = GlobalKey();
  BuildContext? _markAt;

  /// Releases not looked at yet: Home's row, for a few days after an update.
  static const _updatesSeenKey = 'updates_seen_build_v1'; // int
  static const _updatesFirstKey = 'updates_row_first_v1'; // "build:epochDay"
  static const _updatesDays = 7;
  List<Release> _updates = const [];
  List<Budget> _budgets = [];
  Timer? _shellTimer;
  Timer? _savedResetTimer;
  Timer? _searchDebounce;
  late final AnimationController _shimmer;
  String _saveState = 'idle'; // idle | saving | saved
  static const _shellPrefsKey = 'shell_state_v1';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    HardwareKeyboard.instance.addHandler(_onHardwareKey);
    _shimmer = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();
    _loadAndHandleIntent();
    NotificationService.instance.taskReminderKeys.addListener(_onReminders);
    unawaited(
      NotificationService.instance.loadTaskReminderKeys().catchError((_) {}),
    );
  }

  /// Bells on Today's rows follow the stored reminders.
  void _onReminders() {
    if (mounted) setState(() {});
  }

  @override
  void setState(VoidCallback fn) {
    super.setState(fn);
    // Persist the workspace layout (open note, filter, tab, sidebar, sort,
    // finance scope) on any state change, debounced — instead of teaching
    // every navigation mutator about it.
    _shellTimer?.cancel();
    _shellTimer = Timer(const Duration(milliseconds: 750), _saveShellState);
  }

  Future<void> _saveShellState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _shellPrefsKey,
        jsonEncode({
          'noteId': _currentNoteId,
          'filter': _activeFilter,
          'tab': _currentTab,
          'sidebar': _sidebarState,
          'sortDesc': _sortDesc,
          'financePeriod': _financePeriod,
          'financeSimplePeriod': _financeSimplePeriod,
          'financeCurrency': _financeCurrency,
          'financeMode': _financeMode,
          'showEditor': _showEditor,
        }),
      );
    } catch (_) {}
  }

  void _applyShellState(SharedPreferences prefs) {
    final raw = prefs.getString(_shellPrefsKey);
    if (raw == null) return;
    try {
      final data = jsonDecode(raw) as Map<String, dynamic>;
      final noteId = data['noteId'] as String?;
      if (noteId != null &&
          notes.any((n) => n.id == noteId && !n.isDeleted && !n.isArchived)) {
        _currentNoteId = noteId;
        _showEditor = data['showEditor'] == true;
      }
      final filter = data['filter'] as String?;
      if (filter != null) _activeFilter = filter;
      final tab = data['tab'] as String?;
      if (tab != null) _currentTab = tab;
      final sidebar = data['sidebar'] as String?;
      if (sidebar != null) _sidebarState = sidebar;
      _sortDesc = data['sortDesc'] as bool? ?? _sortDesc;
      final period = data['financePeriod'] as String?;
      if (period != null) _financePeriod = period;
      final simplePeriod = data['financeSimplePeriod'] as String?;
      if (simplePeriod != null) _financeSimplePeriod = simplePeriod;
      final currency = data['financeCurrency'] as String?;
      if (currency != null) _financeCurrency = currency;
      final financeMode = data['financeMode'] as String?;
      if (financeMode == 'simple' || financeMode == 'advanced') {
        _financeMode = financeMode!;
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    HardwareKeyboard.instance.removeHandler(_onHardwareKey);
    NotificationService.instance.taskReminderKeys.removeListener(_onReminders);
    _shimmer.dispose();
    _habitsChanged.dispose();
    _persistTimer?.cancel();
    _shellTimer?.cancel();
    _savedResetTimer?.cancel();
    _searchDebounce?.cancel();
    _saveShellState();
    unawaited(_storage.save(notes).catchError((_) {}));
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Widget taps and notification taps that arrive while the app is
    // already running used to be dropped (getIntent was only polled during
    // cold start). Re-check on every resume. Paused/inactive is also the
    // last safe moment to flush edits before Android can kill the process.
    if (state == AppLifecycleState.resumed) {
      if (!_isLoading) {
        // A habit's "today" may have passed while the app was away.
        setState(() {});
        _habitsChanged.value++;
        // Recurring entries used to materialize only on a cold start: an app
        // left in the background across the 1st never showed the new rent.
        _generateRecurringEntries();
        unawaited(_drainWidgetToggles().then(
          (_) => _storage.refreshWidgets(notes).catchError((_) {}),
        ));
        unawaited(_drainHabitTaps());
        unawaited(
          Region.load().then((changed) {
            if (changed && mounted) setState(() {});
          }),
        );
      }
      _consumePendingAction();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      if (_persistTimer?.isActive ?? false) {
        _persistTimer?.cancel();
        unawaited(_storage.save(notes).catchError((_) {}));
      }
      _shellTimer?.cancel();
      _saveShellState();
    }
  }

  Future<void> _loadAndHandleIntent() async {
    try {
      final hasData = await _storage.hasSavedData();
      if (hasData) {
        final result = await _storage.loadResult();
        if (result.hasError) throw result.error!;
        if (mounted) setState(() => notes = result.items);

        final budgetResult = await _storage.loadBudgetsResult();
        if (budgetResult.hasError) throw budgetResult.error!;
        if (mounted) setState(() => _budgets = budgetResult.items);
        // Before any save below (recurring entries, onboarding) rewrites the
        // widget payload from notes that don't have the home-screen ticks yet.
        await _drainWidgetToggles();
      } else {
        final data = createOnboardingData(
          at: HomeScreen.clock(),
          voice: VoiceMemo.isSupported(),
          // At this width the desktop layout has no + button.
          capture: !mounted || MediaQuery.sizeOf(context).width < 1024,
        );
        if (mounted) {
          setState(() {
            notes = data.notes;
            _budgets = data.budgets;
            _activeFilter = 'home';
            _currentTab = 'home';
            _currentNoteId = null;
            _showEditor = false;
            _contextPanelOpen = false;
          });
        }
        await Future.wait([
          _storage.save(data.notes),
          _storage.saveBudgets(data.budgets),
        ]);
      }

      await _loadHabits();
      _purgeExpiredTrash();

      final prefs = await SharedPreferences.getInstance();
      final onboardingChanged = _retireFinishedStarter();
      await prefs.setBool('onboarded_v1', true);
      if (onboardingChanged) _persistNow();

      _generateRecurringEntries();
      _showDockHint = !(prefs.getBool(_dockHintKey) ?? false);
      if (_showDockHint) {
        // The tip has its few days, then retires for good: it sits over the
        // page, so it must not live there forever.
        final today = DateTime.now().millisecondsSinceEpoch ~/ 86400000;
        final first = prefs.getInt(_dockHintFirstKey);
        if (first == null) {
          await prefs.setInt(_dockHintFirstKey, today);
        } else if (today - first >= _dockHintDays) {
          _showDockHint = false;
          await prefs.setBool(_dockHintKey, true);
        }
      }
      final build = HomeScreen.appBuild();
      if (!hasData) {
        // A new install has nothing to catch up on.
        await _saveUpdatesSeen(prefs);
      } else {
        final unseen = unseenReleases(
          lastSeen: prefs.getInt(_updatesSeenKey),
          build: build,
          phone: VoiceMemo.isSupported(),
        );
        if (unseen.isNotEmpty) {
          final today = localEpochDay(HomeScreen.clock());
          final first = (prefs.getString(_updatesFirstKey) ?? '').split(':');
          var since = first.length == 2 && first[0] == '$build'
              ? int.tryParse(first[1])
              : null;
          // Written while the clock was ahead: it would never run out.
          if (since != null && since > today) since = null;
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
      final doneRaw = (prefs.getString(_doneTodayKey) ?? '').split(':');
      if (doneRaw.length == 2) {
        _doneTodayDay = int.tryParse(doneRaw[0]) ?? -1;
        _doneToday = int.tryParse(doneRaw[1]) ?? 0;
      }
      try {
        final log = jsonDecode(prefs.getString(_doneLogKey) ?? '{}') as Map;
        log.forEach((day, count) {
          final d = int.tryParse('$day');
          if (d != null && count is int) _doneLog[d] = count;
        });
      } catch (_) {}
      // Builds before the log kept only today's count; start from it.
      if (_doneTodayDay >= 0 && _doneToday > 0) {
        _doneLog.putIfAbsent(_doneTodayDay, () => _doneToday);
      }
      _review = decodeReviewQueue(prefs.getString(reviewQueueKey));
      try {
        final j = jsonDecode(prefs.getString(_homeDoneKey) ?? '{}') as Map;
        _homeDoneDay = j['day'] is int ? j['day'] as int : -1;
        _homeDone = [
          for (final e in (j['items'] as List? ?? const []))
            ?HomeDoneItem.fromJson(e),
        ];
      } catch (_) {}
      _recapHiddenDay = prefs.getInt(_recapHiddenKey) ?? -1;
      _paydaySeenDay = prefs.getInt(_paydaySeenKey) ?? -1;
      _weekOpen = prefs.getBool(_weekOpenKey) ?? true;
      _leftoverHiddenDay = prefs.getInt(_leftoverHiddenKey) ?? -1;
      try {
        final pay = prefs.getString(PaydaySettings.prefsKey);
        if (pay != null) {
          _payday = PaydaySettings.fromJson(
            jsonDecode(pay) as Map<String, dynamic>,
          );
        }
        final budget = prefs.getString(CutoffBudget.prefsKey);
        if (budget != null) {
          _cutoffBudget = CutoffBudget.fromJson(
            jsonDecode(budget) as Map<String, dynamic>,
          );
        }
      } catch (_) {
        // A damaged setting falls back to the 15th/30th and no budget.
      }
      final name = prefs.getString(_displayNameKey)?.trim();
      _displayName = (name == null || name.isEmpty) ? null : name;
      final cats = prefs.getStringList('custom_categories') ?? [];
      final recent = prefs.getStringList('recent_categories') ?? [];
      if (mounted) {
        setState(() {
          _customCategories = cats;
          _recentCategories = recent;
          _applyShellState(prefs);
        });
      }

      await _syncNotifications(checkBudgets: true);

      if (!mounted) return;
      setState(() => _isLoading = false);
      // First launch (and once per major update if the flow has never been
      // completed): show the introduction before the workspace.
      if (!(prefs.getBool(_onboardingCompleteKey) ?? false)) {
        setState(() => _onboardingOpen = true);
      }
      await _drainWidgetToggles();
      unawaited(_storage.refreshWidgets(notes).catchError((_) {}));
      await _drainStashedActions();
      await _consumePendingAction();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadError = error;
        _isLoading = false;
      });
    }
  }

  bool _consumingIntent = false;

  /// Widget actions that arrived while the initial load was still running.
  /// The Kotlin side pops intents off a queue, so they are stashed here
  /// instead of being dropped and drained once loading finishes.
  final List<String> _stashedActions = [];

  /// Single consumer for widget and notification actions, called on cold
  /// start and on every resume so warm taps are no longer dropped (and a
  /// consumed action cannot fire a second time on the next launch).
  Future<void> _consumePendingAction() async {
    if (_consumingIntent) return;
    _consumingIntent = true;
    try {
      const channel = MethodChannel('com.z4yed.typed/widget');
      String? action = await _pullWidgetIntent(channel);
      action ??= await NotificationService.consumePendingAction();
      // The native side queues actions; drain until the queue is empty.
      while (action != null) {
        if (!mounted) return;
        if (_isLoading) {
          _stashedActions.add(action);
        } else {
          _handleIntentAction(action);
        }
        action = await _pullWidgetIntent(channel);
      }
    } finally {
      _consumingIntent = false;
    }
  }

  Future<String?> _pullWidgetIntent(MethodChannel channel) async {
    try {
      return await channel.invokeMethod<String>('getIntent');
    } on PlatformException {
      // Widget intents are optional on non-Android platforms.
      return null;
    } on MissingPluginException {
      // Widget intents are optional on non-Android platforms.
      return null;
    }
  }

  /// Written by the Android to-do widget (WidgetActionActivity.kt), which
  /// ticks items on the home screen without opening the app.
  static const _widgetTogglesKey = 'widget_pending_toggles_v1';

  /// Applies to-do toggles made on the home-screen widget since the last
  /// load or resume. Each carries the item's state at tap time, so replaying
  /// one that already landed is a no-op.
  Future<void> _drainWidgetToggles() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      // The native side wrote behind the plugin's in-memory cache.
      await prefs.reload();
      final raw = prefs.getString(_widgetTogglesKey);
      if (raw == null || raw.isEmpty) return;
      await prefs.remove(_widgetTogglesKey);
      for (final toggle in jsonDecode(raw) as List) {
        if (toggle is! Map) continue;
        final id = toggle['id'];
        final text = toggle['text'];
        if (id is! String || text is! String) continue;
        _toggleChecklistByContent(
          id,
          text,
          expectedDone: toggle['done'] is bool ? toggle['done'] as bool : null,
        );
      }
    } catch (_) {
      // Optional, Android-only channel; a bad payload must not block launch.
    }
  }

  /// Runs the stashed actions once the initial load has completed.
  Future<void> _drainStashedActions() async {
    while (_stashedActions.isNotEmpty && mounted) {
      _handleIntentAction(_stashedActions.removeAt(0));
    }
  }

  void _handleIntentAction(String intentAction) {
    if (_onboardingOpen) {
      // Widget taps during the introduction are processed right after it
      // closes instead of firing underneath it.
      _stashedActions.add(intentAction);
      return;
    }
    if (intentAction == 'new') {
      _openTemplatePicker();
    } else if (intentAction == 'voice') {
      // Widget mic, app-icon shortcut or quick-settings tile.
      if (VoiceMemo.isSupported()) _openVoiceMemo();
    } else if (intentAction == 'expense') {
      _quickAddEntry();
    } else if (intentAction == 'income') {
      _quickAddIncome();
    } else if (intentAction == 'finance') {
      _setFilter('finance');
    } else if (intentAction == 'newHabit') {
      // The free space under the Habits widget's week.
      if (_habits != null) {
        Navigator.of(context).popUntil((r) => r.isFirst);
        _newHabit();
      }
    } else if (intentAction.startsWith('habit:')) {
      // A reminder, or a habit's row on the Today widget.
      final id = intentAction.substring(6);
      final habit = _habits?.active.where((h) => h.id == id).firstOrNull;
      if (habit != null) {
        Navigator.of(context).popUntil((r) => r.isFirst);
        _openHabit(habit, from: 'Home');
      }
    } else if (intentAction.startsWith('open:')) {
      final id = intentAction.substring(5);
      if (notes.any((n) => n.id == id)) {
        _selectNote(id);
      }
    } else if (intentAction.startsWith('toggle:')) {
      // "toggle:<id>:<encodedText>[:<doneAtTap>]" — the done-at-tap flag is
      // set by the widget; a replayed stale dispatch whose target line is
      // already in the post-toggle state is ignored.
      final parts = intentAction.substring(7).split(':');
      if (parts.isNotEmpty && parts[0].isNotEmpty && parts.length > 1) {
        final expectedDone = parts.length > 2 ? parts[2] == '1' : null;
        _toggleChecklistByContent(
          parts[0],
          Uri.decodeComponent(parts[1]),
          expectedDone: expectedDone,
        );
      }
    }
  }

  /// Toggles the first checklist line whose text matches [text]; used by
  /// the Android to-do widget's checkbox, which carries the note id and the
  /// item text rather than a fragile positional index. [expectedDone] is the
  /// item's state at tap time — when the line has already been toggled since
  /// (a stale or replayed dispatch), the request is skipped.
  void _toggleChecklistByContent(String noteId, String text, {bool? expectedDone}) {
    final note = _noteById(noteId);
    if (note == null) return;
    final lines = note.content.split('\n');
    final marker = RegExp(r'^(\s*[-*+]\s+\[)([ xX])(\]\s+.*)$');
    for (var i = 0; i < lines.length; i++) {
      final m = marker.firstMatch(lines[i]);
      if (m == null || stripInlineMarkdown(m.group(3)!.substring(1)) != stripInlineMarkdown(text)) {
        continue;
      }
      final checked = m.group(2) != ' ';
      // Not in the tapped state: either a duplicate line with the same text
      // (keep looking) or a stale replay (no line matches; nothing happens).
      if (expectedDone != null && checked != expectedDone) {
        continue;
      }
      lines[i] = '${m.group(1)}${checked ? ' ' : 'x'}${m.group(3)}';
      note.content = lines.join('\n');
      note.updatedAt = DateTime.now();
      _countDone(!checked);
      _persistNow();
      if (mounted) setState(() {});
      return;
    }
  }

  void _onCategoryUsed(String category) {
    _recentCategories = [
      category,
      ..._recentCategories.where((c) => c != category).take(19),
    ];
    if (!_customCategories.contains(category) &&
        !kDefaultCategories.contains(category)) {
      _customCategories = [..._customCategories, category];
    }
    _categoryWrite = _categoryWrite
        .then((_) async {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setStringList('recent_categories', _recentCategories);
          await prefs.setStringList('custom_categories', _customCategories);
        })
        .catchError((_) {});
  }

  /// Trashed notes are permanently removed after 30 days — a retention
  /// policy, so trash does not grow forever while still forgiving an
  /// accidental delete for a full month. Runs once per launch.
  void _purgeExpiredTrash() {
    final cutoff = DateTime.now().subtract(const Duration(days: 30));
    final expired = notes
        .where((n) => n.isDeleted && n.updatedAt.isBefore(cutoff))
        .toList();
    if (expired.isEmpty) return;
    notes.removeWhere((n) => n.isDeleted && n.updatedAt.isBefore(cutoff));
    if (_currentNoteId != null && expired.any((n) => n.id == _currentNoteId)) {
      _currentNoteId = null;
      _showEditor = false;
    }
    _persistNow();
  }

  void _generateRecurringEntries() {
    final today = DateTime.now();
    var changed = false;

    for (final note in notes) {
      if (!isFinanceNote(note)) continue;
      for (final entry in note.amounts.toList()) {
        if (!entry.isRecurring || entry.recurInterval == null) continue;
        if (entry.lastGenerated == null) {
          entry.lastGenerated = entry.date;
          changed = true;
        }
        for (final date in plannedOccurrences(
          anchor: entry.date,
          interval: entry.recurInterval!,
          lastGenerated: entry.lastGenerated!,
          today: today,
          end: entry.recurEnd,
        )) {
          note.amounts.add(
            MoneyEntry(
              id: generateId('m'),
              amount: entry.amount,
              category: entry.category,
              date: date,
              note: entry.note,
              paymentMethod: entry.paymentMethod,
              currency: entry.currency,
              type: entry.type,
            ),
          );
          entry.lastGenerated = date;
          changed = true;
        }
      }
    }
    if (changed) {
      _persistNow();
      if (mounted) setState(() {});
    }
  }

  void _addBudget(Budget budget) {
    setState(() {
      final index = _budgets.indexWhere((b) => b.id == budget.id);
      if (index == -1) {
        _budgets = [..._budgets, budget];
      } else {
        final updated = [..._budgets];
        updated[index] = budget;
        _budgets = updated;
      }
    });
    _storage.saveBudgets(_budgets);
    _syncNotifications(checkBudgets: true);
  }

  void _removeBudget(Budget budget) {
    showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete budget?'),
        content: Text('Remove the ${budget.category} budget?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    ).then((confirmed) {
      if (confirmed != true || !mounted) return;
      setState(
        () => _budgets = _budgets.where((b) => b.id != budget.id).toList(),
      );
      _storage.saveBudgets(_budgets);
      _syncNotifications(checkBudgets: true);
    });
  }

  /// The default destination for dashboard quick-adds: ONE note per calendar
  /// month holding both directions, e.g. "Finance — September 2026". Existing
  /// per-day "Quick …" notes are left untouched and still count toward
  /// totals, because the dashboard aggregates across every finance note.
  ///
  /// A missing monthly note is returned as an unsaved draft: the caller
  /// inserts it on the first actual save, so opening quick-add and cancelling
  /// no longer leaves an empty note behind (in the list and on the Android
  /// Recent widget).
  Note _monthlyFinanceNoteOrDraft() {
    final today = DateTime.now();
    final label = 'Finance — ${monthName(today.month)} ${today.year}';
    for (final n in notes) {
      if (n.isArchived || n.isDeleted) continue;
      if (!isFinanceNote(n)) continue;
      if (n.title == label) return n;
    }
    final note = Note(
      id: generateId('n'),
      title: label,
      content: '',
      tags: ['finance'],
      // The note holds both directions; per-entry `type` is what actually
      // decides income vs expense. 'expense' keeps isFinanceNote true and
      // matches the existing seed notes.
      type: 'expense',
      currency: 'PHP',
    );
    return note;
  }

  void _quickAddEntry() => _quickAddTransaction('expense');

  void _quickAddIncome() => _quickAddTransaction('income');

  /// Dock Create on the Finance tab: the 1-tap expense/income chooser
  /// (moved from the removed note-list quick-add FAB).
  void _showFinanceQuickSheet() {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(Icons.arrow_downward, color: context.colors.destructive),
              title: const Text('Add expense'),
              subtitle: const Text('Record money leaving your accounts'),
              onTap: () {
                Navigator.pop(sheetContext);
                _quickAddEntry();
              },
            ),
            ListTile(
              leading: Icon(Icons.arrow_upward, color: context.colors.income),
              title: const Text('Add income'),
              subtitle: const Text('Record money coming in'),
              onTap: () {
                Navigator.pop(sheetContext);
                _quickAddIncome();
              },
            ),
          ],
        ),
      ),
    );
  }

  /// Single mobile create affordance: context-aware by tab.
  void _onDockCreate() {
    if (_currentTab == 'finance') {
      _showFinanceQuickSheet();
    } else {
      _openCreateMenu();
    }
  }

  /// + → Task: type a line and it sorts itself into a task, money or a note
  /// (the voice sheet, with a keyboard).
  void _openQuickAdd({String text = '', CaptureKind? kind}) => TypeSheet.show(
    context,
    currencySymbol: currencySymbol(
      _financeCurrency != 'all' ? _financeCurrency : 'PHP',
    ),
    onAddTasks: (tasks, spends) => _captureTasks(tasks, spends: spends),
    onLogSpends: _logVoiceSpends,
    onSaveNote: _captureNote,
    onHabit: _habits == null ? null : (text) => _newHabit(name: text),
    initialText: text,
    initialKind: kind,
  );

  // ── Habits ──────────────────────────────────────────────────────────

  int get _habitToday => epochDayOf(HomeScreen.clock());

  Future<void> _loadHabits() async {
    try {
      final book = await _habitStorage.load();
      // Undo is long gone by the next day.
      final swept = book.sweepDeleted(
        DateTime.now().millisecondsSinceEpoch - Duration.millisecondsPerDay,
      );
      if (swept > 0) await _habitStorage.save(book);
      if (await HabitWidget.drain(book)) await _habitStorage.save(book);
      if (mounted) setState(() => _habits = book);
      await HabitWidget.push(book, _habitToday);
      await _checkReminders();
    } on HabitStorageException {
      _showSnackBar(
        'Your habits couldn’t be read. They were left as they are.',
        error: true,
      );
    }
  }

  /// Habits ticked on a widget or a reminder while the app was away.
  Future<void> _drainHabitTaps() async {
    final book = _habits;
    if (book == null) return;
    final changed = await HabitWidget.drain(book);
    if (!mounted) return;
    if (changed) {
      setState(() {});
      _habitsChanged.value++;
      _saveHabits();
    } else {
      // A new day, or an update that changed what is handed over.
      await HabitWidget.push(book, _habitToday);
    }
    await _checkReminders();
  }

  /// A reminder was held back by the phone: Home offers the way out.
  bool _reminderHelp = false;

  Future<void> _checkReminders() async {
    final help = await ReminderHealth.needsHelp();
    if (mounted && help != _reminderHelp) setState(() => _reminderHelp = help);
  }

  void _openReminderHelp() {
    setState(() => _reminderHelp = false);
    unawaited(ReminderHealth.seen());
    unawaited(showReminderHelp(context));
  }

  void _hideReminderHelp() {
    setState(() => _reminderHelp = false);
    unawaited(ReminderHealth.hide());
  }

  Future<void> _allowReminders() async {
    if (await NotificationService.instance.requestPermission()) return;
    _showSnackBar(
      'Notifications are blocked. Allow them for Typed in system settings.',
      error: true,
    );
  }

  void _changeHabits(void Function(HabitBook book) change) {
    final book = _habits;
    if (book == null) return;
    setState(() => change(book));
    _habitsChanged.value++;
    _saveHabits();
  }

  void _saveHabits() {
    final book = _habits;
    if (book == null) return;
    _habitStorage.save(book).catchError((Object error) {
      _showSnackBar('Could not save to storage: $error', error: true);
    });
    unawaited(HabitWidget.push(book, _habitToday));
  }

  /// The ring: one more of a counted habit, otherwise done or not done.
  void _tickHabit(Habit habit) {
    final today = _habitToday;
    final before = habit.amountOn(today);
    final undoing = habit.isDoneOn(today);
    _changeHabits(
      (book) => habit.isCounted && !undoing
          ? book.step(habit, today, 1)
          : book.toggle(habit, today),
    );
    // One tap on a full count clears all of it.
    if (undoing && habit.isCounted) {
      _showSnackBar(
        '${habit.name} cleared for today',
        onUndo: () =>
            _changeHabits((book) => book.setAmount(habit, today, before)),
      );
    }
  }

  void _finishHabit(Habit habit) {
    final today = _habitToday;
    final before = habit.days[today];
    _changeHabits((book) => book.markDone(habit, today));
    _showSnackBar(
      'Done: ${habit.name}',
      onUndo: () => _changeHabits((book) {
        if (!habit.isDoneOn(today)) return;
        book.toggle(habit, today);
        if (before != null) habit.days[today] = before;
      }),
    );
  }

  /// Home's check and +: the last of a counted habit, and any other tick,
  /// can be undone from the snackbar, as its row is about to leave.
  void _tickHabitOnHome(Habit habit) {
    final today = _habitToday;
    if (habit.isCounted && habit.amountOn(today) + 1 < habit.goal) {
      _tickHabit(habit);
    } else {
      _finishHabit(habit);
    }
  }

  void _openHabit(Habit habit, {required String from}) {
    final book = _habits;
    if (book == null) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => HabitPage(
          habit: habit,
          book: book,
          changes: _habitsChanged,
          today: () => _habitToday,
          from: from,
          change: _changeHabits,
          onTick: () => _tickHabit(habit),
          onEdit: () => _editHabit(habit),
          onAnswer: (score) {
            final day = _habitToday;
            _changeHabits((book) => book.answerCheck(habit, day, score));
            _showSnackBar(
              'Answer saved',
              onUndo: () => _changeHabits(
                (_) => habit.checks.removeWhere((a) => a.epochDay == day),
              ),
            );
          },
        ),
      ),
    );
  }

  void _newHabit({String name = ''}) => HabitSheet.show(
    context,
    initialName: name,
    onSave: (d) {
      late final Habit habit;
      _changeHabits(
        (book) => habit = book.create(
          name: d.name,
          cue: d.cue,
          remindTimes: [?d.time],
          remind: d.remind,
          keepReminder: d.keepReminder,
          frequency: d.frequency,
          customDays: d.customDays,
          timesPerWeek: d.timesPerWeek,
          target: d.target,
          unit: d.unit,
          today: _habitToday,
        ),
      );
      _showSnackBar(
        'Habit added',
        onUndo: () => _changeHabits((book) => book.delete(habit)),
      );
      if (d.remind) _allowReminders();
    },
    onOtherKind: (kind, text) => _openQuickAdd(text: text, kind: kind),
  );

  void _editHabit(Habit habit) => HabitSheet.show(
    context,
    habit: habit,
    onSave: (d) {
      final asks = d.remind && !habit.remind;
      _changeHabits((book) {
      habit
        ..name = d.name
        ..cue = d.cue
        // The sheet shows the first time; any others stay.
        ..remindTimes = [?d.time, ...habit.remindTimes.skip(1)]
        ..remind = d.remind
        ..remindAnyway = d.remindAnyway
        ..keepReminder = d.keepReminder
        ..frequency = d.frequency
        ..customDays = d.customDays
        ..timesPerWeek = d.timesPerWeek
        ..unit = d.unit;
      book.setTarget(habit, d.target);
    });
      if (asks) _allowReminders();
    },
    onDelete: () {
      _changeHabits((book) => book.delete(habit));
      _showSnackBar(
        'Deleted ${habit.name}',
        onUndo: () => _changeHabits((book) => book.restore(habit)),
      );
    },
  );

  HabitsCard? _buildHabitsCard() {
    final book = _habits;
    if (book == null) return null;
    return HabitsCard(
      habits: book.active,
      today: _habitToday,
      onTick: _tickHabit,
      onDone: _finishHabit,
      onOpen: (h) => _openHabit(h, from: 'Tasks'),
      onNew: _newHabit,
      onLookBack: _openHabitsOverview,
    );
  }

  void _openHabitsOverview() {
    if (_habits == null) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => HabitsOverview(
          book: () => _habits!,
          changes: _habitsChanged,
          today: () => _habitToday,
          onOpenHabit: (h) => _openHabit(h, from: 'Habits'),
          onOpenGoal: _editGoal,
          onAddToGoal: _addToGoal,
          onNewGoal: _newGoal,
        ),
      ),
    );
  }

  // ── Goals ───────────────────────────────────────────────────────────

  void _newGoal() {
    final book = _habits;
    if (book == null) return;
    GoalSheet.show(
      context,
      habits: book.active,
      now: HomeScreen.clock(),
      hue: book.nextColor,
      onSave: (d) {
        late final Goal goal;
        _changeHabits(
          (book) => goal = book.addGoal(
            Goal(
              id: generateId('g_'),
              title: d.title,
              verb: d.verb,
              unit: d.unit,
              targetValue: d.target.toDouble(),
              step: d.step,
              habitId: d.habitId,
              color: d.hue.name,
              due: epochDayOf(d.due),
              createdAt: _habitToday,
            ),
          ),
        );
        _showSnackBar(
          'Goal added',
          onUndo: () => _changeHabits((book) => book.goals.remove(goal)),
        );
      },
    );
  }

  void _editGoal(Goal goal) {
    final book = _habits;
    if (book == null) return;
    if (goal.tracking == GoalTracking.milestone) {
      GoalStepsSheet.show(
        context,
        goal: goal,
        onTick: (m) => _changeHabits((_) {
          m.isDone = !m.isDone;
          goal.isCompleted = goal.milestones.every((m) => m.isDone);
        }),
        onDelete: () => _deleteGoal(goal),
      );
      return;
    }
    GoalSheet.show(
      context,
      goal: goal,
      // The habit it has stays on offer, archived or not.
      habits: [
        ...book.active,
        for (final h in book.archived)
          if (h.id == goal.habitId) h,
      ],
      now: HomeScreen.clock(),
      hue: book.hueOfGoal(goal),
      onSave: (d) => _changeHabits((_) {
        goal
          ..title = d.title
          ..verb = d.verb
          ..unit = d.unit
          ..targetValue = d.target.toDouble()
          ..step = d.step
          ..habitId = d.habitId
          ..color = d.hue.name
          ..due = epochDayOf(d.due)
          // A part of one (Trackd allowed it) survives an untouched count.
          ..setCurrent(
            d.soFar == goal.currentValue.round()
                ? goal.currentValue
                : d.soFar!.toDouble(),
          );
      }),
      onDelete: () => _deleteGoal(goal),
    );
  }

  void _deleteGoal(Goal goal) {
    _changeHabits((book) => book.goals.remove(goal));
    _showSnackBar(
      'Deleted ${goal.title}',
      onUndo: () => _changeHabits((book) => book.goals.add(goal)),
    );
  }

  void _addToGoal(Goal goal) {
    final before = goal.currentValue;
    _changeHabits((_) => goal.moveBy(1));
    _showSnackBar(
      goal.isCompleted
          ? '${goal.title}: you did it!'
          : 'Added ${grouped(goal.step)} to ${goal.title}',
      onUndo: () => _changeHabits((_) => goal.setCurrent(before)),
    );
  }

  /// A Trackd backup picked in Import: its habits join the ones here and
  /// the notes are left alone.
  Future<void> _importTrackd(String raw) async {
    final book = _habits;
    if (book == null) return;
    // Into a copy, so the question comes before anything changes.
    final merged = HabitBook.fromJson(
      jsonDecode(jsonEncode(book.toJson())) as Map<String, dynamic>,
    );
    final found = TrackdImport.importInto(merged, raw);
    String count(int n, String what) => '$n $what${n == 1 ? '' : 's'}';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Bring in your Trackd habits?'),
        content: Text(
          '${count(found.habits, 'habit')} with ${count(found.days, 'day')} '
          'of history. Your notes stay as they are.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Bring in'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _habits = merged);
    _saveHabits();
    _showSnackBar('Added ${count(found.habits, 'habit')} from Trackd');
    if (merged.active.any((h) => h.remind)) await _allowReminders();
  }

  /// Home capture -> a new note. A short single line becomes the title; a
  /// longer thought keeps its full text as the body under a trimmed title.
  void _captureNote(String text) {
    final body = text.trim();
    final lines = body.split('\n');
    final first = lines.first.trim();
    final single = lines.length == 1 && first.length <= 60;
    String title = first;
    if (first.length > 60) {
      final cut = first.lastIndexOf(' ', 57);
      title = '${first.substring(0, cut > 20 ? cut : 57)}…';
    }
    final note = Note(
      id: generateId('n'),
      title: title,
      content: single ? '' : body,
      tags: [],
    );
    setState(() => notes.insert(0, note));
    _persistNow();
    _showSnackBar(
      'Saved to Notes',
      onUndo: () {
        setState(() => notes.removeWhere((n) => n.id == note.id));
        _persistNow();
      },
    );
  }

  /// The + menu: Speak, Task, Expense, Note (docs/VISUAL-IDENTITY.md).
  void _openCreateMenu() {
    showCreateMenu(
      context,
      items: [
        if (VoiceMemo.isSupported())
          CreateMenuItem(
            icon: Icons.mic_rounded,
            label: 'Speak',
            primary: true,
            onTap: _openVoiceMemo,
          ),
        CreateMenuItem(
          icon: Icons.check_circle_outline_rounded,
          label: 'Task',
          onTap: _openQuickAdd,
        ),
        CreateMenuItem(
          icon: Icons.arrow_downward_rounded,
          label: 'Expense',
          onTap: () => _quickAddTransaction('expense', stay: true),
        ),
        CreateMenuItem(
          icon: Icons.edit_note_rounded,
          label: 'Note',
          onTap: _openTemplatePicker,
        ),
      ],
    );
  }

  /// [stay]: log from where you are (the + menu) instead of moving to the
  /// Finance tab first.
  void _quickAddTransaction(String type, {bool stay = false}) {
    var note = _monthlyFinanceNoteOrDraft();
    // Quick-add inherits the workspace's currency scope (05-C2): logging money while
    // scoped to USD must not silently create a PHP entry. 'all' (and simple mode,
    // which has no scope selector) falls back to the destination note's currency.
    final effectiveScope = _effectiveFinanceCurrency;
    final scopeCurrency =
        effectiveScope != 'all' ? effectiveScope : note.currency;
    // Stay on the dashboard: the editor is deliberately NOT opened, so the
    // totals update in place behind the sheet instead of navigating away.
    if (!stay) {
      setState(() {
        _activeFilter = 'finance';
        _currentTab = 'finance';
      });
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      EntrySheet.show(
        context,
        onSave: (entry) {
          if (!notes.any((n) => n.id == note.id)) notes.insert(0, note);
          // The sheet parsed the amount in the scope currency. Unless the
          // entry says so explicitly it would inherit the destination note's
          // currency: a USD-scoped add landed as PHP, and a PHP amount moved
          // to a JPY note was read as 100x yen.
          final parsedIn = entry.currency ?? scopeCurrency;
          if (parsedIn != note.currency) entry.currency = parsedIn;
          note.amounts.add(entry);
          note.updatedAt = DateTime.now();
          _persistNow();
          setState(() {});
          HapticFeedback.lightImpact();
          _showLogLandingSnackBar(entry, note);
        },
        currencySymbol: currencySymbol(scopeCurrency),
        noteCurrency: scopeCurrency,
        // Prefill the form from the button the user clicked, not from the
        // note's own type — the monthly note holds both directions.
        noteType: type,
        customCategories: _customCategories,
        recentCategories: _recentCategories,
        onCategoryUsed: _onCategoryUsed,
        destinationLabel: note.title,
        onChangeDestination: () async {
          final picked = await _pickFinanceNoteDestination(note);
          if (picked == null) return null;
          note = picked;
          return picked.title;
        },
      );
    });
  }

  /// Destination picker shown from the quick-add form's "Change" affordance.
  /// Returns the chosen finance note, or null when dismissed. Lists existing
  /// finance notes only — it never creates one.
  Future<Note?> _pickFinanceNoteDestination(Note current) {
    final candidates = notes
        .where((n) => isFinanceNote(n) && !n.isArchived && !n.isDeleted)
        .toList();
    // The monthly note may still be an unsaved draft; keep it pickable.
    if (!candidates.any((n) => n.id == current.id)) candidates.insert(0, current);
    final c = context.colors;
    return showModalBottomSheet<Note>(
      context: context,
      backgroundColor: c.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.panel)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Text(
                'Save to',
                style: TextStyle(
                  fontSize: AppType.t12,
                  fontWeight: FontWeight.w600,
                  color: c.muted,
                ),
              ),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final n in candidates)
                    ListTile(
                      dense: true,
                      leading: Icon(
                        n.id == current.id
                            ? Icons.radio_button_checked
                            : Icons.radio_button_unchecked,
                        size: 18,
                        color: n.id == current.id ? c.accent : c.muted,
                      ),
                      title: Text(
                        n.title.isEmpty ? 'Untitled' : n.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: AppType.t13_5),
                      ),
                      subtitle: Text(
                        '${n.amounts.length} '
                        '${n.amounts.length == 1 ? 'entry' : 'entries'}',
                        style: TextStyle(fontSize: AppType.t11, color: c.muted),
                      ),
                      onTap: () => Navigator.pop(sheetContext, n),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Progress-centric confirmation after a quick-add: the entry amount in its
  /// own currency, then the running total for the entry's month in the
  /// dominant currency ("₱185.50 logged · September: ₱9,325.75 out").
  /// Never sums across currencies — the total is dominant-currency only.
  void _showLogLandingSnackBar(MoneyEntry entry, Note note) {
    final entryCurrency = entry.currency ?? note.currency;
    final amount = formatMinorAmount(entry.amount, entryCurrency);
    final (hasData, spent, earned, dominant, _) =
        _monthFinanceTotals(entry.date);
    if (!hasData) {
      _showSnackBar('$amount logged');
      return;
    }
    if (entry.type == kTransfer) {
      _showSnackBar('Transfer logged · $amount');
      return;
    }
    final isIncome = (entry.type ?? note.type) == 'income';
    final total = formatMinorAmount(isIncome ? earned : spent, dominant);
    final month = monthName(entry.date.month);
    _showSnackBar(
      '$amount logged · $month: $total ${isIncome ? 'in' : 'out'}',
    );
  }

  /// Removes one money entry, with Undo. Id-based, mirroring editor.dart
  /// _removeEntry: a captured index can go stale before the delete lands.
  void _deleteEntry(String noteId, String entryId) {
    final note = _noteById(noteId);
    if (note == null) return;
    final index = note.amounts.indexWhere((e) => e.id == entryId);
    if (index == -1) return;
    final removed = note.amounts.removeAt(index);
    note.updatedAt = DateTime.now();
    _persistNow();
    setState(() {});
    _showSnackBar(
      'Entry deleted',
      onUndo: () {
        if (note.amounts.any((e) => e.id == removed.id)) return;
        note.amounts.insert(index.clamp(0, note.amounts.length), removed);
        _persistNow();
        if (mounted) setState(() {});
      },
    );
  }

  /// Edit a single entry in place from a dashboard transaction row: opens the
  /// EntrySheet against the entry and replaces it inside its parent note.
  /// No navigation — the user stays on the dashboard. Mirrors the editor's
  /// pencil-edit flow (editor.dart _buildTransactionItem).
  void _editEntryFromDashboard(String noteId, String entryId) {
    final note = _noteById(noteId);
    if (note == null) return;
    final index = note.amounts.indexWhere((e) => e.id == entryId);
    if (index < 0) return;
    final entry = note.amounts[index];
    EntrySheet.show(
      context,
      entry: entry,
      onSave: (updated) {
        note.amounts[index] = updated;
        note.updatedAt = DateTime.now();
        _persistNow();
        setState(() {});
      },
      // Delete sits next to Update and fires without a dialog; one mis-tap
      // must stay recoverable.
      onDelete: () => _deleteEntry(noteId, entryId),
      currencySymbol: currencySymbol(entry.currency ?? note.currency),
      noteCurrency: note.currency,
      noteType: note.type,
      customCategories: _customCategories,
      recentCategories: _recentCategories,
      onCategoryUsed: _onCategoryUsed,
    );
  }

  bool _saveErrorReported = false;

  void _persist() {
    _persistTimer?.cancel();
    _saveState = 'saving';
    _persistTimer = Timer(const Duration(milliseconds: 400), _persistNow);
  }

  void _persistNow() {
    _persistTimer?.cancel();
    _saveState = 'saving';
    _storage
        .save(notes)
        .then((_) {
          _saveErrorReported = false;
          if (!mounted) return;
          setState(() => _saveState = 'saved');
          _savedResetTimer?.cancel();
          _savedResetTimer = Timer(const Duration(seconds: 2), () {
            if (mounted) setState(() => _saveState = 'idle');
          });
          _syncNotifications();
        })
        .catchError((Object error) {
          // Without this the write failure is an unhandled async exception and
          // the user keeps typing into a session that is no longer persisting.
          if (!mounted || _saveErrorReported) return;
          _saveErrorReported = true;
          setState(() => _saveState = 'idle');
          _showSnackBar('Could not save to storage: $error', error: true);
        });
  }

  void _onSearchInput(String value) {
    // Debounced so every keystroke does not rebuild the shell and re-run
    // all derived getters over the full note list.
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 200), () {
      if (mounted) setState(() => _searchQuery = value);
    });
  }

  Future<void> _syncNotifications({bool checkBudgets = false}) async {
    try {
      await NotificationService.instance.sync(
        notes: notes,
        budgets: _budgets,
        checkBudgets: checkBudgets,
      );
    } catch (_) {}
  }

  List<String> get _allTags {
    final tags = <String>{};
    for (final n in notes.where((n) => !n.isArchived && !n.isDeleted)) {
      for (final tag in n.tags) {
        final normalized = _normalizeTag(tag);
        if (normalized.isNotEmpty) tags.add(normalized);
      }
    }
    final list = tags.toList()..sort();
    return list;
  }

  Map<String, int> get _tagCounts {
    final counts = <String, int>{};
    for (final n in notes.where((n) => !n.isArchived && !n.isDeleted)) {
      for (final tag in n.tags) {
        final normalized = _normalizeTag(tag);
        if (normalized.isNotEmpty) {
          counts[normalized] = (counts[normalized] ?? 0) + 1;
        }
      }
    }
    return counts;
  }

  String _normalizeTag(String tag) =>
      tag.trim().replaceFirst(RegExp(r'^#+'), '').trim();

  List<Note> get _pinnedNotes =>
      notes.where((n) => n.isPinned && !n.isArchived && !n.isDeleted).toList();

  Map<String, int> get _counts => {
    'home': notes.where((n) => !n.isArchived && !n.isDeleted).length,
    'notes': notes.where((n) => !n.isArchived && !n.isDeleted).length,
    'tasks': notes.where(_isTaskNote).length,
    'meeting': notes.where(_isMeetingNote).length,
    'journal': notes.where(_isJournalNote).length,
    'finance': notes.where(isVisibleFinanceNote).length,
    'archive': notes.where((n) => n.isArchived && !n.isDeleted).length,
    'trash': notes.where((n) => n.isDeleted).length,
  };

  // Classification prefers the structured type and template tags; the title
  // substring is a legacy fallback so old notes keep landing in the same
  // workspaces they always did. Seeds/guides are demo material — excluded.
  bool _isTaskNote(Note n) => isTaskNote(n);

  bool _isMeetingNote(Note n) =>
      !n.isArchived &&
      !n.isDeleted &&
      (n.tags.contains('meeting') || n.title.toLowerCase().contains('meeting'));

  bool _isJournalNote(Note n) =>
      !n.isArchived &&
      !n.isDeleted &&
      (n.tags.contains('journal') || n.title.toLowerCase().contains('journal'));

  bool _isToday(DateTime d) {
    final now = DateTime.now();
    return d.year == now.year && d.month == now.month && d.day == now.day;
  }

  // Simple mode has its own persisted scope (Day/Week/Month/All) and always spans
  // all currencies; the Advanced dashboard keeps the stored period + currency scope.
  String get _effectiveFinancePeriod =>
      _financeMode == 'simple' ? _financeSimplePeriod : _financePeriod;
  String get _effectiveFinanceCurrency =>
      _financeMode == 'simple' ? 'all' : _financeCurrency;

  /// Calendar-day arithmetic (`DateTime(y, m, d - n)`), never
  /// `subtract(Duration(days: n))`: across a daylight-saving change a 24-hour
  /// step lands at 23:00/01:00 and shifts week starts and day buckets.
  static DateTime _weekStart(DateTime now) => WeekStart.of(now);

  bool _isInPeriod(DateTime d) {
    final now = DateTime.now();
    switch (_effectiveFinancePeriod) {
      case 'day':
        return _isToday(d);
      case 'week':
        final startOfWeek = _weekStart(now);
        return !d.isBefore(startOfWeek) &&
            d.isBefore(DateTime(startOfWeek.year, startOfWeek.month,
                startOfWeek.day + 7));
      case 'month':
        final startOfMonth = DateTime(now.year, now.month, 1);
        return !d.isBefore(startOfMonth) &&
            d.isBefore(DateTime(now.year, now.month + 1, 1));
      case 'year':
        final startOfYear = DateTime(now.year, 1, 1);
        return !d.isBefore(startOfYear) &&
            d.isBefore(DateTime(now.year + 1, 1, 1));
      default:
        return true;
    }
  }

  /// The SAME stretch of the previous period: on Oct 16 the month comparison
  /// is Sep 1 – Sep 16, not all of September. Comparing a partial period with
  /// a full one made every early-month chip read "Spending down 97%".
  bool _isInPreviousPeriod(DateTime d) {
    final now = DateTime.now();
    final (DateTime prevStart, DateTime curStart, DateTime sameMoment) =
        switch (_effectiveFinancePeriod) {
      'day' => (
          DateTime(now.year, now.month, now.day - 1),
          DateTime(now.year, now.month, now.day),
          DateTime(now.year, now.month, now.day - 1, now.hour, now.minute,
              now.second),
        ),
      'week' => (
          DateTime(_weekStart(now).year, _weekStart(now).month,
              _weekStart(now).day - 7),
          _weekStart(now),
          DateTime(now.year, now.month, now.day - 7, now.hour, now.minute,
              now.second),
        ),
      'month' => (
          DateTime(now.year, now.month - 1, 1),
          DateTime(now.year, now.month, 1),
          // Mar 31 -> "Feb 31" normalizes into March; capped below.
          DateTime(now.year, now.month - 1, now.day, now.hour, now.minute,
              now.second),
        ),
      'year' => (
          DateTime(now.year - 1, 1, 1),
          DateTime(now.year, 1, 1),
          DateTime(now.year - 1, now.month, now.day, now.hour, now.minute,
              now.second),
        ),
      _ => (now, now, now),
    };
    if (!prevStart.isBefore(curStart)) return false;
    final end = sameMoment.isBefore(curStart) ? sameMoment : curStart;
    return !d.isBefore(prevStart) && !d.isAfter(end);
  }

  double get _daysInCurrentPeriod {
    final now = DateTime.now();
    switch (_effectiveFinancePeriod) {
      case 'day':
        return 1;
      case 'week':
        return WeekStart.daysIntoWeek(now) + 1;
      case 'month':
        return now.day.toDouble();
      case 'year':
        // Day of year, counted in calendar days (DST-safe).
        return (DateTime.utc(now.year, now.month, now.day)
                    .difference(DateTime.utc(now.year, 1, 1))
                    .inDays +
                1)
            .toDouble();
      default:
        return 0;
    }
  }

  FinanceSummary get _financeSummary {
    final financeNotes = notes.where(isVisibleFinanceNote);

    // Previous-period totals per currency; they can only be resolved against
    // the dominant currency after the loop, so raw ints would silently mix
    // currencies in the comparison.
    final prevIncomeByCurrency = <String, int>{};
    final prevExpenseByCurrency = <String, int>{};
    final categoryByCurrency = <String, Map<String, int>>{};
    final allEntries = <(MoneyEntry, Note)>[];
    final currencyCounts = <String, int>{};
    final incomeByCurrency = <String, int>{};
    final expenseByCurrency = <String, int>{};
    final currenciesUsed = <String>{};
    final noteIdsInPeriod = <String>{};
    final entriesByNote = <String, List<MoneyEntry>>{};

    for (final n in financeNotes) {
      for (final e in n.amounts) {
        final inPeriod = _isInPeriod(e.date);
        final inPrev = _isInPreviousPeriod(e.date);
        if (!inPeriod && !inPrev) continue;

        final cur = e.currency ?? n.currency ?? 'PHP';
        if (_effectiveFinanceCurrency != 'all' &&
            cur != _effectiveFinanceCurrency) {
          continue;
        }
        final effectiveType = e.type ?? n.type;
        // Listed with the rest, in none of the totals.
        if (effectiveType == kTransfer && inPeriod) {
          allEntries.add((e, n));
          entriesByNote.putIfAbsent(n.id, () => []).add(e);
          noteIdsInPeriod.add(n.id);
        }
        if (effectiveType != 'income' && effectiveType != 'expense') continue;

        if (inPeriod) {
          allEntries.add((e, n));
          entriesByNote.putIfAbsent(n.id, () => []).add(e);
          currenciesUsed.add(cur);
          if (effectiveType == 'income') {
            incomeByCurrency[cur] = (incomeByCurrency[cur] ?? 0) + e.amount;
          } else {
            expenseByCurrency[cur] = (expenseByCurrency[cur] ?? 0) + e.amount;
            final byCategory = categoryByCurrency.putIfAbsent(cur, () => {});
            byCategory[e.category] = (byCategory[e.category] ?? 0) + e.amount;
          }
          currencyCounts[cur] = (currencyCounts[cur] ?? 0) + 1;
          noteIdsInPeriod.add(n.id);
        }

        if (inPrev) {
          if (effectiveType == 'income') {
            prevIncomeByCurrency[cur] =
                (prevIncomeByCurrency[cur] ?? 0) + e.amount;
          } else {
            prevExpenseByCurrency[cur] =
                (prevExpenseByCurrency[cur] ?? 0) + e.amount;
          }
        }
      }
    }

    allEntries.sort((a, b) => b.$1.date.compareTo(a.$1.date));
    final dominant = _effectiveFinanceCurrency != 'all'
        ? _effectiveFinanceCurrency
        : currencyCounts.entries.fold<String>(
            'PHP',
            (acc, e) => e.value > (currencyCounts[acc] ?? 0) ? e.key : acc,
          );
    final totalIncome = incomeByCurrency[dominant] ?? 0;
    final totalExpense = expenseByCurrency[dominant] ?? 0;
    final sortedCategories =
        (categoryByCurrency[dominant] ?? {}).entries.toList()
          ..sort((a, b) => b.value.compareTo(a.value));

    // Average daily spend, in minor units per day.
    final avgDaily = _daysInCurrentPeriod > 0
        ? totalExpense / _daysInCurrentPeriod
        : 0.0;

    return FinanceSummary(
      totalIncome: totalIncome,
      totalExpense: totalExpense,
      categories: sortedCategories,
      recentEntries: allEntries,
      entryCount: allEntries.length,
      dominantCurrency: dominant,
      incomeByCurrency: incomeByCurrency,
      expenseByCurrency: expenseByCurrency,
      hasMixedCurrencies: currenciesUsed.length > 1,
      previousPeriodExpense: prevExpenseByCurrency[dominant] ?? 0,
      previousPeriodIncome: prevIncomeByCurrency[dominant] ?? 0,
      averageDailySpend: avgDaily,
      averageAvailable: _effectiveFinancePeriod != 'all',
      noteIds: noteIdsInPeriod,
      entriesByNote: entriesByNote,
      hasAnyEntries: _hasAnyFinanceEntries,
    );
  }

  /// True when the user has ever recorded a transaction, ignoring the period and
  /// currency filters entirely. Distinguishes "brand new to Finance" (one
  /// centered empty state, no cards) from "nothing in this period" (full layout,
  /// em-dash stats). Deliberately mirrors `_financeSummary`'s inclusion rules
  /// minus the period/currency gates — including its treatment of sample data —
  /// so the empty state can never contradict the transaction list below it.
  /// Sample entries are only removed by the explicit Settings action
  /// `_removeSampleData`, so until the user takes it they are real rows on
  /// screen and must count here too.
  bool get _hasAnyFinanceEntries {
    for (final n in notes) {
      if (!isVisibleFinanceNote(n)) continue;
      for (final e in n.amounts) {
        final t = e.type ?? n.type;
        if (t == 'income' || t == 'expense' || t == kTransfer) return true;
      }
    }
    return false;
  }

  /// Desktop only: the Finance workspace takes the whole content width — the
  /// note-list pane never renders while Finance is active, with or without
  /// entries. The monthly ledger note stays reachable via the workspace's
  /// ledger-note link, the sidebar, the #finance tag, the command palette and
  /// transaction rows. An open editor always keeps the pane.
  bool get _hideFinanceListPane => _activeFilter == 'finance' && !_showEditor;

  /// Desktop Tasks, nothing open: the grouped view takes the whole canvas
  /// (like Home) instead of a 340px column beside an empty editor. Opening
  /// a list brings the column back next to it.
  bool get _tasksOwnCanvas =>
      _activeFilter == 'tasks' && !(_showEditor && _currentNote != null);

  /// Part 4.2: bare E / I add an expense / income on the Finance tab. A
  /// global keyboard handler, not a Shortcuts binding: a binding claimed the
  /// key even when it then did nothing — so lowercase e and i never reached
  /// any text field on a hardware keyboard — and a focus-tree handler never
  /// saw the key when nothing was focused. This claims it only when it fires.
  bool _onHardwareKey(KeyEvent event) {
    if (!mounted || event is! KeyDownEvent) return false;
    final keys = HardwareKeyboard.instance;
    if (keys.isControlPressed ||
        keys.isMetaPressed ||
        keys.isAltPressed ||
        keys.isShiftPressed) {
      return false;
    }
    final type = event.logicalKey == LogicalKeyboardKey.keyE
        ? 'expense'
        : event.logicalKey == LogicalKeyboardKey.keyI
            ? 'income'
            : null;
    if (type == null || !_financeShortcutApplies) return false;
    _financeShortcut(type);
    return true;
  }

  bool get _financeShortcutApplies {
    if (_currentTab != 'finance') return false;
    if (_commandPaletteOpen || _onboardingOpen) return false;
    // Not over a sheet, dialog or pushed route: a second E used to stack a
    // second entry sheet on the first.
    if (ModalRoute.of(context)?.isCurrent == false) return false;
    // A focused field's focus context is the Focus widget *inside*
    // EditableText, never EditableText itself, so look up the tree.
    final focusContext = FocusManager.instance.primaryFocus?.context;
    return focusContext?.findAncestorStateOfType<EditableTextState>() == null;
  }

  void _financeShortcut(String type) {
    if (!_financeShortcutApplies) return;
    if (type == 'income') {
      _quickAddIncome();
    } else {
      _quickAddEntry();
    }
  }

  /// Minor-unit expense totals per day for the last 14 days (oldest -> newest,
  /// index 13 = today), in the dashboard's dominant currency. Feeds the
  /// SpendSparkline trend card.
  List<int> get _last14DaySpend =>
      _last14DaySpendIn(_financeSummary.dominantCurrency);

  List<int> _last14DaySpendIn(String dominant) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final start = DateTime(today.year, today.month, today.day - 13);
    final totals = List<int>.filled(14, 0);
    for (final n in notes) {
      if (!isVisibleFinanceNote(n)) continue;
      for (final e in n.amounts) {
        if ((e.type ?? n.type) != 'expense') continue;
        if ((e.currency ?? n.currency ?? 'PHP') != dominant) continue;
        final day = DateTime(e.date.year, e.date.month, e.date.day);
        if (day.isBefore(start) || day.isAfter(today)) continue;
        // UTC dates: a DST change inside the window shortens one local
        // "day" to 23h, which inDays would round into the previous bucket.
        final index = DateTime.utc(day.year, day.month, day.day)
            .difference(DateTime.utc(start.year, start.month, start.day))
            .inDays;
        totals[index] += e.amount;
      }
    }
    return totals;
  }

  /// Spend per budget against the budget's own calendar period (this week /
  /// this month / this year), scoped to the budget's category and currency.
  /// The dashboard's period selector must not leak into budget math — a
  /// weekly budget under the "All" filter previously compared lifetime spend
  /// against a weekly limit.
  Map<String, int> get _budgetActuals {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final weekStart = _weekStart(today);
    final monthStart = DateTime(now.year, now.month);
    final yearStart = DateTime(now.year);

    final actuals = <String, int>{};
    for (final budget in _budgets) {
      final (start, end) = switch (budget.period) {
        'week' => (
            weekStart,
            DateTime(weekStart.year, weekStart.month, weekStart.day + 7),
          ),
        'year' => (yearStart, DateTime(now.year + 1)),
        _ => (monthStart, DateTime(now.year, now.month + 1)),
      };
      var spent = 0;
      for (final n in notes) {
        if (!isVisibleFinanceNote(n)) continue;
        for (final e in n.amounts) {
          if ((e.type ?? n.type) != 'expense') continue;
          // Bounded on both sides: a bill dated next month is not this
          // month's spend (the budget alerts already bound it this way).
          if (e.date.isBefore(start) || !e.date.isBefore(end)) continue;
          if ((e.currency ?? n.currency ?? 'PHP') != budget.currency) continue;
          if (e.category != budget.category) continue;
          spent += e.amount;
        }
      }
      actuals[budget.id] = spent;
    }
    return actuals;
  }

  List<String> get _financeCurrencyOptions {
    final currencies = <String>{'all'};
    for (final note in notes) {
      if (!isVisibleFinanceNote(note)) continue;
      currencies.add(note.currency ?? 'PHP');
      currencies.addAll(
        note.amounts.map((entry) => entry.currency ?? note.currency ?? 'PHP'),
      );
    }
    final sorted = currencies.toList()..sort();
    sorted.remove('all');
    return ['all', ...sorted];
  }

  String _dashboardCurrencySymbol(String? code) => currencySymbol(code);

  List<Note> get _filteredNotes {
    var filtered = notes.toList();

    switch (_activeFilter) {
      case 'pinned':
        filtered = filtered
            .where((n) => n.isPinned && !n.isArchived && !n.isDeleted)
            .toList();
      case 'untagged':
        filtered = filtered
            .where((n) => n.tags.isEmpty && !n.isArchived && !n.isDeleted)
            .toList();
      case 'tasks':
        filtered = filtered.where(_isTaskNote).toList();
      case 'today':
        filtered = filtered
            .where(
              (n) => !n.isArchived && !n.isDeleted && _isToday(n.updatedAt),
            )
            .toList();
      case 'finance':
        filtered = filtered
            .where(isVisibleFinanceNote)
            .toList();
      case 'meeting':
        filtered = filtered.where(_isMeetingNote).toList();
      case 'journal':
        filtered = filtered.where(_isJournalNote).toList();
      case 'archive':
        filtered = filtered.where((n) => n.isArchived && !n.isDeleted).toList();
      case 'trash':
        filtered = filtered.where((n) => n.isDeleted).toList();
      default:
        filtered = filtered
            .where((n) => !n.isArchived && !n.isDeleted)
            .toList();
    }

    if (_activeTag != null) {
      final activeTag = _normalizeTag(_activeTag!);
      filtered = filtered
          .where((n) => n.tags.any((tag) => _normalizeTag(tag) == activeTag))
          .toList();
    }

    if (_searchQuery.isNotEmpty) {
      final q = _searchQuery.toLowerCase();
      filtered = filtered
          .where(
            (n) =>
                n.title.toLowerCase().contains(q) ||
                n.content.toLowerCase().contains(q) ||
                n.tags.any((t) => t.toLowerCase().contains(q)),
          )
          .toList();
    }

    filtered.sort((a, b) {
      if (a.isPinned != b.isPinned) return a.isPinned ? -1 : 1;
      if (_sortDesc) {
        return b.updatedAt.compareTo(a.updatedAt);
      }
      return a.title.toLowerCase().compareTo(b.title.toLowerCase());
    });

    return filtered;
  }

  Note? _noteById(String? id) {
    if (id == null) return null;
    for (final n in notes) {
      if (n.id == id) return n;
    }
    return null;
  }

  Note? get _currentNote => _noteById(_currentNoteId);

  /// Undo for archive/trash puts back exactly what was there: an archived
  /// note trashed and restored used to land in Notes, and every undo counted
  /// as a fresh edit (reordering Recent and feeding the writing streak).
  VoidCallback _undoTo(Note note) {
    final wasArchived = note.isArchived;
    final wasDeleted = note.isDeleted;
    final updatedAt = note.updatedAt;
    return () {
      note.isArchived = wasArchived;
      note.isDeleted = wasDeleted;
      note.updatedAt = updatedAt;
      _persistNow();
      if (mounted) setState(() {});
    };
  }

  void _archive(Note note) {
    final undo = _undoTo(note);
    note.isArchived = true;
    note.updatedAt = DateTime.now();
    if (_currentNoteId == note.id) {
      _currentNoteId = null;
      _showEditor = false;
    }
    _persistNow();
    setState(() {});
    _showSnackBar('Archived', onUndo: undo);
  }

  void _togglePin(Note note) {
    // Not an edit: bumping updatedAt moved the note under "Today", to the
    // top of Recent, and counted toward the writing streak.
    note.isPinned = !note.isPinned;
    _persistNow();
    setState(() {});
    _showSnackBar(note.isPinned ? 'Pinned' : 'Unpinned');
  }

  void _trash(Note note) {
    final undo = _undoTo(note);
    note.isDeleted = true;
    note.updatedAt = DateTime.now();
    if (_currentNoteId == note.id) {
      _currentNoteId = null;
      _showEditor = false;
    }
    _persistNow();
    setState(() {});
    _showSnackBar('Moved to trash', onUndo: undo);
  }

  void _restore(Note note) {
    note.isArchived = false;
    note.isDeleted = false;
    note.updatedAt = DateTime.now();
    _persistNow();
    setState(() {});
  }

  Future<void> _deletePermanently(Note note) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete permanently?'),
        content: Text('"${note.title}" will be gone forever.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(
              foregroundColor: context.colors.destructive,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final index = notes.indexWhere((n) => n.id == note.id);
    if (index == -1) return;
    final wasArchived = note.isArchived;
    final wasDeleted = note.isDeleted;
    notes.removeAt(index);
    if (_currentNoteId == note.id) {
      _currentNoteId = null;
      _showEditor = false;
    }
    _persistNow();
    setState(() {});
    _showSnackBar(
      'Deleted permanently',
      onUndo: () {
        if (notes.any((n) => n.id == note.id)) return;
        setState(() {
          // The list may have shrunk since (Empty trash inside the undo
          // window): a stale index threw a RangeError and lost the note.
          notes.insert(index.clamp(0, notes.length), note);
          note.isArchived = wasArchived;
          note.isDeleted = wasDeleted;
        });
        _persistNow();
      },
    );
  }

  Future<void> _emptyTrash() async {
    final trashed = notes.where((n) => n.isDeleted).toList();
    if (trashed.isEmpty) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Empty trash?'),
        content: Text(
          '${trashed.length} note${trashed.length == 1 ? '' : 's'} will be deleted permanently.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(
              foregroundColor: context.colors.destructive,
            ),
            child: const Text('Delete all'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    notes.removeWhere((n) => n.isDeleted);
    if (_currentNoteId != null && !notes.any((n) => n.id == _currentNoteId)) {
      _currentNoteId = null;
      _showEditor = false;
    }
    _persistNow();
    setState(() {});
    _showSnackBar('Trash emptied');
  }

  void _showSnackBar(
    String message, {
    VoidCallback? onUndo,
    bool error = false,
  }) {
    if (!mounted) return;
    // No clearSnackBars(): clearing destroyed a pending Undo silently.
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: error ? context.colors.destructive : null,
        duration: const Duration(seconds: 5),
        action: onUndo != null
            ? SnackBarAction(label: 'Undo', onPressed: onUndo)
            : null,
      ),
    );
  }

  Future<void> _exportNotes() async {
    try {
      final file = await Backup.exportToFile(notes, _budgets, _habits);
      await Share.shareXFiles([file], text: 'Typed notes backup');
    } catch (e) {
      _showSnackBar('Export failed: $e');
    }
  }

  Future<void> _exportFinance() async {
    try {
      final file = await Backup.exportFinanceCsv(notes);
      await Share.shareXFiles([file], text: 'Typed finance export');
    } catch (e) {
      _showSnackBar('Export failed: $e');
    }
  }

  Future<void> _importNotes() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json'],
        withData: true,
      );
      if (result == null || result.files.isEmpty) return;
      final bytes = result.files.first.bytes;
      final path = result.files.first.path;
      if (bytes == null && path == null) return;

      if (bytes != null) {
        final raw = utf8.decode(bytes, allowMalformed: true);
        if (TrackdImport.looksLikeTrackd(raw)) {
          if (mounted) await _importTrackd(raw);
          return;
        }
      }
      final imported = bytes != null
          ? await Backup.importFromBytes(bytes)
          : await Backup.importFromFile(path!);
      if (!mounted) return;

      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Replace all notes?'),
          content: Text(
            'This will replace all ${notes.length} current note${notes.length == 1 ? '' : 's'} '
            'with ${imported.notes.length} imported note${imported.notes.length == 1 ? '' : 's'}. '
            '${imported.budgets.isNotEmpty ? 'The ${imported.budgets.length} budget${imported.budgets.length == 1 ? '' : 's'} in this backup will also replace your current budgets. ' : ''}'
            '${imported.habits != null ? 'Your habits will be replaced by the ones in this backup. ' : ''}'
            'This cannot be undone.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: TextButton.styleFrom(
                foregroundColor: context.colors.destructive,
              ),
              child: const Text('Replace'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;

      setState(() {
        notes
          ..clear()
          ..addAll(imported.notes);
        // v1 backups carry no budgets; leave the current ones alone then.
        if (imported.budgets.isNotEmpty) {
          _budgets = imported.budgets;
        }
        // Backups from before habits leave the current ones alone too.
        if (imported.habits != null) _habits = imported.habits;
        _currentNoteId = null;
        _showEditor = false;
      });
      _persistNow();
      _storage.saveBudgets(_budgets);
      if (imported.habits != null) _saveHabits();
      _showSnackBar('Imported ${imported.notes.length} notes');
    } catch (e) {
      _showSnackBar('Import failed: $e');
    }
  }

  /// Settings > "How Typed works": the live guide note, or a new one. An
  /// older welcome note is the user's and stays as it is.
  void _openGuide() {
    for (final n in notes) {
      if (n.id.endsWith('_welcome') &&
          n.title == kHowTypedWorksTitle &&
          !n.isDeleted &&
          !n.isArchived) {
        _selectNote(n.id);
        return;
      }
    }
    final guide = createGuideNote(
      DateTime.now(),
      voice: VoiceMemo.isSupported(),
    );
    setState(() => notes = [guide, ...notes]);
    _persistNow();
    _selectNote(guide.id);
    _showSnackBar('Added to Notes');
  }

  void _openSettings() {
    SettingsSheet.show(
      context,
      onExport: _exportNotes,
      onImport: _importNotes,
      onExportFinance: _exportFinance,
      onOpenGuide: _openGuide,
      onWhatsNew:
          releasesUpTo(
            HomeScreen.appBuild(),
            phone: VoiceMemo.isSupported(),
          ).isEmpty
          ? null
          : _openWhatsNew,
      onReplayIntro: _showOnboardingFlow,
      onNotificationsChanged: () => _syncNotifications(checkBudgets: true),
      onRemoveSamples: _hasSampleData ? _removeSampleData : null,
      displayName: _displayName,
      onEditName: _editDisplayName,
      onVoiceModel: VoiceMemo.isSupported() && VoiceModel.isSupported()
          ? () => VoiceModelSheet.show(context)
          : null,
      onVoiceLanguage: VoiceMemo.isSupported()
          ? () => VoiceLanguageSheet.show(context)
          : null,
      onVoiceLog: VoiceMemo.isSupported()
          ? () => VoiceLogSheet.show(context)
          : null,
      paydayLabel: _payday.label,
      onPayday: _editPayday,
      budgetLabel: _cutoffBudget == null
          ? null
          : formatWholeAmount(_cutoffBudget!.amount, _cutoffBudget!.currency),
      onCutoffBudget: _editCutoffBudget,
    );
  }

  /// "What should we call you?" — from Settings, or by tapping the greeting.
  Future<void> _editDisplayName() async {
    final result = await showDialog<String>(
      context: context,
      builder: (_) => _NameDialog(initial: _displayName),
    );
    if (result == null || !mounted) return;
    final name = result.trim();
    setState(() => _displayName = name.isEmpty ? null : name);
    final prefs = await SharedPreferences.getInstance();
    if (name.isEmpty) {
      await prefs.remove(_displayNameKey);
    } else {
      await prefs.setString(_displayNameKey, name);
    }
  }

  bool get _hasSampleData =>
      _budgets.any((b) => b.isDemo) ||
      notes.any(
        (n) =>
            n.id.endsWith('_finance') ||
            (n.id.endsWith(kStarterSuffix) &&
                withoutExamples(n.content) != n.content) ||
            n.amounts.any((e) => e.isDemo),
      );

  /// The first day's example tasks, while they are still around.
  bool get _hasExamples => notes.any(
    (n) =>
        !n.isDeleted &&
        ((n.id.endsWith(kStarterSuffix) &&
                withoutExamples(n.content) != n.content) ||
            n.amounts.any((e) => e.isDemo)),
  );

  /// Example tasks all done: they have taught what they came to teach. The
  /// user's own lines on that list stay.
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

  void _removeSampleData() {
    final previousNotes = List<Note>.of(notes);
    final previousAmounts = {
      for (final n in notes) n.id: List<MoneyEntry>.of(n.amounts),
    };
    final previousBudgets = _budgets;
    // Example lists that keep lines of the user's, for Undo.
    final cleared =
        <
          ({
            Note note,
            List<Map<String, dynamic>> doc,
            String before,
            String after,
            String afterDoc,
          })
        >[];
    setState(() {
      for (final n in notes) {
        n.amounts.removeWhere((e) => e.isDemo);
      }
      // The sample ledger is offered as a quick-add destination, so it can
      // hold the user's own entries: drop the note only once nothing real is
      // left in it (it used to go wholesale, real entries included).
      notes = notes
          .where((n) => !n.id.endsWith('_finance') || n.amounts.isNotEmpty)
          .toList();
      _budgets = _budgets.where((b) => !b.isDemo).toList();
      final kept = <Note>[];
      for (final n in notes) {
        if (n.id.endsWith(kStarterSuffix)) {
          final rest = withoutExamples(n.content);
          if (rest.trim().isEmpty && n.amounts.isEmpty) continue;
          if (rest != n.content) {
            final doc = n.doc;
            final before = n.content;
            n.content = rest;
            cleared.add((
              note: n,
              doc: doc,
              before: before,
              after: rest,
              afterDoc: jsonEncode(n.doc),
            ));
          }
        }
        kept.add(n);
      }
      notes = kept;
    });
    _persistNow();
    _storage.saveBudgets(_budgets);
    _showSnackBar(
      'Examples cleared',
      onUndo: () {
        if (!mounted) return;
        // Put back only what was removed, so anything created inside the
        // undo window survives.
        setState(() {
          for (final n in previousNotes) {
            if (!notes.any((x) => x.id == n.id)) notes.add(n);
            final kept = n.amounts.map((e) => e.id).toSet();
            n.amounts.addAll(
              (previousAmounts[n.id] ?? const <MoneyEntry>[])
                  .where((e) => !kept.contains(e.id)),
            );
          }
          _budgets = [
            ..._budgets,
            ...previousBudgets.where((b) => !_budgets.any((x) => x.id == b.id)),
          ];
          for (final e in cleared) {
            // The doc too: bolding a line leaves the plain view as it was.
            if (e.note.content == e.after &&
                jsonEncode(e.note.doc) == e.afterDoc) {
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
        });
        _persistNow();
        _storage.saveBudgets(_budgets);
      },
    );
  }

  void _showOnboardingFlow() {
    setState(() {
      _introReplay = true;
      _onboardingOpen = true;
      _introLeaving = false;
      _introKey = GlobalKey();
    });
  }

  /// Keeps only what the introduction changed: a replay that is skipped
  /// leaves every setting as it was.
  void _completeOnboarding({PaydaySettings? payday, int? budget}) {
    final first = !_introReplay;
    // 0: the budget was cleared on its page.
    final cutoffBudget = budget == null || budget == 0
        ? null
        : CutoffBudget(budget, _budgetCurrency(HomeScreen.clock()));
    setState(() {
      _onboardingOpen = false;
      _introReplay = false;
      _introLeaving = !MediaQuery.disableAnimationsOf(context);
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
            PaydaySettings.prefsKey,
            jsonEncode(payday.toJson()),
          );
        }
        if (cutoffBudget != null) {
          await prefs.setString(
            CutoffBudget.prefsKey,
            jsonEncode(cutoffBudget.toJson()),
          );
        } else if (budget != null) {
          await prefs.remove(CutoffBudget.prefsKey);
        }
        // The Today widget counts down with these.
        if ((payday != null || budget != null) && mounted) _persistNow();
      }).catchError((_) {}),
    );
    unawaited(_drainStashedActions());
  }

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
    unawaited(
      SharedPreferences.getInstance()
          .then(_saveUpdatesSeen)
          .catchError((_) {}),
    );
  }

  void _openWhatsNew() {
    final all = releasesUpTo(
      HomeScreen.appBuild(),
      phone: VoiceMemo.isSupported(),
    );
    if (all.isEmpty) return;
    // Unseen releases are always the newest ones, so the rest are earlier.
    final shown = _updates.isEmpty ? [all.first] : _updates;
    _markUpdatesSeen();
    final voice = VoiceMemo.isSupported() && VoiceModel.isSupported();
    unawaited(
      showWhatsNewSheet(
        context,
        releases: shown,
        earlier: all.sublist(shown.length),
        hasVoiceUpdate: voice ? VoiceModel.hasUpdate : null,
        onVoiceModel: voice ? () => VoiceModelSheet.show(context) : null,
      ),
    );
  }

  void _selectNote(String id) {
    final note = _noteById(id);
    if (note == null) return;
    _dockCollapsed = false;
    note.viewedAt = DateTime.now();
    _persist();
    setState(() {
      _currentNoteId = id;
      _showEditor = true;
      final width = MediaQuery.of(context).size.width;
      if (width >= 1024 && _activeFilter == 'home') {
        // The desktop shell renders the editor only in the three-pane
        // workspace, so leave the home feed to reveal the selected note
        // (same pattern as _createNote). Mobile swaps its body on
        // _showEditor and needs no filter change.
        _activeFilter = 'notes';
        _currentTab = 'notes';
      }
      if (width >= 1200 && !_contextPanelDismissed) {
        _contextPanelOpen = true;
      }
    });
  }

  void _openNoteById(String id) {
    _selectNote(id);
  }

  void _createNote() {
    // Ctrl/Cmd+N bubbles past the open palette; don't create behind it.
    if (_commandPaletteOpen) return;
    final id = generateId('n');
    final note = Note(
      id: id,
      title: 'Untitled',
      content: '',
      tags: [],
      viewedAt: DateTime.now(),
    );
    setState(() {
      notes.insert(0, note);
      _currentNoteId = id;
      _activeFilter = 'notes';
      _currentTab = 'notes';
      _showEditor = true;
    });
    _persistNow();
  }

  void _openTemplatePicker() {
    TemplatePickerSheet.show(
      context,
      onPick: _createNoteFromTemplate,
      onQuickExpense: _quickAddEntry,
      onQuickIncome: _quickAddIncome,
      onVoiceMemo: VoiceMemo.isSupported() ? _openVoiceMemo : null,
    );
  }

  /// Voice memo → reviewed draft → a note or a to-do list.
  bool _voiceSheetOpen = false;

  Future<void> _openVoiceMemo() async {
    // A second launch (tile tapped twice) must not stack a second recorder.
    if (_voiceSheetOpen) return;
    _voiceSheetOpen = true;
    try {
      await _runVoiceMemo();
    } finally {
      _voiceSheetOpen = false;
    }
  }

  Future<void> _runVoiceMemo() async {
    // Open lists, most recently edited first, as places tasks can go.
    final lists = notes
        .where((n) => n.type == 'todo' && !n.isArchived && !n.isDeleted)
        .toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    final finance = _monthlyFinanceNoteOrDraft();
    final result = await VoiceMemoSheet.show(
      context,
      lists: [
        for (final n in lists)
          VoiceListTarget(n.id, n.title.trim().isEmpty ? 'Untitled list' : n.title),
      ],
      currencySymbol: currencySymbol(_voiceCurrency(finance)),
      onTypeInstead: _openQuickAdd,
    );
    if (result == null || !mounted) return;
    // The rows this lands as glow once (docs/VISUAL-IDENTITY.md).
    Landed.mark(result.tasks.map(stripTaskDate));
    if (result.kind == VoiceKind.expense) {
      _logVoiceSpends(result.spends, glow: true);
      return;
    }
    // A list that also had money in it: the money is logged too, and its
    // Undo rides on the list's snackbar.
    final money = _logVoiceSpends(result.spends, glow: true, quiet: true);
    final target = result.appendToId == null ? null : _noteById(result.appendToId);
    if (target != null && result.tasks.isNotEmpty) {
      _appendVoiceTasks(target, result.tasks, money: money);
      _scheduleVoiceReminders(target, result.taskItems);
      return;
    }
    if (result.tasks.isEmpty && money != null) {
      _showSnackBar(money.label, onUndo: money.undo);
      return;
    }
    final todo = result.kind == VoiceKind.todo;
    final note = Note(
      id: generateId('n'),
      title: result.title,
      content: result.content,
      // #voice: everything dictated is findable in one place.
      tags: todo ? ['todo', 'voice'] : ['voice'],
      type: todo ? 'todo' : 'text',
    );
    setState(() => notes.insert(0, note));
    _persistNow();
    final reminders = await _scheduleVoiceReminders(note, result.taskItems);
    if (!mounted) return;
    final saved = todo ? 'List saved' : 'Saved to Notes';
    _showSnackBar(
      [
        saved,
        if (reminders > 0)
          '${reminders == 1 ? '1 reminder' : '$reminders reminders'} set',
        if (money != null) money.short,
      ].join(' · '),
      onUndo: () {
        setState(() => notes.removeWhere((n) => n.id == note.id));
        _persistNow();
        money?.undo();
      },
    );
  }

  /// Currency voice expenses are entered in: the workspace scope when one
  /// is set, else the monthly note's (same rule as quick-add).
  String _voiceCurrency(Note finance) {
    final scope = _effectiveFinanceCurrency;
    return scope != 'all' ? scope : (finance.currency ?? 'PHP');
  }

  /// "Spent 250 on lunch" → an entry in this month's finance note, exactly
  /// as quick-add would log it. Undo removes just these entries. [quiet]
  /// skips the snackbar and returns its parts, for a caller that shows one
  /// snackbar for a list and its money together.
  ({String label, String short, VoidCallback undo})? _logVoiceSpends(
    List<VoiceSpend> spends, {
    bool glow = false,
    bool quiet = false,
  }) {
    if (spends.isEmpty) return null;
    final note = _monthlyFinanceNoteOrDraft();
    final currency = _voiceCurrency(note);
    final now = DateTime.now();
    final added = <MoneyEntry>[];
    for (final sp in spends) {
      final minor = parseAmountToMinor(sp.amount, currency);
      if (minor == null || minor <= 0) continue;
      added.add(MoneyEntry(
        id: generateId('m'),
        amount: minor,
        category: sp.category,
        date: now,
        note: sp.note.isEmpty ? null : sp.note,
        type: sp.type,
        currency: currency != note.currency ? currency : null,
      ));
      // "Transfer" is not something to budget for or pick as an expense.
      if (sp.type != kTransfer) _onCategoryUsed(sp.category);
    }
    if (added.isEmpty) return null;
    if (glow) Landed.mark(added.map((e) => e.id));
    setState(() {
      if (!notes.any((n) => n.id == note.id)) notes.insert(0, note);
      note.amounts.addAll(added);
      note.updatedAt = DateTime.now();
    });
    _persistNow();
    HapticFeedback.lightImpact();
    final counted = added.where((e) => e.type != kTransfer);
    final total = (counted.isEmpty ? added : counted).fold<int>(
      0,
      (sum, e) => sum + (e.type == 'income' ? -e.amount : e.amount),
    );
    final amount = formatMinorAmount(
      added.length == 1 ? added.first.amount : total.abs(),
      currency,
    );
    final label = added.length == 1
        ? '${switch (added.first.type) {
            'income' => 'Income',
            kTransfer => 'Transfer',
            _ => 'Expense',
          }} logged · '
            '$amount'
        : '${added.length} entries logged · $amount';
    void undo() {
      final ids = added.map((e) => e.id).toSet();
      setState(() => note.amounts.removeWhere((e) => ids.contains(e.id)));
      _persistNow();
    }
    if (!quiet) _showSnackBar(label, onUndo: undo);
    return (label: label, short: '$amount logged', undo: undo);
  }

  /// Reminders for dated tasks the user left the bell on for. Returns how
  /// many were scheduled.
  Future<int> _scheduleVoiceReminders(Note note, List<VoiceTaskOut> items) async {
    var scheduled = 0;
    for (final t in items) {
      final at = t.remindAt;
      if (at == null) continue;
      final ok = await NotificationService.instance.scheduleTaskReminder(
        noteId: note.id,
        noteTitle: note.title,
        line: t.line,
        at: at,
      );
      if (ok) scheduled++;
    }
    return scheduled;
  }

  /// Voice memo tasks added to an existing list; Undo removes exactly the
  /// lines it added (not edits or ticks made since).
  void _appendVoiceTasks(
    Note target,
    List<String> tasks, {
    ({String label, String short, VoidCallback undo})? money,
  }) {
    final lines = [
      for (final t in tasks) '- [ ] ${t.replaceAll('\n', ' ').trim()}',
    ];
    setState(() {
      final current = target.content;
      final sep = current.isEmpty || current.endsWith('\n') ? '' : '\n';
      target.content = '$current$sep${lines.join('\n')}\n';
      target.updatedAt = DateTime.now();
    });
    _persistNow();
    final n = lines.length;
    _showSnackBar(
      'Added ${n == 1 ? '1 task' : '$n tasks'} to ${target.title}'
      '${money == null ? '' : ' · ${money.short}'}',
      onUndo: () {
        money?.undo();
        setState(() {
          final all = target.content.split('\n');
          for (final line in lines.reversed) {
            final i = all.lastIndexOf(line);
            if (i != -1) all.removeAt(i);
          }
          target.content = all.join('\n');
        });
        _persistNow();
      },
    );
  }

  void _createNoteFromTemplate(NoteTemplate template) {
    final id = generateId('n');
    final note = Note(
      id: id,
      title: template.title,
      content: template.content,
      tags: List<String>.from(template.tags),
      type: template.type ?? 'text',
      currency: template.currency,
      viewedAt: DateTime.now(),
    );
    setState(() {
      notes.insert(0, note);
      _currentNoteId = id;
      _activeFilter = 'notes';
      _currentTab = 'notes';
      _showEditor = true;
    });
    _persistNow();
  }

  void _updateTitle(String title) {
    final note = _noteById(_currentNoteId);
    if (note == null) return;
    note.title = title;
    note.updatedAt = DateTime.now();
    // Rebuild so the breadcrumb, list row, and mobile header track the
    // title as it is typed.
    if (mounted) setState(() {});
    _persist();
  }

  void _updateContent(String content) {
    final note = _noteById(_currentNoteId);
    if (note == null) return;
    note.content = content;
    note.updatedAt = DateTime.now();
    if (mounted) setState(() {});
    _persist();
  }

  /// Keeps today's finished-task count in step with ticks and unticks.
  void _countDone(bool nowDone) {
    final today = localEpochDay(DateTime.now());
    if (today != _doneTodayDay) {
      _doneTodayDay = today;
      _doneToday = 0;
    }
    _doneToday = (_doneToday + (nowDone ? 1 : -1)).clamp(0, 9999);
    _doneLog[today] = _doneToday;
    _doneLog.removeWhere((day, _) => day < today - 35);
    final log = jsonEncode({
      for (final e in _doneLog.entries) '${e.key}': e.value,
    });
    unawaited(
      SharedPreferences.getInstance()
          .then((prefs) => prefs.setString(_doneLogKey, log))
          .catchError((_) => false),
    );
    final value = '$_doneTodayDay:$_doneToday';
    unawaited(
      SharedPreferences.getInstance()
          .then((prefs) => prefs.setString(_doneTodayKey, value))
          .catchError((_) => false),
    );
  }

  void _toggleChecklistItem(Note note, int lineIndex, bool checked) {
    final lines = note.content.split('\n');
    if (lineIndex < 0 || lineIndex >= lines.length) return;
    final marker = RegExp(r'\[[ xX]\]');
    final current = marker.firstMatch(lines[lineIndex]);
    if (current == null) return;
    final wasDone = current.group(0) != '[ ]';
    if (wasDone != checked) _countDone(checked);
    lines[lineIndex] = lines[lineIndex].replaceFirst(
      marker,
      checked ? '[x]' : '[ ]',
    );
    note.content = lines.join('\n');
    note.updatedAt = DateTime.now();
    _persistNow();
    setState(() {});
  }

  void _onImageAdded(String path) {
    final note = _noteById(_currentNoteId);
    if (note == null) return;
    if (!note.imagePaths.contains(path)) {
      note.imagePaths.add(path);
      _persistNow();
    }
  }

  void _updateType(String type) {
    final note = _noteById(_currentNoteId);
    if (note == null) return;
    note.type = type;
    note.updatedAt = DateTime.now();
    if (isFinanceType(type) && (note.currency == null || note.currency!.isEmpty)) {
      note.currency = 'PHP';
    }
    _persistNow();
    setState(() {});
  }

  void _updateCurrency(String currency) {
    final note = _noteById(_currentNoteId);
    if (note == null) return;
    note.currency = currency;
    note.updatedAt = DateTime.now();
    _persistNow();
    setState(() {});
  }

  void _updateAmounts(List<MoneyEntry> amounts) {
    final note = _noteById(_currentNoteId);
    if (note == null) return;
    note.amounts
      ..clear()
      ..addAll(amounts);
    note.updatedAt = DateTime.now();
    _persistNow();
    setState(() {});
  }

  void _updateTags(List<String> tags) {
    final note = _noteById(_currentNoteId);
    if (note == null) return;
    final normalized = <String>[];
    for (final tag in tags) {
      final value = _normalizeTag(tag);
      if (value.isNotEmpty && !normalized.contains(value)) {
        normalized.add(value);
      }
    }
    note.tags
      ..clear()
      ..addAll(normalized);
    note.updatedAt = DateTime.now();
    _persistNow();
    setState(() {});
  }

  void _onTagFilter(String tag) {
    final normalizedTag = _normalizeTag(tag);
    setState(() {
      _activeFilter = 'notes';
      _activeTag = normalizedTag;
      _searchQuery = '';
      _currentNoteId = null;
      _currentTab = 'notes';
      _showEditor = false;
    });
  }

  void _clearActiveTag() {
    setState(() => _activeTag = null);
  }

  void _setFilter(String filter) {
    setState(() {
      _dockCollapsed = false;
      _activeFilter = filter;
      _currentNoteId = null;
      _searchQuery = '';
      _activeTag = null;
      _showEditor = false;
      if (filter == 'home') {
        _currentTab = 'home';
      } else if (filter == 'finance') {
        _currentTab = 'finance';
      } else if (filter == 'tasks') {
        _currentTab = 'tasks';
      } else {
        _currentTab = 'notes';
      }
    });
  }

  bool _onMobileScroll(ScrollUpdateNotification n) {
    if (n.metrics.axis != Axis.vertical) return false;
    final delta = n.scrollDelta ?? 0;
    final atTop = n.metrics.pixels <= n.metrics.minScrollExtent + 8;
    final collapse = atTop
        ? false
        : delta > 6
            ? true
            : delta < -6
                ? false
                : _dockCollapsed;
    if (collapse != _dockCollapsed) setState(() => _dockCollapsed = collapse);
    return false;
  }

  void _onTabChanged(String tab) {
    setState(() {
      _dockCollapsed = false;
      _currentTab = tab;
      _showEditor = false;
      _searchQuery = '';
      _activeTag = null;
      if (tab == 'notes') {
        _activeFilter = 'notes';
      } else if (tab == 'finance') {
        _activeFilter = 'finance';
      } else if (tab == 'tasks') {
        _activeFilter = 'tasks';
      } else if (tab == 'home') {
        _activeFilter = 'home';
      }
    });
  }

  void _toggleSort() {
    setState(() => _sortDesc = !_sortDesc);
  }

  void _toggleSidebar() {
    setState(() {
      _sidebarState = _sidebarState == 'expanded' ? 'icons' : 'expanded';
    });
  }

  void _closeEditor() {
    setState(() {
      _showEditor = false;
      _dockCollapsed = false;
    });
  }

  /// Set when the user closes the context panel; selecting another note
  /// then leaves it closed instead of popping it back open.
  bool _contextPanelDismissed = false;

  void _toggleContextPanel() {
    setState(() {
      _contextPanelOpen = !_contextPanelOpen;
      _contextPanelDismissed = !_contextPanelOpen;
    });
  }

  void _openCommandPalette() {
    setState(() => _commandPaletteOpen = true);
  }

  void _closeCommandPalette() {
    if (_commandPaletteOpen) setState(() => _commandPaletteOpen = false);
  }

  String get _workspaceSectionLabel {
    switch (_activeFilter) {
      case 'finance':
        return 'Finance';
      case 'tasks':
        return 'Tasks';
      case 'meeting':
        return 'Meetings';
      case 'journal':
        return 'Journal';
      case 'archive':
        return 'Library / Archive';
      case 'trash':
        return 'Library / Trash';
      case 'home':
        return 'Home';
      case 'today':
        return 'Today';
      case 'pinned':
        return 'Pinned';
      default:
        return 'Notes';
    }
  }

  List<CommandPaletteAction> _commandPaletteActions() {
    CommandPaletteAction navigate(
      String id,
      String label,
      IconData icon,
      String filter,
    ) {
      return CommandPaletteAction(
        id: id,
        label: label,
        description: 'Open $label',
        icon: icon,
        onInvoke: () => _setFilter(filter),
      );
    }

    return [
      CommandPaletteAction(
        id: 'new-note',
        label: 'New blank note',
        description: 'Start writing from an empty page',
        icon: Icons.add_box_outlined,
        shortcut: 'Ctrl N',
        onInvoke: _createNote,
      ),
      CommandPaletteAction(
        id: 'new-template',
        label: 'New from template',
        description: 'Choose a structured starting point',
        icon: Icons.auto_awesome_outlined,
        onInvoke: _openTemplatePicker,
      ),
      navigate('home', 'Home', Icons.home_outlined, 'home'),
      navigate('notes', 'Notes', Icons.notes_outlined, 'notes'),
      navigate('tasks', 'Tasks', Icons.check_circle_outline, 'tasks'),
      navigate(
        'finance',
        'Finance',
        Icons.account_balance_wallet_outlined,
        'finance',
      ),
      navigate('meetings', 'Meetings', Icons.groups_outlined, 'meeting'),
      navigate('journal', 'Journal', Icons.menu_book_outlined, 'journal'),
      navigate('archive', 'Archive', Icons.archive_outlined, 'archive'),
      navigate('trash', 'Trash', Icons.delete_outline, 'trash'),
      CommandPaletteAction(
        id: 'toggle-sidebar',
        label: 'Toggle sidebar',
        description: 'Expand or collapse workspace navigation',
        icon: Icons.view_sidebar_outlined,
        onInvoke: _toggleSidebar,
      ),
      CommandPaletteAction(
        id: 'settings',
        label: 'Open settings',
        description: 'Manage appearance, backup, and preferences',
        icon: Icons.settings_outlined,
        onInvoke: _openSettings,
      ),
      ..._noteSearchActions(),
    ];
  }

  /// Pages as palette results so the top-right Search actually finds notes —
  /// matched on title and content via the palette's haystack. The 40 most
  /// recent are listed up front; every other page is search-only (it used to
  /// be unfindable: the palette is the app's only search).
  List<CommandPaletteAction> _noteSearchActions() {
    final candidates =
        notes.where((n) => !n.isArchived && !n.isDeleted).toList()
          ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    var rank = 0;
    return candidates.map((note) {
      final searchOnly = rank++ >= 40;
      final icon = note.type == 'todo'
          ? Icons.check_circle_outline
          : isFinanceNote(note)
          ? Icons.account_balance_wallet_outlined
          : Icons.article_outlined;
      final preview = note.content.trim().isEmpty
          ? 'Empty page'
          : _homeContentPreview(note.content);
      return CommandPaletteAction(
        id: 'note-${note.id}',
        label: note.title.isEmpty ? 'Untitled' : note.title,
        description: preview,
        icon: icon,
        onInvoke: () => _selectNote(note.id),
        // Full-content haystack so Ctrl+K finds pages by body text, not
        // just by title/preview.
        searchText: '${note.title} ${note.content}',
        searchOnly: searchOnly,
      );
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      final disabled = MediaQuery.disableAnimationsOf(context);
      return Scaffold(
        backgroundColor: context.colors.bg,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              BrandMark(
                size: 56,
                fg: context.colors.fg,
                accent: context.colors.accent,
              ),
              const SizedBox(height: 20),
              Text(
                'Typed',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontSize: AppType.t28,
                  color: context.colors.fg,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 32),
              SizedBox(
                width: 360,
                child: Column(
                  children: [
                    _skeletonRow(disabled),
                    const SizedBox(height: 16),
                    _skeletonRow(disabled),
                    const SizedBox(height: 16),
                    _skeletonRow(disabled),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }
    if (_loadError != null) {
      return Scaffold(
        backgroundColor: context.colors.bg,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.error_outline,
                  size: 40,
                  color: context.colors.destructive,
                ),
                const SizedBox(height: 12),
                Text(
                  'Could not load your notes',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 6),
                Text(
                  'Your saved data was not changed. Try again or restore from a backup.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: context.colors.muted),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    OutlinedButton(
                      onPressed: () {
                        setState(() {
                          _isLoading = true;
                          _loadError = null;
                        });
                        _loadAndHandleIntent();
                      },
                      child: const Text('Retry'),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: _importNotes,
                      child: const Text('Restore from backup'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    }
    final introduction = _onboardingOpen || _introLeaving
        ? OnboardingScreen(
            key: _introKey,
            onFinish: _completeOnboarding,
            initialPayday: _payday,
            initialBudget: _cutoffBudget,
            currency: _budgetCurrency(HomeScreen.clock()),
            now: HomeScreen.clock(),
            leaving: _introLeaving,
            landing: () => _markAt,
            onLeft: () => setState(() => _introLeaving = false),
          )
        : null;
    if (_onboardingOpen) return introduction!;
    return CallbackShortcuts(
      bindings: {
        // Ctrl/Cmd+N now matches the palette's "New blank note — Ctrl N"
        // promise; the template picker is one keystroke deeper (Ctrl+K).
        SingleActivator(LogicalKeyboardKey.keyN, control: true): _createNote,
        SingleActivator(LogicalKeyboardKey.keyN, meta: true): _createNote,
        SingleActivator(LogicalKeyboardKey.keyK, control: true):
            _openCommandPalette,
        SingleActivator(LogicalKeyboardKey.keyK, meta: true):
            _openCommandPalette,
        SingleActivator(LogicalKeyboardKey.escape): _closeEditor,
      },
      child: Stack(
        children: [
          // Positioned.fill: the mobile/desktop Scaffold must receive TIGHT
          // full-screen constraints — under the Stack's loose constraints a
          // Scaffold with a bottomNavigationBar collapses to the nav's own
          // height and ends up centered in the viewport.
          Positioned.fill(
            child: LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxWidth < 1024) return _buildMobile();
                return _buildDesktop();
              },
            ),
          ),
          if (_commandPaletteOpen)
            Positioned.fill(
              child: CommandPalette(
                actions: _commandPaletteActions(),
                onDismiss: _closeCommandPalette,
              ),
            ),
          if (introduction != null) Positioned.fill(child: introduction),
        ],
      ),
    );
  }

  /// Shimmer placeholder row for the loading screen — maps to the shape of
  /// a home list row so the first real paint feels like a swap, not a jump.
  Widget _skeletonRow(bool disabled) {
    final base = context.colors.surface;
    final highlight = context.colors.listBg;
    BoxDecoration shade(double offset) => BoxDecoration(
          color: Color.lerp(
            base,
            highlight,
            disabled ? 0.5 : ((_shimmer.value + offset) % 1.0),
          ),
          borderRadius: BorderRadius.circular(AppRadius.chip),
        );
    return Row(
      children: [
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: Color.lerp(base, highlight, disabled ? 0.5 : _shimmer.value),
            borderRadius: BorderRadius.circular(AppRadius.card),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(height: 11, width: 180, decoration: shade(0.15)),
              const SizedBox(height: 6),
              Container(height: 9, width: 260, decoration: shade(0.3)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildWorkspaceHeader({bool isMobile = false}) {
    final currentTitle = _showEditor ? _currentNote?.title : null;
    return WorkspaceHeader(
      sectionLabel: _workspaceSectionLabel,
      tagLabel: _activeTag,
      noteTitle: currentTitle,
      isMobile: isMobile,
      // Every tab opens the same way: the mark and Search, then the page
      // title (Home's title is its day, drawn in the feed).
      headerSearch: isMobile && !_showEditor,
      pageTitle: isMobile && !_showEditor && _currentTab != 'home'
          ? _workspaceSectionLabel
          : null,
      onSearchTap: _openCommandPalette,
      onHome: () => _setFilter('home'),
      onSection: () => _setFilter(_activeFilter),
      // Phones navigate from the dock (swipe up); no corner hamburger.
      onMenu: null,
      onOpenCommandPalette: _openCommandPalette,
      onMark: (at) => _markAt = at,
      markStop: !_introLeaving,
    );
  }

  /// Pane transition for the workspace/tab AnimatedSwitchers. Incoming
  /// children are fully opaque from their first frame — an entrance that
  /// starts at opacity 0 leaves the pane blank forever in renderers whose
  /// animation clock can freeze (occluded preview panes, battery saver),
  /// the same doctrine as the home _stagger translate-only entrance. The
  /// outgoing child still dissolves; it sits underneath a fully visible
  /// incoming page, so a freeze mid-leave can never blank the pane.
  Widget _paneTransition(
    Widget child,
    Animation<double> animation, {
    double slide = 0.02,
  }) {
    return AnimatedBuilder(
      animation: animation,
      builder: (context, _) {
        final leaving = animation.status == AnimationStatus.reverse;
        return FadeTransition(
          opacity: AlwaysStoppedAnimation(leaving ? animation.value : 1.0),
          child: SlideTransition(
            position: Tween<Offset>(
              begin: Offset(0, slide),
              end: Offset.zero,
            ).animate(animation),
            child: child,
          ),
        );
      },
    );
  }

  Widget _buildDesktop() {
    final screenWidth = MediaQuery.of(context).size.width;
    final sidebarOccupied = _sidebarState == 'expanded' ? 232.0 : 48.0;
    final canShowContext =
        screenWidth >= 1200 && _currentNote != null && _showEditor;
    final showContext = canShowContext && _contextPanelOpen;
    final contextWidth = showContext ? 280.0 : 0.0;
    final remaining = screenWidth - sidebarOccupied - contextWidth;
    final noteListW = (remaining * 0.28).clamp(280.0, 340.0);

    // The workspace's ledger-note link target: the most recently updated
    // visible finance note (null -> link hidden, e.g. fresh install).
    final latestFinanceNote = notes
        .where(isVisibleFinanceNote)
        .fold<Note?>(null, (a, n) => a == null || n.updatedAt.isAfter(a.updatedAt) ? n : a);

    return Scaffold(
      backgroundColor: context.colors.bg,
      body: SafeArea(
        child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Sidebar(
                  activeFilter: _activeFilter,
                  onFilterChanged: _setFilter,
                  sidebarState: _sidebarState,
                  onCollapse: _toggleSidebar,
                  onTagFilter: _onTagFilter,
                  onSettings: _openSettings,
                  counts: _counts,
                  allTags: _allTags,
                  tagCounts: _tagCounts,
                  pinnedNotes: _pinnedNotes,
                  onNoteSelected: _selectNote,
                  onSearch: _openCommandPalette,
                  onCreate: _openTemplatePicker,
                  activeTag: _activeTag,
                ),
                Expanded(
                  child: Column(
                    children: [
                      _buildWorkspaceHeader(),
                      Expanded(
                        child: AnimatedSwitcher(
                          duration: AppMotion.duration(context, AppMotion.slow),
                          switchInCurve: AppMotion.decelerate,
                          switchOutCurve: AppMotion.accelerate,
                          transitionBuilder: (child, animation) =>
                              _paneTransition(child, animation),
                          child: KeyedSubtree(
                            key: ValueKey('workspace-$_activeFilter'),
                            child: _activeFilter == 'home'
                                // The switcher's Stack lays children out with
                                // loose constraints; without a tight box the
                                // short quiet feed shrink-wraps and floats
                                // centered instead of filling the pane.
                                ? SizedBox.expand(child: _buildHomeScreen())
                                : Row(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  // Plan 08: Finance always takes the full
                                  // canvas — the pane only returns for the
                                  // editor (any open editor wins).
                                  if (!_hideFinanceListPane &&
                                      !_tasksOwnCanvas)
                                  SizedBox(
                                    width: noteListW,
                                    child: _activeFilter == 'tasks'
                                        ? _buildTasksView()
                                        : NoteList(
                                      notes: _filteredNotes,
                                      currentNoteId: _currentNoteId,
                                      onSelectNote: _selectNote,
                                      sortDesc: _sortDesc,
                                      onSortToggle: _toggleSort,
                                      searchQuery: _searchQuery,
                                      onSearchChanged: _onSearchInput,
                                      activeFilter: _activeFilter,
                                      onArchive: _archive,
                                      onDelete: _trash,
                                      onRestore: _restore,
                                      onDeletePermanent: _deletePermanently,
                                      onTogglePin: _togglePin,
                                      onNewNote: _openTemplatePicker,
                                      activeTag: _activeTag,
                                      onClearActiveTag: _clearActiveTag,
                                      onOpenSettings: _openSettings,
                                      onEmptyTrash: _emptyTrash,
                                      financeSummary: _activeFilter == 'finance'
                                          ? _financeSummary
                                          : null,
                                      financePeriod: _financePeriod,
                                      onFinancePeriodChanged: (p) =>
                                          setState(() => _financePeriod = p),
                                      financeCurrency: _financeCurrency,
                                      financeCurrencyOptions:
                                          _financeCurrencyOptions,
                                      onFinanceCurrencyChanged: (currency) =>
                                          setState(
                                            () => _financeCurrency = currency,
                                          ),
                                      dashboardCurrencySymbol:
                                          _dashboardCurrencySymbol,
                                      budgets: _budgets,
                                      budgetActuals: _budgetActuals,
                                      financeMode: _financeMode,
                                      onFinanceModeChanged: (mode) =>
                                          setState(() => _financeMode = mode),
                                      onAddBudget: _addBudget,
                                      onRemoveBudget: _removeBudget,
                                      onQuickAddEntry: _quickAddEntry,
                                      onQuickAddIncome: _quickAddIncome,
                                      showFinanceDashboard: false,
                                      onSelectEntry: _editEntryFromDashboard,
                                      financeDailyTotals: _last14DaySpend,
                                      onChecklistToggle: _toggleChecklistItem,
                                    ),
                                  ),
                                  Expanded(
                                    child: _showEditor && _currentNote != null
                                        ? Editor(
                                            key: ValueKey(
                                              _currentNote?.id ?? '__empty__',
                                            ),
                                            note: _currentNote,
                                            onTitleChange: _updateTitle,
                                            onContentChange: _updateContent,
                                            onTaskToggled: _countDone,
                                            onImageAdded: _onImageAdded,
                                            onTypeChange: _updateType,
                                            onCurrencyChange: _updateCurrency,
                                            onAmountsChange: _updateAmounts,
                                            onTagsChange: _updateTags,
                                            onArchive: _archive,
                                            onDelete: _trash,
                                            onTogglePin: _togglePin,
                                            customCategories: _customCategories,
                                            recentCategories: _recentCategories,
                                            onCategoryUsed: _onCategoryUsed,
                                            onSaveNow: () {
                                              _persistNow();
                                              _showSnackBar('Saved');
                                            },
                                            onToggleContext: canShowContext
                                                ? _toggleContextPanel
                                                : null,
                                            contextPanelOpen: showContext,
                                            saveState: _saveState,
                                          )
                                        : _activeFilter == 'finance'
                                        ? FinanceWorkspace(
                                            summary: _financeSummary,
                                            period: _financePeriod,
                                            onPeriodChanged: (p) =>
                                                setState(() => _financePeriod = p),
                                            currencySymbol: _dashboardCurrencySymbol,
                                            currencyScope: _financeCurrency,
                                            currencyOptions: _financeCurrencyOptions,
                                            onCurrencyChanged: (currency) => setState(
                                              () => _financeCurrency = currency,
                                            ),
                                            budgets: _budgets,
                                            budgetActuals: _budgetActuals,
                                            onAddBudget: _addBudget,
                                            onRemoveBudget: _removeBudget,
                                            onSelectNote: _selectNote,
                                            onSelectEntry: _editEntryFromDashboard,
                                            onAddExpense: _quickAddEntry,
                                            onAddIncome: _quickAddIncome,
                                            onViewAllTime: () => setState(
                                              () => _financePeriod = 'all',
                                            ),
                                            dailyTotals: _last14DaySpend,
                                            ledgerNoteLabel: latestFinanceNote?.title,
                                            onOpenLedgerNote: latestFinanceNote == null
                                                ? null
                                                : () => _selectNote(
                                                    latestFinanceNote.id,
                                                  ),
                                          )
                                        : _activeFilter == 'tasks'
                                        ? _buildTasksView(fullCanvas: true)
                                        : _buildNoSelection(),
                                  ),
                                  if (showContext)
                                    ContextPanel(
                                      note: _currentNote!,
                                      onClose: _toggleContextPanel,
                                      onTogglePin: () => _togglePin(_currentNote!),
                                      onArchive: () => _archive(_currentNote!),
                                      onDelete: () => _trash(_currentNote!),
                                      onTypeChange: _updateType,
                                      onTagFilter: _onTagFilter,
                                      allNotes: notes,
                                      onOpenNote: _openNoteById,
                                    ),
                                ],
                              ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
      ),
    );
  }

  Widget _buildMobile() {
    // Android back unwinds the app before leaving it: search palette, then
    // the open note, then back to Home from any other tab or filter (Trash,
    // a tag, ...). Previously back exited straight from all of those.
    final atRoot = _activeFilter == 'home' && _currentTab == 'home';
    return PopScope(
      canPop: !_commandPaletteOpen && !_showEditor && atRoot,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_commandPaletteOpen) {
          _closeCommandPalette();
        } else if (_showEditor) {
          _closeEditor();
        } else {
          _onTabChanged('home');
        }
      },
      child: Scaffold(
        key: _scaffoldKey,
        // Pages scroll under the floating glass dock; Scaffold reports the
        // dock's height as bottom padding so lists can clear it.
        // ...but not while the keyboard is up: the dock's height would then
        // count as visible body behind the keyboard and fields near the
        // bottom would not scroll into view.
        extendBody: MediaQuery.viewInsetsOf(context).bottom == 0,
        body: AnimatedSwitcher(
          duration: AppMotion.duration(context, AppMotion.page),
          switchInCurve: AppMotion.decelerate,
          switchOutCurve: AppMotion.accelerate,
          transitionBuilder: (child, animation) =>
              _paneTransition(child, animation, slide: 0.04),
          child: _showEditor
              ? KeyedSubtree(
                  key: const ValueKey('mobile-editor'),
                  child: SizedBox.expand(child: _buildEditorFullScreen()),
                )
              : KeyedSubtree(
                  key: const ValueKey('mobile-shell'),
                  child: SizedBox.expand(
                    child: SafeArea(
                      top: true,
                      bottom: false,
                      child: Column(
                        children: [
                          _buildMobileMenuBar(),
                          Expanded(
                            child: NotificationListener<ScrollUpdateNotification>(
                              onNotification: _onMobileScroll,
                              child: _buildMobileContent(),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
        ),
        bottomNavigationBar: EaseSize(
          duration: AppMotion.page,
          curve: AppMotion.emphasized,
          child: _showEditor
              ? const SizedBox.shrink()
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Only beside a full dock: while reading (dock tucked
                    // away) the tip would sit over the page's rows.
                    if (_showDockHint &&
                        _currentTab != 'home' &&
                        !_dockCollapsed)
                      _buildDockHint(),
                    MobileNav(
                  currentTab: _currentTab,
                  onTabChanged: _onTabChanged,
                  onCreate: _onDockCreate,
                  onCreateHold:
                      VoiceMemo.isSupported() ? _openVoiceMemo : null,
                  collapsed: _dockCollapsed,
                  onExpand: () => setState(() => _dockCollapsed = false),
                  onOpenNavigation: _openWorkspaceSheet,
                ),
                  ],
                ),
        ),
      ),
    );
  }

  String get _backTargetLabel {
    if (_activeTag != null) return 'Notes';
    return const {
          'notes': 'Notes',
          'home': 'Home',
          'finance': 'Finance',
          'tasks': 'Tasks',
          'archive': 'Archive',
          'trash': 'Trash',
          'today': 'Today',
          'pinned': 'Pinned',
        }[_activeFilter] ??
        'Notes';
  }

  Widget _buildEditorFullScreen() {
    return SafeArea(
      child: Column(
        children: [
          Container(
            decoration: BoxDecoration(
              color: context.colors.surface,
              border: Border(bottom: BorderSide(color: context.colors.border)),
            ),
            child: Row(
              children: [
                InkWell(
                  onTap: _closeEditor,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 12,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.chevron_left,
                          size: 20,
                          color: context.colors.accent,
                        ),
                        const SizedBox(width: 2),
                        Text(
                          _backTargetLabel,
                          style: TextStyle(
                            fontSize: AppType.t13_5,
                            color: context.colors.accent,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: Text(
                      (_currentNote?.title ?? '').trim().isEmpty
                          ? 'Untitled'
                          : _currentNote!.title,
                      style: TextStyle(
                        fontSize: AppType.t13_5,
                        fontWeight: FontWeight.w600,
                        color: context.colors.fg,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Editor(
              note: _currentNote,
              onTitleChange: _updateTitle,
              onContentChange: _updateContent,
              onTaskToggled: _countDone,
              onImageAdded: _onImageAdded,
              onTypeChange: _updateType,
              onCurrencyChange: _updateCurrency,
              onAmountsChange: _updateAmounts,
              onTagsChange: _updateTags,
              onArchive: _archive,
              onDelete: _trash,
              onTogglePin: _togglePin,
              customCategories: _customCategories,
              recentCategories: _recentCategories,
              onCategoryUsed: _onCategoryUsed,
              onSaveNow: () {
                _persistNow();
                _showSnackBar('Saved');
              },
              saveState: _saveState,
            ),
          ),
        ],
      ),
    );
  }

  /// Phone navigation beyond the dock: a bottom sheet, not a side drawer.
  void _dismissDockHint() {
    if (!_showDockHint) return;
    setState(() => _showDockHint = false);
    unawaited(
      SharedPreferences.getInstance()
          .then((prefs) => prefs.setBool(_dockHintKey, true))
          .catchError((_) => false),
    );
  }

  Widget _buildDockHint() {
    final c = context.colors;
    return Padding(
      // Centred over the tab capsule (which sits left of centre, beside the
      // Create key), so the tip points at the grabber it describes.
      padding: const EdgeInsets.only(bottom: 2, right: 68),
      child: Center(
        child: ConstrainedBox(
          // Never wider than the screen: large text shrinks it to an
          // ellipsis instead of overflowing.
          constraints: BoxConstraints(
            maxWidth: MediaQuery.sizeOf(context).width - 32,
          ),
          child: Material(
          color: c.surface,
          shape: StadiumBorder(side: BorderSide(color: c.border)),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: InkWell(
                onTap: _openWorkspaceSheet,
                customBorder: const StadiumBorder(),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 8, 6, 8),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.swipe_up_alt_rounded, size: 16, color: c.muted),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          'Swipe up for more',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: AppType.t12, color: c.fg),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              ),
              IconButton(
                tooltip: 'Dismiss tip',
                onPressed: _dismissDockHint,
                visualDensity: VisualDensity.compact,
                icon: Icon(Icons.close_rounded, size: 16, color: c.muted),
              ),
            ],
          ),
        ),
        ),
      ),
    );
  }

  void _openWorkspaceSheet() {
    _dismissDockHint();
    WorkspaceSheet.show(
      context,
      activeFilter: _activeFilter,
      activeTag: _activeTag,
      counts: _counts,
      pinnedNotes: _pinnedNotes,
      tags: _allTags,
      tagCounts: _tagCounts,
      onFilter: _setFilter,
      onTag: _onTagFilter,
      onNote: _selectNote,
      onSettings: _openSettings,
    );
  }

  /// Desktop editor pane with nothing open: a quiet pointer to the two ways
  /// forward instead of a lone grey sentence.
  Widget _buildNoSelection() {
    final c = context.colors;
    return ColoredBox(
      color: c.bg,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.article_outlined, size: 28, color: c.muted),
            const SizedBox(height: 12),
            Text(
              'Nothing open',
              style: TextStyle(
                fontSize: AppType.t15,
                fontWeight: FontWeight.w600,
                color: c.fg,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Pick a page from the list, or press Ctrl N for a new one.',
              style: TextStyle(fontSize: AppType.t13_5, color: c.muted),
            ),
          ],
        ),
      ),
    );
  }

  /// Tasks tab: every list's open tasks in one grouped, tickable view.
  Widget _buildTasksView({bool fullCanvas = false}) {
    return TasksView(
      fullCanvas: fullCanvas,
      habits: _buildHabitsCard(),
      lists: _filteredNotes,
      onToggle: _toggleChecklistItem,
      onOpenList: (note) => _selectNote(note.id),
      onAddTask: _appendTask,
      onSwipeDone: (note, lineIndex, raw) {
        _toggleChecklistItem(note, lineIndex, true);
        _showSnackBar(
          'Done: ${stripInlineMarkdown(splitTaskDate(raw, HomeScreen.clock()).text)}',
          onUndo: () => _toggleChecklistByContent(
            note.id,
            raw,
            expectedDone: true,
          ),
        );
      },
      onTomorrow: (note, lineIndex, raw) {
        final now = HomeScreen.clock();
        final split = splitTaskDate(raw, now);
        final today = DateTime(now.year, now.month, now.day);
        _moveTaskToDay(
          TodayItem(
            note: note,
            lineIndex: lineIndex,
            raw: raw,
            text: split.text,
            when: split.when,
            standing: TaskStanding.undated,
          ),
          today.add(const Duration(days: 1)),
          'Moved to tomorrow',
        );
      },
      onNewList: () => _createNoteFromTemplate(
        getNoteTemplates().firstWhere((t) => t.type == 'todo'),
      ),
    );
  }

  /// Appends an open checklist line to [note], keeping lines separate even
  /// when its content does not end in a newline.
  void _appendTask(Note note, String text) {
    final line = '- [ ] ${text.replaceAll('\n', ' ').trim()}';
    final current = note.content;
    setState(() {
      note.content = current.isEmpty || current.endsWith('\n')
          ? '$current$line\n'
          : '$current\n$line\n';
      note.updatedAt = DateTime.now();
    });
    _persistNow();
  }

  Widget _buildNoteListMobile() {
    if (_activeFilter == 'tasks') {
      return SafeArea(bottom: false, child: _buildTasksView());
    }
    // bottom: false — the list runs under the glass dock and clears it with
    // its own end padding (NoteList._listPadding).
    return SafeArea(
      bottom: false,
      child: NoteList(
        notes: _filteredNotes,
        currentNoteId: _currentNoteId,
        onSelectNote: _selectNote,
        sortDesc: _sortDesc,
        onSortToggle: _toggleSort,
        searchQuery: _searchQuery,
        onSearchChanged: _onSearchInput,
        activeFilter: _activeFilter,
        onArchive: _archive,
        onDelete: _trash,
        onRestore: _restore,
        onDeletePermanent: _deletePermanently,
        onTogglePin: _togglePin,
        onNewNote: _openTemplatePicker,
        activeTag: _activeTag,
        onClearActiveTag: _clearActiveTag,
        onOpenSettings: _openSettings,
        onEmptyTrash: _emptyTrash,
        financeSummary: _activeFilter == 'finance' ? _financeSummary : null,
        financePeriod: _financePeriod,
        onFinancePeriodChanged: (p) => setState(() => _financePeriod = p),
        financeSimplePeriod: _financeSimplePeriod,
        financePaceLine: _buildFinancePaceLine(),
        onFinanceSimplePeriodChanged: (p) =>
            setState(() => _financeSimplePeriod = p),
        financeCurrency: _financeCurrency,
        financeCurrencyOptions: _financeCurrencyOptions,
        onFinanceCurrencyChanged: (currency) =>
            setState(() => _financeCurrency = currency),
        dashboardCurrencySymbol: _dashboardCurrencySymbol,
        budgets: _budgets,
        budgetActuals: _budgetActuals,
        financeMode: _financeMode,
        onFinanceModeChanged: (mode) => setState(() => _financeMode = mode),
        onAddBudget: _addBudget,
        onRemoveBudget: _removeBudget,
        onQuickAddEntry: _quickAddEntry,
        onQuickAddIncome: _quickAddIncome,
        onSelectEntry: _editEntryFromDashboard,
        onDeleteEntry: _deleteEntry,
        financeDailyTotals: _last14DaySpend,
        onChecklistToggle: _toggleChecklistItem,
        financeReview: _review,
        onConfirmReview: (item) => _confirmReview([item]),
        onDismissReview: _dismissReview,
        onConfirmAllReview: () => _confirmReview(List.of(_review)),
      ),
    );
  }

  void _saveReview() {
    final raw = encodeReviewQueue(_review);
    unawaited(
      SharedPreferences.getInstance()
          .then((prefs) => prefs.setString(reviewQueueKey, raw))
          .catchError((_) => false),
    );
  }

  /// Counts captured payments: each becomes an entry in this month's
  /// finance note (as quick-add would log it) and leaves the queue. Undo
  /// puts them back exactly.
  void _confirmReview(List<ReviewItem> items) {
    if (items.isEmpty) return;
    final note = _monthlyFinanceNoteOrDraft();
    final added = <MoneyEntry>[];
    for (final it in items) {
      added.add(MoneyEntry(
        id: generateId('m'),
        amount: it.amount,
        category: it.category,
        date: it.date,
        note: it.merchant.isEmpty ? null : it.merchant,
        type: 'expense',
        currency: it.currency != note.currency ? it.currency : null,
      ));
    }
    final ids = items.map((i) => i.id).toSet();
    setState(() {
      if (!notes.any((n) => n.id == note.id)) notes.insert(0, note);
      note.amounts.addAll(added);
      note.updatedAt = DateTime.now();
      _review = _review.where((r) => !ids.contains(r.id)).toList();
    });
    _persistNow();
    _saveReview();
    HapticFeedback.lightImpact();
    final total = items.fold<int>(0, (a, i) => a + i.amount);
    _showSnackBar(
      items.length == 1
          ? 'Logged · ${formatWholeAmount(total, items.first.currency)}'
          : '${items.length} logged · '
              '${formatWholeAmount(total, items.first.currency)}',
      onUndo: () {
        final entryIds = added.map((e) => e.id).toSet();
        setState(() {
          note.amounts.removeWhere((e) => entryIds.contains(e.id));
          _review = [...items, ..._review]
            ..sort((a, b) => b.date.compareTo(a.date));
        });
        _persistNow();
        _saveReview();
      },
    );
  }

  void _dismissReview(ReviewItem item) {
    setState(() => _review = _review.where((r) => r.id != item.id).toList());
    _saveReview();
    _showSnackBar(
      'Removed from review',
      onUndo: () {
        setState(() => _review = [item, ..._review]
          ..sort((a, b) => b.date.compareTo(a.date)));
        _saveReview();
      },
    );
  }

  Widget _buildMobileContent() {
    final Widget content;
    switch (_currentTab) {
      case 'home':
        content = _buildHomeScreen();
        break;
      case 'notes':
      case 'finance':
      case 'tasks':
        content = _buildNoteListMobile();
        break;
      default:
        content = _buildNoteListMobile();
        break;
    }
    return AnimatedSwitcher(
      duration: AppMotion.duration(context, AppMotion.slow),
      switchInCurve: AppMotion.decelerate,
      switchOutCurve: AppMotion.accelerate,
      transitionBuilder: (child, animation) =>
          _paneTransition(child, animation),
      child: KeyedSubtree(
        key: ValueKey('mobtab-$_currentTab'),
        child: SizedBox.expand(child: content),
      ),
    );
  }

  /// Home, built for focus: a greeting, then one thing per block — say
  /// what's on your mind, the one next task, the one note to return to, one
  /// line of money. A single reading-width column on every screen size, so
  /// the eye never has to choose between panels.
  Widget _buildHomeScreen() {
    final isDesktop = MediaQuery.of(context).size.width >= 1024;
    final now = HomeScreen.clock();
    final recent = _recentNotes();
    final plan = buildTodayPlan(notes, now);
    // At most one moment card at the top: payday's summary, else the
    // week's look back at the last one.
    final payday = _buildPaydayMoment(now);
    final moment = payday ?? _buildWeekRecapMoment(now);

    final strip = buildWeekStrip(notes, _doneLog, now);
    // The locked order (docs/VISUAL-IDENTITY.md, section 7): the day, the
    // week, an update row for a few days after an update, the money line,
    // the day's timeline, recent pages.
    final blocks = <Widget>[
      HomeDayTitle(
        now: now,
        weekOpen: _weekOpen,
        onToggleWeek: () {
          setState(() => _weekOpen = !_weekOpen);
          final open = _weekOpen;
          unawaited(
            SharedPreferences.getInstance()
                .then((prefs) => prefs.setBool(_weekOpenKey, open))
                .catchError((_) => false),
          );
        },
      ),
      HomeFold(
        open: _weekOpen,
        child: HomeWeekStrip(
          days: strip.days,
          currency: strip.currency,
          now: now,
        ),
      ),
      if (_reminderHelp)
        HomeNotice(
          icon: Icons.notifications_paused_outlined,
          text: 'A reminder was held back',
          action: 'Fix it',
          onOpen: _openReminderHelp,
          onDismiss: _hideReminderHelp,
        ),
      if (_updates.isNotEmpty)
        HomeUpdateRow(
          version: _updates.first.version,
          onOpen: _openWhatsNew,
          onDismiss: _markUpdatesSeen,
        ),
      if (moment == null) ?_buildHomeMoney(now),
      ?moment,
      ..._buildDayBlocks(plan, now),
      if (_hasExamples)
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: _removeSampleData,
            style: TextButton.styleFrom(
              foregroundColor: context.colors.muted,
              visualDensity: VisualDensity.compact,
            ),
            child: const Text('Clear examples'),
          ),
        ),
      if (recent.isEmpty)
        _buildNotesEmpty()
      else
        HomeRecent(
          items: [
            for (final n in recent)
              RecentItem(
                note: n,
                icon: _noteIcon(n),
                subtitle: _recentSubtitle(n),
                when: _relativeTimeLabel(n.updatedAt),
              ),
          ],
          onOpen: (n) => Future.microtask(() => _selectNote(n.id)),
          onViewAll: () => _onTabChanged('notes'),
        ),
    ];

    final body = SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        20,
        isDesktop ? 56 : 28,
        20,
        // Clears the floating dock, which the page scrolls under: 32 alone
        // left the last block's action beneath the dock at full scroll.
        (isDesktop ? 32 : MobileNav.occupiedHeight + 16) +
            MediaQuery.paddingOf(context).bottom,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < blocks.length; i++) ...[
                if (i > 0)
                  SizedBox(height: i <= (_updates.isEmpty ? 2 : 3) ? 16 : 28),
                blocks[i],
              ],
            ],
          ),
        ),
      ),
    );

    return Container(
      color: context.colors.listBg,
      child: isDesktop ? body : SafeArea(bottom: false, child: body),
    );
  }

  /// Today by day; after six, what's left and tomorrow — unless something
  /// is still timed for later tonight, then Today stays on top.
  List<Widget> _buildDayBlocks(TodayPlan plan, DateTime now) {
    if (now.hour < 18) return [_buildToday(plan, now)];
    final today = DateTime(now.year, now.month, now.day);
    final tomorrow = today.add(const Duration(days: 1));
    final tomorrowBlock = HomeTomorrow(
      day: tomorrow,
      items: plan.tomorrow,
      now: now,
      reminders: NotificationService.instance.taskReminderKeys.value,
      onOpen: (item) => _selectNote(item.note.id),
      onViewAll: () => _onTabChanged('tasks'),
      onAdd: (text) => _captureTasks(
        [VoiceTask(text, SpokenWhen(tomorrow))],
        added: 'Added to tomorrow',
      ),
    );
    // The timeline stays at every hour (docs/home-redesign/final,
    // "Evening"); the evening only adds help under it: one line to move
    // what is still open, then tomorrow.
    final left = [
      for (final i in _leftovers(plan, now))
        if (!(i.hasTime && i.when!.hour != null && i.when!.at.isAfter(now))) i,
    ];
    return [
      _buildToday(plan, now),
      if (left.isNotEmpty)
        HomeLeftoverLine(
          count: left.length,
          onMoveAll: () => _moveTasksToTomorrow(left),
          onLeave: _hideLeftoversTonight,
        ),
      tomorrowBlock,
    ];
  }

  /// What Today listed and didn't get done: overdue, due today, and the
  /// undated tasks it showed on a busy day (not a quiet day's suggestions).
  List<TodayItem> _leftovers(TodayPlan plan, DateTime now) {
    if (_leftoverHiddenDay == localEpochDay(now)) return const [];
    return [
      ...plan.overdue,
      ...plan.dueToday,
      if (!plan.isQuiet) ...plan.undatedShown,
    ];
  }

  void _hideLeftoversTonight() {
    final today = localEpochDay(HomeScreen.clock());
    setState(() => _leftoverHiddenDay = today);
    unawaited(
      SharedPreferences.getInstance()
          .then((prefs) => prefs.setInt(_leftoverHiddenKey, today))
          .catchError((_) => false),
    );
  }

  /// Moves every leftover to tomorrow (times and reminders kept); one Undo
  /// puts them all back.
  void _moveTasksToTomorrow(List<TodayItem> items) {
    final now = HomeScreen.clock();
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    final moved = <(TodayItem, String)>[];
    for (final item in items) {
      final when = moveToDay(item.when, tomorrow);
      final newRaw = withTaskDate(item.rawWithoutDate(now), when);
      if (!_rewriteOpenTask(item.note, item.lineIndex, item.raw, newRaw)) {
        continue;
      }
      if (NotificationService.instance.taskReminderKeys.value
          .contains('${item.note.id}|${item.raw}')) {
        _carryReminder(item.note, newRaw, when);
      }
      moved.add((item, newRaw));
    }
    if (moved.isEmpty) return;
    _showSnackBar(
      moved.length == 1
          ? 'Moved to tomorrow'
          : 'Moved ${moved.length} to tomorrow',
      onUndo: () {
        for (final (item, newRaw) in moved) {
          final note = _noteById(item.note.id);
          if (note != null) _rewriteOpenTask(note, -1, newRaw, item.raw);
        }
      },
    );
  }

  Widget _buildToday(TodayPlan plan, DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    final spent = spentToday(notes, now);
    return HomeTimeline(
      plan: plan,
      spent: spent.items,
      currency: spent.currency,
      onToggleSub: (item, sub) =>
          _toggleChecklistItem(item.note, sub.lineIndex, !sub.done),
      clock: () => HomeScreen.clock(),
      doneToday: _homeDoneNow,
      reminders: NotificationService.instance.taskReminderKeys.value,
      onComplete: _completeFromHome,
      onTomorrow: (item) => _moveTaskToDay(
        item,
        today.add(const Duration(days: 1)),
        'Moved to tomorrow',
      ),
      onOpen: (item) => _selectNote(item.note.id),
      onUndone: (d) {
        _toggleChecklistByContent(d.noteId, d.raw, expectedDone: true);
        _setHomeDone([
          for (final x in _homeDoneNow)
            if (x.key != d.key) x,
        ]);
      },
      // Days a week are never owed, so those wait on the Tasks tab.
      habits: [
        for (final h in _habits?.active ?? const <Habit>[])
          if (!h.isWeekly && h.isScheduledOn(_habitToday)) h,
      ],
      onHabitTick: _tickHabitOnHome,
      onHabitDone: _finishHabit,
      onHabitUndone: (h) =>
          _changeHabits((book) => book.toggle(h, _habitToday)),
      onHabitOpen: (h) => _openHabit(h, from: 'Home'),
    );
  }

  List<HomeDoneItem> get _homeDoneNow =>
      _homeDoneDay == localEpochDay(HomeScreen.clock()) ? _homeDone : const [];

  void _setHomeDone(List<HomeDoneItem> items) {
    final day = localEpochDay(HomeScreen.clock());
    setState(() {
      _homeDoneDay = day;
      _homeDone = items;
    });
    final value = jsonEncode({
      'day': day,
      'items': [for (final d in items) d.toJson()],
    });
    unawaited(
      SharedPreferences.getInstance()
          .then((prefs) => prefs.setString(_homeDoneKey, value))
          .catchError((_) => false),
    );
  }

  /// A task finished on Home: ticked, joined to its section's done line,
  /// with Undo.
  void _completeFromHome(TodayItem item) {
    _toggleChecklistItem(item.note, item.lineIndex, true);
    final done = HomeDoneItem(
      noteId: item.note.id,
      raw: item.raw,
      text: item.text,
      group: item.group == TodayGroup.overdue ? TodayGroup.anyTime : item.group,
    );
    _setHomeDone([
      for (final x in _homeDoneNow)
        if (x.key != done.key) x,
      done,
    ]);
    _showSnackBar(
      'Done: ${item.text}',
      // By content: the list may have changed since (lines added or
      // removed above it), so the old index could untick another task.
      onUndo: () {
        _toggleChecklistByContent(item.note.id, item.raw, expectedDone: true);
        _setHomeDone([
          for (final x in _homeDoneNow)
            if (x.key != done.key) x,
        ]);
      },
    );
  }


  /// Rewrites a task's date to [day] (keeping its time), carries its
  /// reminder along, and offers Undo.
  void _moveTaskToDay(TodayItem item, DateTime day, String message) {
    final now = HomeScreen.clock();
    final text = item.rawWithoutDate(now);
    final newWhen = moveToDay(item.when, day);
    final newRaw = withTaskDate(text, newWhen);
    if (!_rewriteOpenTask(item.note, item.lineIndex, item.raw, newRaw)) {
      return;
    }
    final hadReminder = NotificationService.instance.taskReminderKeys.value
        .contains('${item.note.id}|${item.raw}');
    if (hadReminder) _carryReminder(item.note, newRaw, newWhen);
    _showSnackBar(
      message,
      onUndo: () {
        final note = _noteById(item.note.id);
        if (note == null) return;
        if (_rewriteOpenTask(note, -1, newRaw, item.raw) &&
            hadReminder &&
            item.when != null) {
          _carryReminder(note, item.raw, item.when!);
        }
      },
    );
  }

  /// Replaces an open task's text, by line index when it still matches,
  /// else by content (the list may have changed). False when it's gone.
  bool _rewriteOpenTask(Note note, int lineIndex, String from, String to) {
    final lines = note.content.split('\n');
    final open = RegExp(r'^(\s*[-*+]\s+\[ \]\s+)(.*)$');
    bool matches(int i) {
      final m = open.firstMatch(lines[i]);
      return m != null && m.group(2)!.trim() == from.trim();
    }

    var at = lineIndex >= 0 && lineIndex < lines.length && matches(lineIndex)
        ? lineIndex
        : -1;
    if (at == -1) {
      for (var i = 0; i < lines.length && at == -1; i++) {
        if (matches(i)) at = i;
      }
    }
    if (at == -1) return false;
    final prefix = open.firstMatch(lines[at])!.group(1)!;
    lines[at] = '$prefix$to';
    setState(() {
      note.content = lines.join('\n');
      note.updatedAt = DateTime.now();
    });
    _persistNow();
    return true;
  }

  /// A moved task keeps its reminder: a new one at the new time (the old
  /// one is cancelled when reminders are reconciled, as its line is gone).
  void _carryReminder(Note note, String line, SpokenWhen when) {
    unawaited(
      NotificationService.instance
          .scheduleTaskReminder(
            noteId: note.id,
            noteTitle: note.title,
            line: line,
            at: when.at,
          )
          .catchError((_) => false),
    );
  }

  /// What's left until payday; an empty prompt until money or a budget exists.
  /// The same money line Home shows, at the top of Finance; there a tap
  /// sets the budget instead of opening the tab it is already on.
  Widget? _buildFinancePaceLine() {
    final now = HomeScreen.clock();
    final money = cutoffMoney(
      notes,
      cutoffFor(_payday, now),
      _cutoffBudget,
      now,
    );
    if (!money.anyLogged && _cutoffBudget == null) return null;
    return HomeMoneyLine(
      money: money,
      onOpen: _editCutoffBudget,
      onSetBudget: _editCutoffBudget,
    );
  }

  Widget? _buildHomeMoney(DateTime now) {
    final money = cutoffMoney(
      notes,
      cutoffFor(_payday, now),
      _cutoffBudget,
      now,
    );
    if (!money.anyLogged && _cutoffBudget == null) return _buildMoneyEmpty(now);
    return HomeMoneyLine(
      money: money,
      onOpen: () => _onTabChanged('finance'),
      onSetBudget: _editCutoffBudget,
      toReview: _review.length,
    );
  }

  /// On payday, until put away: how the last cutoff went.
  Widget? _buildPaydayMoment(DateTime now) {
    if (!isPayday(_payday, now)) return null;
    if (_paydaySeenDay == localEpochDay(now)) return null;
    final last = cutoffMoney(
      notes,
      previousCutoff(_payday, cutoffFor(_payday, now)),
      _cutoffBudget,
      now,
    );
    if (last.spent == 0) return null;
    return HomePaydaySummary(
      last: last,
      onStart: () {
        _hidePaydayToday();
        _editCutoffBudget();
      },
      onLater: _hidePaydayToday,
      onOpen: () => _onTabChanged('finance'),
    );
  }

  /// The week's first day: last week at a glance, unless hidden or there was nothing.
  Widget? _buildWeekRecapMoment(DateTime now) {
    if (WeekStart.daysIntoWeek(now) != 0) return null;
    if (_recapHiddenDay == localEpochDay(now)) return null;
    final recap = buildWeekRecap(
      notes,
      _doneLog,
      now,
      habits: _habits?.active ?? const [],
    );
    if (!recap.hasActivity) return null;
    return WeekRecapCards(
      recap: recap,
      book: _habits,
      onHide: _hideRecapThisWeek,
    );
  }

  void _hideRecapThisWeek() {
    final today = localEpochDay(HomeScreen.clock());
    setState(() => _recapHiddenDay = today);
    unawaited(
      SharedPreferences.getInstance()
          .then((prefs) => prefs.setInt(_recapHiddenKey, today))
          .catchError((_) => false),
    );
  }

  void _hidePaydayToday() {
    final today = localEpochDay(HomeScreen.clock());
    setState(() => _paydaySeenDay = today);
    unawaited(
      SharedPreferences.getInstance()
          .then((prefs) => prefs.setInt(_paydaySeenKey, today))
          .catchError((_) => false),
    );
  }

  Future<void> _editPayday() async {
    final picked = await showPaydaySheet(
      context,
      _payday,
      now: HomeScreen.clock(),
    );
    if (picked == null || !mounted) return;
    setState(() => _payday = picked);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(PaydaySettings.prefsKey, jsonEncode(picked.toJson()));
    _persistNow(); // the Today widget counts down to the new payday
  }

  /// The budget's currency, or the one a new budget would be in.
  String _budgetCurrency(DateTime now) =>
      _cutoffBudget?.currency ??
      cutoffMoney(notes, cutoffFor(_payday, now), null, now).currency;

  Future<void> _editCutoffBudget() async {
    final now = HomeScreen.clock();
    final cutoff = cutoffFor(_payday, now);
    final currency = _budgetCurrency(now);
    final last = cutoffMoney(
      notes,
      previousCutoff(_payday, cutoff),
      null,
      now,
      currency: currency,
    );
    final choice = await showCutoffBudgetSheet(
      context,
      current: _cutoffBudget,
      currency: currency,
      cutoffDays: cutoff.totalDays,
      lastSpent: last.spent,
    );
    if (choice == null || !mounted) return;
    setState(() => _cutoffBudget = choice.budget);
    final prefs = await SharedPreferences.getInstance();
    if (choice.budget == null) {
      await prefs.remove(CutoffBudget.prefsKey);
    } else {
      await prefs.setString(
        CutoffBudget.prefsKey,
        jsonEncode(choice.budget!.toJson()),
      );
    }
    _persistNow(); // refreshes the Today widget's money line
  }

  /// The pages most recently worked in: notes, lists and voice memos.
  /// Money ledgers live in the payday card; guides and the welcome note are
  /// reference, not work.
  List<Note> _recentNotes() {
    final pool = notes
        .where((n) =>
            !n.isArchived &&
            !n.isDeleted &&
            !isSeedNote(n) &&
            !isFinanceNote(n))
        .toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return pool.take(3).toList();
  }

  IconData _noteIcon(Note note) => note.tags.contains('voice')
      ? Icons.mic_none_rounded
      : note.type == 'todo'
          ? Icons.check_circle_outline
          : Icons.article_outlined;

  /// "Voice memo · 0 of 2 done", "3 of 5 done", or a line of the text.
  String? _recentSubtitle(Note note) {
    String? body;
    final counts = countChecklist(note.content);
    if (note.type == 'todo' || counts.total > 0) {
      if (counts.total > 0) body = '${counts.done} of ${counts.total} done';
    } else {
      final preview = _homeContentPreview(note.content);
      if (preview.isNotEmpty) body = preview;
    }
    if (!note.tags.contains('voice')) return body;
    return body == null ? 'Voice memo' : 'Voice memo · $body';
  }

  /// Home capture -> tasks on the Inbox list (created on first use). Money
  /// typed on the same line is logged too, under the same Undo.
  void _captureTasks(
    List<VoiceTask> tasks, {
    List<VoiceSpend> spends = const [],
    String? added,
  }) {
    Note? inbox;
    for (final n in notes) {
      if (n.type == 'todo' &&
          n.title == 'Inbox' &&
          !n.isArchived &&
          !n.isDeleted) {
        inbox = n;
        break;
      }
    }
    final created = inbox == null;
    final target = inbox ??
        Note(
          id: generateId('n'),
          title: 'Inbox',
          content: '',
          tags: ['todo'],
          type: 'todo',
        );
    final previous = target.content;
    final lines = [
      for (final t in tasks)
        '- [ ] ${withTaskDate(t.text.replaceAll('\n', ' ').trim(), t.when)}',
    ];
    setState(() {
      if (created) notes.insert(0, target);
      target.content = previous.isEmpty || previous.endsWith('\n')
          ? '$previous${lines.join('\n')}\n'
          : '$previous\n${lines.join('\n')}\n';
      target.updatedAt = DateTime.now();
    });
    _persistNow();
    final money = _logVoiceSpends(spends, quiet: true);
    _showSnackBar(
      [
        added ??
            (lines.length == 1
                ? 'Added to Inbox'
                : '${lines.length} tasks added to Inbox'),
        if (money != null) money.short,
      ].join(' · '),
      // Undo removes only the lines this capture added — restoring a
      // snapshot would also wipe tasks added or ticked since.
      onUndo: () {
        money?.undo();
        setState(() {
          final all = target.content.split('\n');
          for (final line in lines.reversed) {
            final i = all.lastIndexOf(line);
            if (i != -1) all.removeAt(i);
          }
          target.content = all.join('\n');
          final leftover = target.content.trim().isEmpty;
          if (created && leftover) {
            notes.removeWhere((n) => n.id == target.id);
          }
        });
        _persistNow();
      },
    );
  }

  /// Zero-notes home: one explanation + one primary CTA (same action as the
  /// dock + button). Hidden as soon as any note exists.
  /// Until payday, before anything real is logged: what the card will do
  /// and the one action that starts it. Sample entries are demo data and
  /// never count, so say so when they are what's there.
  Widget _buildMoneyEmpty(DateTime now) {
    return HomePaydayEmpty(
      cutoff: cutoffFor(_payday, now),
      now: now,
      onLog: _quickAddEntry,
      onChangePayday: _editPayday,
      toReview: _review.length,
      onReview: () => _onTabChanged('finance'),
    );
  }

  /// Recent, before the first note of your own.
  Widget _buildNotesEmpty() {
    return HomeEmptySection(
      label: 'Recent',
      icon: Icons.edit_note_rounded,
      title: 'No notes yet',
      action: 'Write a note',
      onAction: _openTemplatePicker,
    );
  }

  Widget _buildMobileMenuBar() {
    return _buildWorkspaceHeader(isMobile: true);
  }

  /// Calendar-month finance totals for the home snapshot, scoped to the
  /// dominant currency (same approach as the finance dashboard): entries in
  /// other currencies are counted for the mixed-currency hint but never
  /// silently summed into the dominant figures.
  /// [anchor] selects the calendar month to total (defaults to the current month).
  (bool, int, int, String, bool) _monthFinanceTotals([DateTime? anchor]) {
    final now = anchor ?? DateTime.now();
    final start = DateTime(now.year, now.month);
    final end = DateTime(now.year, now.month + 1);
    final incomeBy = <String, int>{};
    final expenseBy = <String, int>{};
    for (final n in notes) {
      if (!isVisibleFinanceNote(n)) continue;
      for (final e in n.amounts) {
        if (e.date.isBefore(start) || !e.date.isBefore(end)) continue;
        final cur = e.currency ?? n.currency ?? 'PHP';
        final t = e.type ?? n.type;
        if (t == 'income') {
          incomeBy[cur] = (incomeBy[cur] ?? 0) + e.amount;
        } else if (t == 'expense') {
          expenseBy[cur] = (expenseBy[cur] ?? 0) + e.amount;
        }
      }
    }
    final currencies = <String>{...incomeBy.keys, ...expenseBy.keys};
    if (currencies.isEmpty) return (false, 0, 0, 'PHP', false);
    var dominant = 'PHP';
    var best = -1;
    for (final cur in currencies) {
      final total = (incomeBy[cur] ?? 0) + (expenseBy[cur] ?? 0);
      if (total > best) {
        best = total;
        dominant = cur;
      }
    }
    return (
      true,
      expenseBy[dominant] ?? 0,
      incomeBy[dominant] ?? 0,
      dominant,
      currencies.length > 1,
    );
  }

  String _homeContentPreview(String content) =>
      contentPreview(content, maxChars: 90);

  static String _relativeTimeLabel(DateTime d) {
    final now = DateTime.now();
    final diff = now.difference(d);
    if (diff.inMinutes < 1) return 'now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m';
    if (diff.inHours < 24) return '${diff.inHours}h';
    if (diff.inDays < 7) return '${diff.inDays}d';
    return '${d.month}/${d.day}';
  }
}

/// "What should we call you?" — owns its controller, so the field is only
/// disposed after the dialog's closing animation has finished with it.
class _NameDialog extends StatefulWidget {
  final String? initial;

  const _NameDialog({required this.initial});

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final TextEditingController _ctrl =
      TextEditingController(text: widget.initial ?? '');

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('What should we call you?'),
      content: TextField(
        controller: _ctrl,
        autofocus: true,
        maxLength: 30,
        textCapitalization: TextCapitalization.words,
        textInputAction: TextInputAction.done,
        decoration: const InputDecoration(hintText: 'Your first name'),
        onSubmitted: (v) => Navigator.pop(context, v),
      ),
      actions: [
        if (widget.initial != null)
          TextButton(
            onPressed: () => Navigator.pop(context, ''),
            child: const Text('Remove'),
          ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _ctrl.text),
          child: const Text('Save'),
        ),
      ],
    );
  }
}
