import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:heartwood/services/air_quality_service.dart';
import 'package:heartwood/services/backup_service.dart';
import 'package:heartwood/services/city_catalog.dart';
import 'package:heartwood/services/reminder_service.dart';
import 'package:heartwood/services/widget_sync_service.dart';
import 'package:heartwood/state/engine_adapter.dart';
import 'package:heartwood/state/onboarding_state.dart';
import 'package:heartwood/state/roots_models.dart';
import 'package:heartwood/state/slip_models.dart';
import 'package:heartwood/storage/heartwood_store.dart';
import 'package:heartwood/tree/tree_types.dart';
import 'package:heartwood_engine/heartwood_engine.dart' as eng;

export 'package:heartwood/tree/tree_types.dart' show TreeSpecies, TreeWeather;

/// City air haze level (visual only).
enum AirHaze { clear, light, moderate, heavy, severe }

/// Phase of day for rendering the real-time sky.
enum TimeOfDayPhase { dawn, day, dusk, night }

/// Craving vulnerability band from the engine.
enum CravingBand { calm, breezy, windy, stormy }

/// Recovery mode from the engine.
enum RecoveryMode { recovering, relapseWatch, relapsed }

/// Immutable UI snapshot matching `docs/heartwood-engine-spec.md` §6.1.
@immutable
class TreeSnapshot {
  const TreeSnapshot({
    required this.daysClean,
    required this.health,
    required this.durable,
    required this.slips,
    required this.blossoms,
    required this.species,
    required this.seed,
    required this.weather,
    required this.haze,
    required this.cravingBand,
    required this.mode,
    required this.loggedToday,
    required this.firstCleanAfterWeather,
    this.daysSinceQuit = 0,
    this.defaultSlipKind = SlipKind.cigarette,
    this.pendingGapDays = const [],
    this.quitAt,
    this.currentRun = 0,
    this.longestRun = 0,
    this.creditedDays = 0,
    this.cigsPerDay = 3.8,
    this.pricePerCig = 18.0,
    this.currencySymbol = '₹',
    this.ageAtQuit = 26,
    this.calendarOverrides = const {},
  });

  /// Creates an in-memory demo snapshot using the 5-clock health curve from
  /// `design/canvas/Main.dc.html` until `heartwood_engine` is wired.
  factory TreeSnapshot.demo({
    int daysClean = 60,
    int? daysSinceQuit,
    TreeSpecies species = TreeSpecies.neem,
    int seed = 7,
    int slips = 1,
    int blossoms = 3,
    TreeWeather weather = TreeWeather.clear,
    AirHaze haze = AirHaze.clear,
    CravingBand cravingBand = CravingBand.calm,
    RecoveryMode mode = RecoveryMode.recovering,
    bool loggedToday = false,
    bool firstCleanAfterWeather = false,
    SlipKind defaultSlipKind = SlipKind.cigarette,
    List<DateTime> pendingGapDays = const [],
    DateTime? quitAt,
    int? currentRun,
    int? longestRun,
    int? creditedDays,
    double cigsPerDay = 3.8,
    double pricePerCig = 18.0,
    String currencySymbol = '₹',
    int ageAtQuit = 26,
    Map<DateTime, DayStatus> calendarOverrides = const {},
  }) {
    final safeDays = daysClean < 0 ? 0 : daysClean;
    return TreeSnapshot(
      daysClean: safeDays,
      daysSinceQuit: daysSinceQuit ?? (safeDays + slips),
      health: computeStubHealth(safeDays),
      durable: safeDays / (safeDays + 90.0),
      slips: slips,
      blossoms: blossoms,
      species: species,
      seed: seed,
      weather: weather,
      haze: haze,
      cravingBand: cravingBand,
      mode: mode,
      loggedToday: loggedToday,
      firstCleanAfterWeather: firstCleanAfterWeather,
      defaultSlipKind: defaultSlipKind,
      pendingGapDays: pendingGapDays,
      quitAt: quitAt ?? DateTime(2026, 10, 24, 9, 0),
      currentRun: currentRun ?? (slips > 0 ? math.min(safeDays, 21) : safeDays),
      longestRun: longestRun ?? (slips > 0 ? math.min(safeDays, 39) : safeDays),
      creditedDays: creditedDays ?? math.max(0, safeDays - slips * 2),
      cigsPerDay: cigsPerDay,
      pricePerCig: pricePerCig,
      currencySymbol: currencySymbol,
      ageAtQuit: ageAtQuit,
      calendarOverrides: calendarOverrides,
    );
  }

  final int daysClean;
  final int daysSinceQuit;
  final double health;
  final double durable;
  final int slips;
  final int blossoms;
  final TreeSpecies species;
  final int seed;
  final TreeWeather weather;
  final AirHaze haze;
  final CravingBand cravingBand;
  final RecoveryMode mode;
  final bool loggedToday;
  final bool firstCleanAfterWeather;
  final SlipKind defaultSlipKind;
  final List<DateTime> pendingGapDays;
  final DateTime? quitAt;
  final int currentRun;
  final int longestRun;
  final int creditedDays;
  final double cigsPerDay;
  final double pricePerCig;
  final String currencySymbol;
  final int ageAtQuit;
  final Map<DateTime, DayStatus> calendarOverrides;

  /// Computes the 5-clock health value matching `Main.dc.html`.
  static double computeStubHealth(int days) {
    double c(double tau) => 1.0 - math.exp(-(days + 1) / tau);
    return 0.10 * c(2) +
        0.15 * c(7) +
        0.25 * c(376) +
        0.30 * c(93) +
        0.20 * c(21);
  }

  TreeSnapshot copyWith({
    int? daysClean,
    int? daysSinceQuit,
    double? health,
    double? durable,
    int? slips,
    int? blossoms,
    TreeSpecies? species,
    int? seed,
    TreeWeather? weather,
    AirHaze? haze,
    CravingBand? cravingBand,
    RecoveryMode? mode,
    bool? loggedToday,
    bool? firstCleanAfterWeather,
    SlipKind? defaultSlipKind,
    List<DateTime>? pendingGapDays,
    DateTime? quitAt,
    int? currentRun,
    int? longestRun,
    int? creditedDays,
    double? cigsPerDay,
    double? pricePerCig,
    String? currencySymbol,
    int? ageAtQuit,
    Map<DateTime, DayStatus>? calendarOverrides,
  }) {
    return TreeSnapshot(
      daysClean: daysClean ?? this.daysClean,
      daysSinceQuit: daysSinceQuit ?? this.daysSinceQuit,
      health: health ?? this.health,
      durable: durable ?? this.durable,
      slips: slips ?? this.slips,
      blossoms: blossoms ?? this.blossoms,
      species: species ?? this.species,
      seed: seed ?? this.seed,
      weather: weather ?? this.weather,
      haze: haze ?? this.haze,
      cravingBand: cravingBand ?? this.cravingBand,
      mode: mode ?? this.mode,
      loggedToday: loggedToday ?? this.loggedToday,
      firstCleanAfterWeather:
          firstCleanAfterWeather ?? this.firstCleanAfterWeather,
      defaultSlipKind: defaultSlipKind ?? this.defaultSlipKind,
      pendingGapDays: pendingGapDays ?? this.pendingGapDays,
      quitAt: quitAt ?? this.quitAt,
      currentRun: currentRun ?? this.currentRun,
      longestRun: longestRun ?? this.longestRun,
      creditedDays: creditedDays ?? this.creditedDays,
      cigsPerDay: cigsPerDay ?? this.cigsPerDay,
      pricePerCig: pricePerCig ?? this.pricePerCig,
      currencySymbol: currencySymbol ?? this.currencySymbol,
      ageAtQuit: ageAtQuit ?? this.ageAtQuit,
      calendarOverrides: calendarOverrides ?? this.calendarOverrides,
    );
  }
}

/// First-run gesture hints visibility state (`docs/heartwood-ui-spec.md` §3.1).
@immutable
class HomeHintsState {
  const HomeHintsState({
    this.showTapHint = true,
    this.showHoldHint = true,
    this.showPullHint = true,
  });

  final bool showTapHint;
  final bool showHoldHint;
  final bool showPullHint;

  bool get anyTopHint => showTapHint || showHoldHint;

  HomeHintsState copyWith({
    bool? showTapHint,
    bool? showHoldHint,
    bool? showPullHint,
  }) {
    return HomeHintsState(
      showTapHint: showTapHint ?? this.showTapHint,
      showHoldHint: showHoldHint ?? this.showHoldHint,
      showPullHint: showPullHint ?? this.showPullHint,
    );
  }
}

/// Controller for the Home screen, Roots, Slip, Gap, Onboarding, and Settings.
///
/// Supports both the real `heartwood_engine` `replay()` (`HomeController.engine`
/// / `HomeController.live`) and the lightweight `HomeController.demo()` stub.
class HomeController extends ChangeNotifier {
  HomeController({
    required TreeSnapshot snapshot,
    HomeHintsState hints = const HomeHintsState(),
    AppSettingsState settings = const AppSettingsState(),
    DateTime Function()? clock,
    AirQualityService? airService,
    HeartwoodStore? store,
    ReminderService? reminderService,
    WidgetSyncService? widgetSyncService,
  })  : _snapshot = snapshot,
        _hints = hints,
        _settings = settings,
        _clock = clock ?? DateTime.now,
        _airService = airService ?? AirQualityService(),
        _store = store,
        _reminderService = reminderService ?? NoopReminderService(),
        _widgetSyncService = widgetSyncService ?? NoopWidgetSyncService();

  factory HomeController.demo() {
    return HomeController(snapshot: TreeSnapshot.demo());
  }

  /// Creates an engine-backed controller driven by `heartwood_engine` `replay()`.
  HomeController.engine({
    required eng.UserProfile profile,
    List<eng.EngineEvent> events = const [],
    DateTime Function()? clock,
    HomeHintsState hints = const HomeHintsState(),
    AppSettingsState settings = const AppSettingsState(),
    eng.EngineConstants constants = const eng.EngineConstants.defaults(),
    AirQualityService? airService,
    HeartwoodStore? store,
    ReminderService? reminderService,
    WidgetSyncService? widgetSyncService,
  })  : _engineProfile = profile,
        _clock = clock ?? DateTime.now,
        _hints = hints,
        _settings = settings,
        _engineConstants = constants,
        _airService = airService ?? AirQualityService(),
        _store = store,
        _reminderService = reminderService ?? NoopReminderService(),
        _widgetSyncService = widgetSyncService ?? NoopWidgetSyncService(),
        _snapshot = TreeSnapshot.demo() {
    _engineEvents.addAll(events);
    _eventSeq = _engineEvents.length;
    _replayEngine();
  }

  /// Default engine-backed controller for running on device.
  factory HomeController.live({
    DateTime Function()? clock,
    HeartwoodStore? store,
    ReminderService? reminderService,
    WidgetSyncService? widgetSyncService,
  }) {
    final clk = clock ?? DateTime.now;
    final now = clk();
    final quitAt = DateTime(now.year, now.month, now.day, 9, 0)
        .subtract(const Duration(days: 60));
    return HomeController.engine(
      clock: clk,
      store: store,
      reminderService: reminderService,
      widgetSyncService: widgetSyncService,
      profile: eng.UserProfile(
        quitAt: quitAt,
        ageAtQuit: 26,
        cigsPerDay: 3.8,
        yearsSmoked: 3.16,
        species: eng.Species.neem,
        treeSeed: 7,
        pricePerUnit: 18.0,
      ),
      events: [
        // Seed recent check-ins so opening the app doesn't immediately show a
        // 60-day missing-days dialog before the user explores their tree.
        for (var d = 58; d <= 59; d++)
          eng.CleanCheckInEvent(
            id: 'seed-$d',
            at: quitAt.add(Duration(days: d)),
          ),
      ],
    );
  }

  TreeSnapshot _snapshot;
  HomeHintsState _hints;
  AppSettingsState _settings;
  final List<SlipRecord> _loggedSlips = [];

  eng.UserProfile? _engineProfile;
  final List<eng.EngineEvent> _engineEvents = [];
  DateTime Function() _clock;
  eng.EngineConstants _engineConstants = const eng.EngineConstants.defaults();
  eng.Snapshot? _engineSnapshot;
  final AirQualityService _airService;
  final HeartwoodStore? _store;
  final ReminderService _reminderService;
  final WidgetSyncService _widgetSyncService;
  int _eventSeq = 0;

  TreeSnapshot get snapshot => _snapshot;
  HomeHintsState get hints => _hints;
  AppSettingsState get settings => _settings;
  List<SlipRecord> get loggedSlips => List.unmodifiable(_loggedSlips);

  bool get isEngineBacked => _engineProfile != null;
  eng.Snapshot? get engineSnapshot => _engineSnapshot;
  eng.EngineConstants get engineConstants => _engineConstants;

  String _nextEventId() => 'e${++_eventSeq}';

  void _replayEngine() {
    final profile = _engineProfile;
    if (profile == null) return;
    final now = _clock();
    final snap = eng.replay(
      profile,
      _engineEvents,
      now,
      constants: _engineConstants,
    );
    _engineSnapshot = snap;
    final today = eng.LocalDate.fromDateTime(now);
    final loggedToday = _engineEvents.any(
      (e) => e is eng.CleanCheckInEvent && e.localDate == today,
    );
    _snapshot = treeSnapshotFromEngine(
      profile: profile,
      engineSnap: snap,
      cityAirEnabled: _settings.cityAirEnabled,
      loggedToday: loggedToday,
      currencySymbol: _snapshot.currencySymbol,
    );
  }

  /// Five physiological recovery clocks for the Roots view.
  List<RecoveryClockItem> get recoveryClocks {
    if (_engineSnapshot != null) {
      return recoveryClocksFromEngine(_engineSnapshot!.clocks);
    }
    final d = _snapshot.daysClean;
    double c(double tau) => 1.0 - math.exp(-(d + 1) / tau);
    return [
      RecoveryClockItem(
        name: 'Carbon monoxide and heart rate',
        fraction: c(2),
        note: 'From studies · cleared within days',
      ),
      RecoveryClockItem(
        name: 'Platelets and circulation',
        fraction: c(7),
        note: 'From studies · about 2 weeks',
      ),
      RecoveryClockItem(
        name: 'Nicotine receptors',
        fraction: c(21),
        note: 'From studies · 3 to 12 weeks',
      ),
      RecoveryClockItem(
        name: 'Lungs and airways',
        fraction: c(93),
        note: 'From studies · most of the gain in year 1',
      ),
      RecoveryClockItem(
        name: 'Long-term artery healing',
        fraction: c(376),
        note: 'Modelled · builds over years',
      ),
    ];
  }

  /// Resolves the calendar status for [date] relative to [today].
  DayStatus statusForDay(DateTime date, DateTime today) {
    final engineSnap = _engineSnapshot;
    if (engineSnap != null) {
      final ld = eng.LocalDate(date.year, date.month, date.day);
      final todayLd = eng.LocalDate(today.year, today.month, today.day);
      if (ld.compareTo(todayLd) > 0) return DayStatus.future;
      final res = engineSnap.dayStatuses[ld];
      if (res == null) return DayStatus.beforeQuit;
      return fromEngineDayResolution(res);
    }

    final day = DateTime(date.year, date.month, date.day);
    final todayDay = DateTime(today.year, today.month, today.day);
    final override = _snapshot.calendarOverrides[day];
    if (override != null) return override;

    if (day.isAfter(todayDay)) return DayStatus.future;

    final quit = _snapshot.quitAt;
    if (quit != null) {
      final quitDay = DateTime(quit.year, quit.month, quit.day);
      if (day.isBefore(quitDay)) return DayStatus.beforeQuit;
    }

    for (final s in _loggedSlips) {
      final sd = DateTime(s.at.year, s.at.month, s.at.day);
      if (sd == day) return DayStatus.slip;
    }

    // Demo slip & assumed days matching `Roots.dc.html` when no slips logged yet.
    if (_snapshot.slips > 0 && _loggedSlips.isEmpty && day.day == 2) {
      return DayStatus.slip;
    }
    if (day.day == 9 || day.day == 10 || day.day == 17) {
      return DayStatus.cleanAssumed;
    }
    return DayStatus.cleanConfirmed;
  }

  /// Edits a past or today calendar day between slip and smoke-free.
  void setCalendarDayStatus(
    DateTime date, {
    required bool isSlip,
    DateTime? today,
  }) {
    if (isEngineBacked) {
      final ld = eng.LocalDate(date.year, date.month, date.day);
      _engineEvents.removeWhere(
        (e) =>
            e.localDate == ld &&
            (e is eng.SlipEvent || e is eng.CleanCheckInEvent),
      );
      final eventAt = DateTime(date.year, date.month, date.day, 20, 0);
      if (isSlip) {
        _engineEvents.add(eng.SlipEvent(
          id: _nextEventId(),
          at: eventAt,
          localDate: ld,
          kind: toEngineSlipKind(_snapshot.defaultSlipKind),
          amount: eng.SlipAmount.one,
        ));
      } else {
        _engineEvents.add(eng.CleanCheckInEvent(
          id: _nextEventId(),
          at: eventAt,
          localDate: ld,
        ));
      }
      _replayEngine();
      if (_store != null) {
        final dayEvents = _engineEvents
            .where((e) => e.localDate == ld)
            .toList(growable: false);
        unawaited(_store.replaceDayEvents(ld, dayEvents));
      }
      notifyListeners();
      return;
    }

    final key = DateTime(date.year, date.month, date.day);
    final prev = statusForDay(key, today ?? DateTime.now());
    final next = isSlip ? DayStatus.slip : DayStatus.cleanConfirmed;
    if (prev == next) return;

    final updated = Map<DateTime, DayStatus>.from(_snapshot.calendarOverrides);
    updated[key] = next;

    var nextSlips = _snapshot.slips;
    var nextClean = _snapshot.daysClean;
    if (isSlip && prev != DayStatus.slip) {
      nextSlips += 1;
      nextClean = math.max(0, nextClean - 1);
    } else if (!isSlip && prev == DayStatus.slip) {
      nextSlips = math.max(0, nextSlips - 1);
      nextClean += 1;
    }

    _snapshot = _snapshot.copyWith(
      calendarOverrides: Map.unmodifiable(updated),
      slips: nextSlips,
      daysClean: nextClean,
      health: TreeSnapshot.computeStubHealth(nextClean),
      durable: nextClean / (nextClean + 90.0),
    );
    notifyListeners();
  }

  void setSpecies(TreeSpecies species) {
    if (_snapshot.species == species) return;
    if (isEngineBacked) {
      final p = _engineProfile!;
      _engineProfile = eng.UserProfile(
        quitAt: p.quitAt,
        quitLocalDate: p.quitLocalDate,
        ageAtQuit: p.ageAtQuit,
        sex: p.sex,
        cigsPerDay: p.cigsPerDay,
        yearsSmoked: p.yearsSmoked,
        pattern: p.pattern,
        mainProduct: p.mainProduct,
        species: toEngineSpecies(species),
        treeSeed: p.treeSeed,
        city: p.city,
        pricePerUnit: p.pricePerUnit,
      );
      _replayEngine();
      unawaited(_store?.saveProfile(_engineProfile!));
      unawaited(_widgetSyncService.syncTree(snapshot: _snapshot));
      notifyListeners();
      return;
    }
    _snapshot = _snapshot.copyWith(species: species);
    unawaited(_widgetSyncService.syncTree(snapshot: _snapshot));
    notifyListeners();
  }

  /// Updates the optional local-only nickname and botanical avatar.
  void setProfileIdentity({
    String? displayName,
    ProfileAvatar? avatar,
  }) {
    _settings = _settings.copyWith(
      displayName: displayName?.trim(),
      avatar: avatar,
    );
    unawaited(_store?.saveSettings(_settings));
    notifyListeners();
  }

  /// Exports all persisted recovery data as formatted JSON.
  Future<String> exportBackupJson() async {
    final store = _store;
    if (store != null) {
      return store.exportBackupJson();
    }
    return encodeBackupPayload(_currentPersistedState());
  }

  PersistedAppState _currentPersistedState() => PersistedAppState(
        profile: _engineProfile,
        events: List.unmodifiable(_engineEvents),
        settings: _settings,
        hints: _hints,
        onboardingComplete: _engineProfile != null,
      );

  /// Exports a passphrase-encrypted `.heartwood` archive (`state.json` +
  /// `logs.csv` inside an AES-256-GCM encrypted ZIP).
  Future<Uint8List> exportEncryptedBackup(String passphrase) async {
    final state = _store != null
        ? await _store.loadState()
        : _currentPersistedState();
    return encryptBackupArchive(state: state, passphrase: passphrase);
  }

  /// Decrypts [bytes] using [passphrase], persists the restored state, and
  /// replays the event log from scratch.
  Future<void> restoreEncryptedBackup(
    Uint8List bytes,
    String passphrase,
  ) async {
    final restored = await decryptBackupArchive(
      bytes: bytes,
      passphrase: passphrase,
    );
    await _store?.restoreState(restored);
    _loggedSlips.clear();
    _engineProfile = restored.profile;
    _engineEvents
      ..clear()
      ..addAll(restored.events);
    _eventSeq = _engineEvents.length;
    _settings = restored.settings;
    _hints = restored.hints;
    if (_engineProfile != null) {
      _replayEngine();
    }
    unawaited(_reminderService.syncSchedule(
      enabled: _settings.reminderEnabled,
      hour: _settings.reminderHour,
      minute: _settings.reminderMinute,
    ));
    unawaited(_widgetSyncService.syncTree(snapshot: _snapshot));
    notifyListeners();
  }

  void toggleReminder() {
    _settings =
        _settings.copyWith(reminderEnabled: !_settings.reminderEnabled);
    unawaited(_store?.saveSettings(_settings));
    unawaited(_reminderService.syncSchedule(
      enabled: _settings.reminderEnabled,
      hour: _settings.reminderHour,
      minute: _settings.reminderMinute,
    ));
    unawaited(_widgetSyncService.syncTree(snapshot: _snapshot));
    notifyListeners();
  }

  void setReminderTime(int hour, int minute) {
    _settings = _settings.copyWith(
      reminderHour: hour.clamp(0, 23),
      reminderMinute: minute.clamp(0, 59),
    );
    unawaited(_store?.saveSettings(_settings));
    unawaited(_reminderService.syncSchedule(
      enabled: _settings.reminderEnabled,
      hour: _settings.reminderHour,
      minute: _settings.reminderMinute,
    ));
    unawaited(_widgetSyncService.syncTree(snapshot: _snapshot));
    notifyListeners();
  }

  void _syncAirReadingToEngine(double pm25, {required eng.AirSource source}) {
    if (isEngineBacked) {
      final now = _clock();
      final today = eng.LocalDate.fromDateTime(now);
      _engineEvents.removeWhere(
        (e) => e is eng.AirReadingEvent && e.localDate == today,
      );
      if (_settings.cityAirEnabled) {
        _engineEvents.add(eng.AirReadingEvent(
          id: _nextEventId(),
          at: now,
          localDate: today,
          pm25: pm25,
          source: source,
          purifier: _settings.airPurifier,
          n95: _settings.n95Mask,
        ));
      }
      _replayEngine();
      if (_store != null) {
        final dayEvents = _engineEvents
            .where((e) => e.localDate == today)
            .toList(growable: false);
        unawaited(_store.replaceDayEvents(today, dayEvents));
      }
      return;
    }

    if (!_settings.cityAirEnabled) {
      _snapshot = _snapshot.copyWith(haze: AirHaze.clear);
      return;
    }

    final eff = _settings.effectiveCityPm25;
    final AirHaze haze;
    if (eff <= 15) {
      haze = AirHaze.clear;
    } else if (eff <= 60) {
      haze = AirHaze.light;
    } else if (eff <= 120) {
      haze = AirHaze.moderate;
    } else if (eff <= 250) {
      haze = AirHaze.heavy;
    } else {
      haze = AirHaze.severe;
    }
    _snapshot = _snapshot.copyWith(haze: haze);
  }

  eng.AirSource _currentEngineAirSource() => switch (_settings.airSource) {
        'fetched' => eng.AirSource.fetched,
        'manual' => eng.AirSource.manual,
        _ => eng.AirSource.seasonal,
      };

  void toggleCityAir() {
    final next = !_settings.cityAirEnabled;
    final city = cityByName(_settings.cityName);
    _settings = _settings.copyWith(
      cityAirEnabled: next,
      cityPm25: next && _settings.airSource == 'seasonal'
          ? city.seasonalPm25
          : _settings.cityPm25,
    );
    _syncAirReadingToEngine(
      _settings.cityPm25.toDouble(),
      source: _currentEngineAirSource(),
    );
    unawaited(_store?.saveSettings(_settings));
    notifyListeners();
    if (next && _settings.fetchAirOnline) {
      unawaited(refreshCityAir());
    }
  }

  void setCity(String name, {int? pm25}) {
    final city = cityByName(name);
    _settings = _settings.copyWith(
      cityName: city.name,
      cityPm25: pm25 ?? city.seasonalPm25,
      airSource: 'seasonal',
    );
    _syncAirReadingToEngine(
      _settings.cityPm25.toDouble(),
      source: eng.AirSource.seasonal,
    );
    unawaited(_store?.saveSettings(_settings));
    notifyListeners();
    if (_settings.cityAirEnabled && _settings.fetchAirOnline) {
      unawaited(refreshCityAir());
    }
  }

  void toggleFetchAirOnline() {
    final next = !_settings.fetchAirOnline;
    _settings = _settings.copyWith(fetchAirOnline: next);
    unawaited(_store?.saveSettings(_settings));
    notifyListeners();
    if (next && _settings.cityAirEnabled) {
      unawaited(refreshCityAir());
    }
  }

  /// Fetches the live Open-Meteo Copernicus CAMS PM2.5 reading for the
  /// configured city (at most once/day unless [force] is true).
  Future<bool> refreshCityAir({bool force = false}) async {
    if (!_settings.cityAirEnabled || !_settings.fetchAirOnline) return false;
    final city = cityByName(_settings.cityName);
    _settings = _settings.copyWith(isFetchingAir: true);
    notifyListeners();

    final result = await _airService.fetchForCity(
      city,
      now: _clock(),
      force: force,
    );

    if (result != null) {
      _settings = _settings.copyWith(
        cityPm25: result.mean7dPm25.round().clamp(0, 999),
        airSource: 'fetched',
        isFetchingAir: false,
      );
      _syncAirReadingToEngine(
        result.mean7dPm25,
        source: eng.AirSource.fetched,
      );
      unawaited(_store?.saveSettings(_settings));
      notifyListeners();
      return true;
    }

    _settings = _settings.copyWith(isFetchingAir: false);
    notifyListeners();
    return false;
  }

  /// Sets a manual PM2.5 reading and turns off automatic online fetching.
  void setManualPm25(double pm25) {
    final clamped = pm25.round().clamp(0, 999);
    _settings = _settings.copyWith(
      cityPm25: clamped,
      airSource: 'manual',
      fetchAirOnline: false,
    );
    _syncAirReadingToEngine(
      clamped.toDouble(),
      source: eng.AirSource.manual,
    );
    unawaited(_store?.saveSettings(_settings));
    notifyListeners();
  }

  void toggleAirPurifier() {
    _settings = _settings.copyWith(airPurifier: !_settings.airPurifier);
    _syncAirReadingToEngine(
      _settings.cityPm25.toDouble(),
      source: _currentEngineAirSource(),
    );
    unawaited(_store?.saveSettings(_settings));
    notifyListeners();
  }

  void toggleN95Mask() {
    _settings = _settings.copyWith(n95Mask: !_settings.n95Mask);
    _syncAirReadingToEngine(
      _settings.cityPm25.toDouble(),
      source: _currentEngineAirSource(),
    );
    unawaited(_store?.saveSettings(_settings));
    notifyListeners();
  }

  void unlockEngineLab() {
    if (_settings.engineLabUnlocked) return;
    _settings = _settings.copyWith(engineLabUnlocked: true);
    unawaited(_store?.saveSettings(_settings));
    notifyListeners();
  }

  /// Updates `[modelled]` engine constants and re-runs `replay()` without
  /// altering saved history (`docs/heartwood-engine-spec.md` §11).
  void updateEngineConstants(eng.EngineConstants next) {
    _engineConstants = next;
    if (isEngineBacked) {
      _replayEngine();
    }
    notifyListeners();
  }

  /// Applies completed 5-step onboarding choices and switches to engine-backed
  /// `replay()` mode.
  void applyOnboarding(OnboardingDraft draft, {DateTime? now}) {
    final refNow = now ?? _clock();
    if (now != null) {
      _clock = () => now;
    }
    final quitAt = DateTime(
      draft.quitDate.year,
      draft.quitDate.month,
      draft.quitDate.day,
      draft.quitHour,
      draft.quitMinute,
    );

    final parsedCost = double.tryParse(
      draft.dailyCostText.trim().replaceAll(',', ''),
    );
    final pricePerCig = (parsedCost != null && draft.cigsPerDay > 0)
        ? parsedCost / draft.cigsPerDay
        : 0.0;

    final seed = ((quitAt.year * 10000 + quitAt.month * 100 + quitAt.day) ^
                (draft.age * 37) ^
                (draft.yearsSmoked * 13))
            .abs() %
        997 +
        1;

    final city = cityByName(draft.cityName);
    _loggedSlips.clear();
    _engineEvents.clear();
    _hints = const HomeHintsState();
    _settings = _settings.copyWith(
      displayName: draft.displayName.trim(),
      avatar: draft.avatar,
      cityAirEnabled: draft.cityAirEnabled,
      cityName: city.name,
      cityPm25: city.seasonalPm25,
      airSource: 'seasonal',
      fetchAirOnline: draft.fetchAirOnline,
    );

    _engineProfile = eng.UserProfile(
      quitAt: quitAt,
      ageAtQuit: draft.age,
      cigsPerDay: draft.cigsPerDay,
      yearsSmoked: draft.yearsSmoked.toDouble(),
      pattern: draft.period == SmokingPeriod.day
          ? eng.SmokingPattern.daily
          : eng.SmokingPattern.weekly,
      mainProduct: toEngineSlipKind(draft.mainProduct),
      species: toEngineSpecies(draft.species),
      treeSeed: seed,
      city: draft.cityAirEnabled ? draft.cityName : null,
      pricePerUnit: pricePerCig,
    );

    eng.AirReadingEvent? initialAirEvent;
    if (draft.cityAirEnabled) {
      initialAirEvent = eng.AirReadingEvent(
        id: _nextEventId(),
        at: refNow,
        pm25: _settings.cityPm25.toDouble(),
        purifier: _settings.airPurifier,
        n95: _settings.n95Mask,
      );
      _engineEvents.add(initialAirEvent);
    }

    _replayEngine();
    if (_store != null) {
      unawaited(_store.saveProfile(_engineProfile!));
      unawaited(_store.saveSettings(_settings));
      unawaited(_store.saveHints(_hints));
      unawaited(_store.saveOnboardingComplete(true));
      if (initialAirEvent != null) {
        unawaited(_store.appendEvent(initialAirEvent));
      }
    }
    unawaited(_reminderService.syncSchedule(
      enabled: _settings.reminderEnabled,
      hour: _settings.reminderHour,
      minute: _settings.reminderMinute,
    ));
    unawaited(_widgetSyncService.syncTree(snapshot: _snapshot));
    notifyListeners();
    if (draft.cityAirEnabled && draft.fetchAirOnline) {
      unawaited(refreshCityAir());
    }
  }

  /// Logs today as smoke-free. Returns `true` if this was the first log today
  /// (tree grows), or `false` if already logged today (glows without double
  /// counting).
  bool logCleanToday() {
    final dismissedTap = _hints.showTapHint;
    if (dismissedTap) {
      _hints = _hints.copyWith(showTapHint: false);
      unawaited(_store?.saveHints(_hints));
    }
    if (_snapshot.loggedToday) {
      if (dismissedTap) {
        notifyListeners();
      }
      return false;
    }

    if (isEngineBacked) {
      final now = _clock();
      final event = eng.CleanCheckInEvent(
        id: _nextEventId(),
        at: now,
      );
      _engineEvents.add(event);
      unawaited(_store?.appendEvent(event));
      _replayEngine();
      unawaited(_widgetSyncService.syncTree(snapshot: _snapshot));
      notifyListeners();
      return true;
    }

    final nextDays = _snapshot.daysClean + 1;
    _snapshot = _snapshot.copyWith(
      daysClean: nextDays,
      daysSinceQuit: _snapshot.daysSinceQuit + 1,
      health: TreeSnapshot.computeStubHealth(nextDays),
      durable: nextDays / (nextDays + 90.0),
      loggedToday: true,
      firstCleanAfterWeather: false,
    );
    notifyListeners();
    return true;
  }

  /// Logs a slip, appends a healed scar, assigns weather per
  /// `docs/heartwood-engine-spec.md` §5.8, and marks the next clean day for
  /// the stronger watering glow.
  TreeWeather logSlip({
    required SlipKind kind,
    required SlipAmount amount,
    String? note,
    DateTime? at,
  }) {
    final trimmed = note?.trim();
    final cleanNote =
        (trimmed == null || trimmed.isEmpty) ? null : trimmed;
    final eventAt = at ?? _clock();
    final record = SlipRecord(
      at: eventAt,
      kind: kind,
      amount: amount,
      note: cleanNote,
    );
    _loggedSlips.add(record);

    if (isEngineBacked) {
      final event = eng.SlipEvent(
        id: _nextEventId(),
        at: eventAt,
        kind: toEngineSlipKind(kind),
        amount: toEngineSlipAmount(amount),
        note: cleanNote,
      );
      _engineEvents.add(event);
      _hints = _hints.copyWith(showPullHint: false);
      unawaited(_store?.appendEvent(event));
      unawaited(_store?.saveHints(_hints));
      _replayEngine();
      unawaited(_widgetSyncService.syncTree(snapshot: _snapshot));
      notifyListeners();
      return _snapshot.weather;
    }

    final recentSlipDates = <DateTime>{};
    final targetDay = DateTime(record.at.year, record.at.month, record.at.day);
    for (final s in _loggedSlips) {
      final d = DateTime(s.at.year, s.at.month, s.at.day);
      if (targetDay.difference(d).inDays.abs() < 7) {
        recentSlipDates.add(d);
      }
    }

    late final TreeWeather assignedWeather;
    late final RecoveryMode nextMode;
    if (_snapshot.mode == RecoveryMode.relapsed) {
      assignedWeather = TreeWeather.longWinter;
      nextMode = RecoveryMode.relapsed;
    } else if (_snapshot.mode == RecoveryMode.relapseWatch ||
        recentSlipDates.length >= 2) {
      assignedWeather = TreeWeather.buildingWind;
      nextMode = RecoveryMode.relapseWatch;
    } else if (_snapshot.daysSinceQuit < 14) {
      assignedWeather = TreeWeather.earlyStorm;
      nextMode = _snapshot.mode;
    } else if (record.vascularDose >= 3.0) {
      assignedWeather = TreeWeather.downpour;
      nextMode = _snapshot.mode;
    } else {
      assignedWeather = TreeWeather.passingShower;
      nextMode = _snapshot.mode;
    }

    final dippedHealth =
        (_snapshot.health * (record.vascularDose >= 3.0 ? 0.72 : 0.88))
            .clamp(0.12, 1.0);

    _snapshot = _snapshot.copyWith(
      slips: _snapshot.slips + 1,
      weather: assignedWeather,
      mode: nextMode,
      health: dippedHealth,
      firstCleanAfterWeather: true,
    );
    _hints = _hints.copyWith(showPullHint: false);
    notifyListeners();
    return assignedWeather;
  }

  /// Confirms all pending unlogged days were smoke-free.
  void confirmGapAllClean() {
    if (_snapshot.pendingGapDays.isEmpty) return;
    if (isEngineBacked) {
      for (final d in _snapshot.pendingGapDays) {
        final event = eng.CleanCheckInEvent(
          id: _nextEventId(),
          at: DateTime(d.year, d.month, d.day, 20, 0),
        );
        _engineEvents.add(event);
        unawaited(_store?.appendEvent(event));
      }
      _replayEngine();
      unawaited(_widgetSyncService.syncTree(snapshot: _snapshot));
      notifyListeners();
      return;
    }
    _snapshot = _snapshot.copyWith(pendingGapDays: const []);
    notifyListeners();
  }

  /// Marks specific gap days as slips, adjusts optimistically counted clean
  /// days, clears the gap prompt, and returns the sorted dates to log.
  List<DateTime> resolveGapWithSlips(Set<DateTime> slipDates) {
    final sorted = slipDates.toList()..sort();
    if (isEngineBacked) {
      final slipKeys = {
        for (final d in sorted) DateTime(d.year, d.month, d.day),
      };
      for (final d in _snapshot.pendingGapDays) {
        final key = DateTime(d.year, d.month, d.day);
        if (!slipKeys.contains(key)) {
          final event = eng.CleanCheckInEvent(
            id: _nextEventId(),
            at: DateTime(d.year, d.month, d.day, 20, 0),
          );
          _engineEvents.add(event);
          unawaited(_store?.appendEvent(event));
        }
      }
      _replayEngine();
      unawaited(_widgetSyncService.syncTree(snapshot: _snapshot));
      notifyListeners();
      return sorted;
    }

    final adjustedClean = math.max(0, _snapshot.daysClean - sorted.length);
    _snapshot = _snapshot.copyWith(
      daysClean: adjustedClean,
      health: TreeSnapshot.computeStubHealth(adjustedClean),
      durable: adjustedClean / (adjustedClean + 90.0),
      pendingGapDays: const [],
    );
    notifyListeners();
    return sorted;
  }

  /// Logs a craving beaten (either by breathing or nicotine gum), adding a
  /// permanent blossom and dismissing the hold hint.
  void logCravingWin({required bool usedGum}) {
    if (isEngineBacked) {
      final event = eng.CravingWinEvent(
        id: _nextEventId(),
        at: _clock(),
        method: usedGum
            ? eng.CravingWinMethod.gum
            : eng.CravingWinMethod.breathed,
      );
      _engineEvents.add(event);
      _hints = _hints.copyWith(showHoldHint: false);
      unawaited(_store?.appendEvent(event));
      unawaited(_store?.saveHints(_hints));
      _replayEngine();
      unawaited(_widgetSyncService.syncTree(snapshot: _snapshot));
      notifyListeners();
      return;
    }
    _snapshot = _snapshot.copyWith(blossoms: _snapshot.blossoms + 1);
    _hints = _hints.copyWith(showHoldHint: false);
    unawaited(_store?.saveHints(_hints));
    notifyListeners();
  }

  /// Dismisses the pull-down slip hint after the user opens the slip flow.
  void markPullUsed() {
    if (_hints.showPullHint) {
      _hints = _hints.copyWith(showPullHint: false);
      unawaited(_store?.saveHints(_hints));
      notifyListeners();
    }
  }

  /// Restores all first-run gesture hints (triggered from roots/settings).
  void resetHints() {
    _hints = const HomeHintsState();
    unawaited(_store?.saveHints(_hints));
    notifyListeners();
  }
}
