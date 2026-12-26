import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:heartwood/state/roots_models.dart';
import 'package:heartwood/state/tree_snapshot.dart';
import 'package:heartwood_engine/heartwood_engine.dart' as eng;
import 'package:path_provider/path_provider.dart';
import 'package:sqlcipher_flutter_libs/sqlcipher_flutter_libs.dart';
import 'package:sqlite3/open.dart';
import 'package:sqlite3/sqlite3.dart';

/// Snapshot of all persisted user state loaded at app startup.
@immutable
class PersistedAppState {
  const PersistedAppState({
    this.profile,
    this.events = const [],
    this.settings = const AppSettingsState(),
    this.hints = const HomeHintsState(),
    this.onboardingComplete = false,
  });

  final eng.UserProfile? profile;
  final List<eng.EngineEvent> events;
  final AppSettingsState settings;
  final HomeHintsState hints;
  final bool onboardingComplete;
}

/// Persistence boundary for Heartwood's local-only recovery journal.
abstract class HeartwoodStore {
  Future<PersistedAppState> loadState();
  Future<void> saveProfile(eng.UserProfile profile);
  Future<void> saveSettings(AppSettingsState settings);
  Future<void> saveHints(HomeHintsState hints);
  Future<void> saveOnboardingComplete(bool complete);
  Future<void> appendEvent(eng.EngineEvent event);
  Future<void> replaceDayEvents(
    eng.LocalDate date,
    List<eng.EngineEvent> events,
  );
  Future<void> restoreState(PersistedAppState state);
  Future<String> exportBackupJson();
  Future<void> close();
}

/// Encrypted SQLite / SQLCipher implementation of [HeartwoodStore].
class EncryptedSqliteStore implements HeartwoodStore {
  EncryptedSqliteStore._(this._db) {
    _initSchema();
  }

  static const String _dbFileName = 'heartwood.db';
  static const String _keyStorageName = 'heartwood_db_key_v1';
  static const String _metaProfileKey = 'profile';
  static const String _metaSettingsKey = 'settings';
  static const String _metaHintsKey = 'hints';
  static const String _metaOnboardingKey = 'onboarding_complete';
  static final RegExp _hexKeyPattern = RegExp(r'^[0-9a-f]{64}$');

  final Database _db;

  /// Opens the default encrypted on-device database using Android Keystore /
  /// Keychain for the 256-bit SQLCipher key.
  static Future<EncryptedSqliteStore> openDefault({
    FlutterSecureStorage? secureStorage,
    Future<Directory> Function()? directoryProvider,
  }) async {
    if (!kIsWeb && Platform.isAndroid) {
      open.overrideFor(OperatingSystem.android, openCipherOnAndroid);
    }

    final dir = await (directoryProvider ?? getApplicationDocumentsDirectory)();
    final dbPath = '${dir.path}${Platform.pathSeparator}$_dbFileName';
    final storage = secureStorage ?? const FlutterSecureStorage();

    var hexKey = await storage.read(key: _keyStorageName);
    if (hexKey == null || !_hexKeyPattern.hasMatch(hexKey)) {
      hexKey = _generateHexKey256();
      await storage.write(key: _keyStorageName, value: hexKey);
    }

    final db = sqlite3.open(dbPath);
    // SQLite PRAGMA key does not accept bound parameters; hexKey is strictly
    // validated against ^[0-9a-f]{64}$ above.
    db.execute("PRAGMA key = \"x'$hexKey'\";");
    db.select('PRAGMA cipher_version;');
    debugPrint('[Heartwood] Opened encrypted DB at $dbPath');
    return EncryptedSqliteStore._(db);
  }

  /// Opens an in-memory SQLite database for deterministic unit tests.
  @visibleForTesting
  factory EncryptedSqliteStore.inMemory() {
    final db = sqlite3.openInMemory();
    return EncryptedSqliteStore._(db);
  }

  static String _generateHexKey256() {
    final rng = Random.secure();
    final buf = StringBuffer();
    for (var i = 0; i < 32; i++) {
      buf.write(rng.nextInt(256).toRadixString(16).padLeft(2, '0'));
    }
    return buf.toString();
  }

  void _initSchema() {
    _db.execute('''
      CREATE TABLE IF NOT EXISTS kv_meta (
        key TEXT PRIMARY KEY,
        value_json TEXT NOT NULL
      );
    ''');
    _db.execute('''
      CREATE TABLE IF NOT EXISTS events (
        id TEXT PRIMARY KEY,
        at_ms INTEGER NOT NULL,
        local_date TEXT NOT NULL,
        kind TEXT NOT NULL,
        payload_json TEXT NOT NULL
      );
    ''');
    _db.execute('''
      CREATE INDEX IF NOT EXISTS idx_events_local_date
      ON events (local_date, at_ms);
    ''');
  }

  @override
  Future<PersistedAppState> loadState() async {
    final profileJson = _readMeta(_metaProfileKey);
    final settingsJson = _readMeta(_metaSettingsKey);
    final hintsJson = _readMeta(_metaHintsKey);
    final onboardingJson = _readMeta(_metaOnboardingKey);

    final eventRows = _db.select(
      'SELECT payload_json FROM events ORDER BY at_ms ASC, id ASC',
    );
    final events = <eng.EngineEvent>[];
    for (final row in eventRows) {
      final raw = row['payload_json'] as String?;
      if (raw == null || raw.isEmpty) continue;
      final decoded = jsonDecode(raw) as Map<String, Object?>;
      events.add(decodeEngineEvent(decoded));
    }

    final profile = profileJson == null
        ? null
        : decodeUserProfile(jsonDecode(profileJson) as Map<String, Object?>);
    final settings = settingsJson == null
        ? const AppSettingsState()
        : decodeSettings(jsonDecode(settingsJson) as Map<String, Object?>);
    final hints = hintsJson == null
        ? const HomeHintsState()
        : decodeHints(jsonDecode(hintsJson) as Map<String, Object?>);
    final onboardingComplete = onboardingJson == null
        ? false
        : ((jsonDecode(onboardingJson) as Map<String, Object?>)['complete']
                as bool? ??
            false);

    return PersistedAppState(
      profile: profile,
      events: events,
      settings: settings,
      hints: hints,
      onboardingComplete: onboardingComplete,
    );
  }

  String? _readMeta(String key) {
    final rows = _db.select(
      'SELECT value_json FROM kv_meta WHERE key = ?',
      [key],
    );
    if (rows.isEmpty) return null;
    return rows.first['value_json'] as String?;
  }

  void _writeMeta(String key, Map<String, Object?> payload) {
    _db.execute(
      'INSERT OR REPLACE INTO kv_meta (key, value_json) VALUES (?, ?)',
      [key, jsonEncode(payload)],
    );
  }

  @override
  Future<void> saveProfile(eng.UserProfile profile) async {
    _writeMeta(_metaProfileKey, encodeUserProfile(profile));
  }

  @override
  Future<void> saveSettings(AppSettingsState settings) async {
    _writeMeta(_metaSettingsKey, encodeSettings(settings));
  }

  @override
  Future<void> saveHints(HomeHintsState hints) async {
    _writeMeta(_metaHintsKey, encodeHints(hints));
  }

  @override
  Future<void> saveOnboardingComplete(bool complete) async {
    _writeMeta(_metaOnboardingKey, {'complete': complete});
  }

  @override
  Future<void> appendEvent(eng.EngineEvent event) async {
    _db.execute(
      'INSERT OR REPLACE INTO events (id, at_ms, local_date, kind, payload_json) '
      'VALUES (?, ?, ?, ?, ?)',
      [
        event.id,
        event.at.millisecondsSinceEpoch,
        event.localDate.toIsoDate(),
        _eventKindName(event),
        jsonEncode(encodeEngineEvent(event)),
      ],
    );
  }

  @override
  Future<void> replaceDayEvents(
    eng.LocalDate date,
    List<eng.EngineEvent> events,
  ) async {
    _db.execute('BEGIN IMMEDIATE');
    try {
      _db.execute(
        'DELETE FROM events WHERE local_date = ?',
        [date.toIsoDate()],
      );
      for (final event in events) {
        _db.execute(
          'INSERT OR REPLACE INTO events (id, at_ms, local_date, kind, payload_json) '
          'VALUES (?, ?, ?, ?, ?)',
          [
            event.id,
            event.at.millisecondsSinceEpoch,
            event.localDate.toIsoDate(),
            _eventKindName(event),
            jsonEncode(encodeEngineEvent(event)),
          ],
        );
      }
      _db.execute('COMMIT');
    } catch (_) {
      _db.execute('ROLLBACK');
      rethrow;
    }
  }

  @override
  Future<void> restoreState(PersistedAppState state) async {
    _db.execute('BEGIN IMMEDIATE');
    try {
      _db.execute('DELETE FROM kv_meta');
      _db.execute('DELETE FROM events');
      if (state.profile != null) {
        _writeMeta(_metaProfileKey, encodeUserProfile(state.profile!));
      }
      _writeMeta(_metaSettingsKey, encodeSettings(state.settings));
      _writeMeta(_metaHintsKey, encodeHints(state.hints));
      _writeMeta(_metaOnboardingKey, {'complete': state.onboardingComplete});
      for (final event in state.events) {
        _db.execute(
          'INSERT OR REPLACE INTO events (id, at_ms, local_date, kind, payload_json) '
          'VALUES (?, ?, ?, ?, ?)',
          [
            event.id,
            event.at.millisecondsSinceEpoch,
            event.localDate.toIsoDate(),
            _eventKindName(event),
            jsonEncode(encodeEngineEvent(event)),
          ],
        );
      }
      _db.execute('COMMIT');
    } catch (_) {
      _db.execute('ROLLBACK');
      rethrow;
    }
  }

  @override
  Future<String> exportBackupJson() async {
    final state = await loadState();
    return encodeBackupPayload(state);
  }

  @override
  Future<void> close() async {
    _db.dispose();
  }
}

/// Pure in-memory [HeartwoodStore] for tests or fallback when native SQLite
/// is unavailable on a host runner.
class InMemoryHeartwoodStore implements HeartwoodStore {
  eng.UserProfile? _profile;
  AppSettingsState _settings = const AppSettingsState();
  HomeHintsState _hints = const HomeHintsState();
  bool _onboardingComplete = false;
  final List<eng.EngineEvent> _events = [];

  @override
  Future<PersistedAppState> loadState() async {
    final sorted = List<eng.EngineEvent>.of(_events)
      ..sort((a, b) {
        final cmp = a.at.compareTo(b.at);
        return cmp != 0 ? cmp : a.id.compareTo(b.id);
      });
    return PersistedAppState(
      profile: _profile,
      events: List.unmodifiable(sorted),
      settings: _settings,
      hints: _hints,
      onboardingComplete: _onboardingComplete,
    );
  }

  @override
  Future<void> saveProfile(eng.UserProfile profile) async {
    _profile = profile;
  }

  @override
  Future<void> saveSettings(AppSettingsState settings) async {
    _settings = settings;
  }

  @override
  Future<void> saveHints(HomeHintsState hints) async {
    _hints = hints;
  }

  @override
  Future<void> saveOnboardingComplete(bool complete) async {
    _onboardingComplete = complete;
  }

  @override
  Future<void> appendEvent(eng.EngineEvent event) async {
    _events.removeWhere((e) => e.id == event.id);
    _events.add(event);
  }

  @override
  Future<void> replaceDayEvents(
    eng.LocalDate date,
    List<eng.EngineEvent> events,
  ) async {
    _events.removeWhere((e) => e.localDate == date);
    _events.addAll(events);
  }

  @override
  Future<void> restoreState(PersistedAppState state) async {
    _profile = state.profile;
    _settings = state.settings;
    _hints = state.hints;
    _onboardingComplete = state.onboardingComplete;
    _events
      ..clear()
      ..addAll(state.events);
  }

  @override
  Future<String> exportBackupJson() async {
    final state = await loadState();
    return encodeBackupPayload(state);
  }

  @override
  Future<void> close() async {}
}

PersistedAppState decodeBackupPayload(String rawJson) {
  final json = jsonDecode(rawJson) as Map<String, Object?>;
  final rawProfile = json['profile'];
  final rawSettings = json['settings'];
  final rawHints = json['hints'];
  final rawEvents = json['events'];

  final events = <eng.EngineEvent>[];
  if (rawEvents is List<Object?>) {
    for (final item in rawEvents) {
      if (item is Map<String, Object?>) {
        events.add(decodeEngineEvent(item));
      }
    }
  }

  return PersistedAppState(
    profile: rawProfile is Map<String, Object?>
        ? decodeUserProfile(rawProfile)
        : null,
    events: events,
    settings: rawSettings is Map<String, Object?>
        ? decodeSettings(rawSettings)
        : const AppSettingsState(),
    hints: rawHints is Map<String, Object?>
        ? decodeHints(rawHints)
        : const HomeHintsState(),
    onboardingComplete: (json['onboardingComplete'] as bool?) ?? false,
  );
}

String encodeBackupPayload(PersistedAppState state) {
  final payload = <String, Object?>{
    'version': 1,
    'exportedAt': DateTime.now().toIso8601String(),
    'onboardingComplete': state.onboardingComplete,
    'profile': state.profile == null ? null : encodeUserProfile(state.profile!),
    'settings': encodeSettings(state.settings),
    'hints': encodeHints(state.hints),
    'events': [
      for (final e in state.events) encodeEngineEvent(e),
    ],
  };
  return const JsonEncoder.withIndent('  ').convert(payload);
}

Map<String, Object?> encodeUserProfile(eng.UserProfile profile) => {
      'quitAtMs': profile.quitAt.millisecondsSinceEpoch,
      'quitLocalDate': profile.quitLocalDate.toIsoDate(),
      'ageAtQuit': profile.ageAtQuit,
      'sex': profile.sex.name,
      'cigsPerDay': profile.cigsPerDay,
      'yearsSmoked': profile.yearsSmoked,
      'pattern': profile.pattern.name,
      'mainProduct': profile.mainProduct.name,
      'species': profile.species.name,
      'treeSeed': profile.treeSeed,
      'city': profile.city,
      'pricePerUnit': profile.pricePerUnit,
    };

eng.UserProfile decodeUserProfile(Map<String, Object?> json) {
  final quitAtMs = (json['quitAtMs'] as num).toInt();
  final quitLocalIso = json['quitLocalDate'] as String?;
  return eng.UserProfile(
    quitAt: DateTime.fromMillisecondsSinceEpoch(quitAtMs),
    quitLocalDate:
        quitLocalIso == null ? null : _parseLocalDate(quitLocalIso),
    ageAtQuit: (json['ageAtQuit'] as num).toInt(),
    sex: _enumByName(eng.Sex.values, json['sex'], eng.Sex.unspecified),
    cigsPerDay: (json['cigsPerDay'] as num).toDouble(),
    yearsSmoked: (json['yearsSmoked'] as num).toDouble(),
    pattern: _enumByName(
      eng.SmokingPattern.values,
      json['pattern'],
      eng.SmokingPattern.daily,
    ),
    mainProduct: _enumByName(
      eng.SlipKind.values,
      json['mainProduct'],
      eng.SlipKind.cigarette,
    ),
    species: _enumByName(
      eng.Species.values,
      json['species'],
      eng.Species.neem,
    ),
    treeSeed: (json['treeSeed'] as num?)?.toInt() ?? 7,
    city: json['city'] as String?,
    pricePerUnit: (json['pricePerUnit'] as num?)?.toDouble(),
  );
}

Map<String, Object?> encodeSettings(AppSettingsState settings) => {
      'displayName': settings.displayName,
      'avatar': settings.avatar.name,
      'reminderEnabled': settings.reminderEnabled,
      'reminderHour': settings.reminderHour,
      'reminderMinute': settings.reminderMinute,
      'cityAirEnabled': settings.cityAirEnabled,
      'cityName': settings.cityName,
      'cityPm25': settings.cityPm25,
      'fetchAirOnline': settings.fetchAirOnline,
      'airPurifier': settings.airPurifier,
      'n95Mask': settings.n95Mask,
      'airSource': settings.airSource,
      'engineLabUnlocked': settings.engineLabUnlocked,
    };

AppSettingsState decodeSettings(Map<String, Object?> json) => AppSettingsState(
      displayName: (json['displayName'] as String?) ?? '',
      avatar: _enumByName(
        ProfileAvatar.values,
        json['avatar'],
        ProfileAvatar.sprout,
      ),
      reminderEnabled: (json['reminderEnabled'] as bool?) ?? true,
      reminderHour: (json['reminderHour'] as num?)?.toInt() ?? 21,
      reminderMinute: (json['reminderMinute'] as num?)?.toInt() ?? 0,
      cityAirEnabled: (json['cityAirEnabled'] as bool?) ?? false,
      cityName: (json['cityName'] as String?) ?? 'Gurugram',
      cityPm25: (json['cityPm25'] as num?)?.toInt() ?? 180,
      fetchAirOnline: (json['fetchAirOnline'] as bool?) ?? true,
      airPurifier: (json['airPurifier'] as bool?) ?? false,
      n95Mask: (json['n95Mask'] as bool?) ?? false,
      airSource: (json['airSource'] as String?) ?? 'seasonal',
      engineLabUnlocked: (json['engineLabUnlocked'] as bool?) ?? false,
    );

Map<String, Object?> encodeHints(HomeHintsState hints) => {
      'showTapHint': hints.showTapHint,
      'showHoldHint': hints.showHoldHint,
      'showPullHint': hints.showPullHint,
    };

HomeHintsState decodeHints(Map<String, Object?> json) => HomeHintsState(
      showTapHint: (json['showTapHint'] as bool?) ?? true,
      showHoldHint: (json['showHoldHint'] as bool?) ?? true,
      showPullHint: (json['showPullHint'] as bool?) ?? true,
    );

String _eventKindName(eng.EngineEvent event) => switch (event) {
      eng.SlipEvent() => 'slip',
      eng.CleanCheckInEvent() => 'clean_check_in',
      eng.CravingWinEvent() => 'craving_win',
      eng.AirReadingEvent() => 'air_reading',
    };

Map<String, Object?> encodeEngineEvent(eng.EngineEvent event) {
  final base = <String, Object?>{
    'kind': _eventKindName(event),
    'id': event.id,
    'atMs': event.at.millisecondsSinceEpoch,
    'localDate': event.localDate.toIsoDate(),
  };
  switch (event) {
    case eng.SlipEvent(:final kind, :final amount, :final note):
      base['slipKind'] = kind.name;
      base['amount'] = amount.name;
      if (note != null) base['note'] = note;
    case eng.CleanCheckInEvent():
      break;
    case eng.CravingWinEvent(:final method):
      base['method'] = method.name;
    case eng.AirReadingEvent(
        :final pm25,
        :final source,
        :final purifier,
        :final n95,
      ):
      base['pm25'] = pm25;
      base['airSource'] = source.name;
      base['purifier'] = purifier;
      base['n95'] = n95;
  }
  return base;
}

eng.EngineEvent decodeEngineEvent(Map<String, Object?> json) {
  final id = json['id'] as String;
  final at = DateTime.fromMillisecondsSinceEpoch((json['atMs'] as num).toInt());
  final localDateIso = json['localDate'] as String?;
  final localDate =
      localDateIso == null ? null : _parseLocalDate(localDateIso);
  final kind = json['kind'] as String?;

  switch (kind) {
    case 'slip':
      return eng.SlipEvent(
        id: id,
        at: at,
        localDate: localDate,
        kind: _enumByName(
          eng.SlipKind.values,
          json['slipKind'],
          eng.SlipKind.cigarette,
        ),
        amount: _enumByName(
          eng.SlipAmount.values,
          json['amount'],
          eng.SlipAmount.one,
        ),
        note: json['note'] as String?,
      );
    case 'craving_win':
      return eng.CravingWinEvent(
        id: id,
        at: at,
        localDate: localDate,
        method: _enumByName(
          eng.CravingWinMethod.values,
          json['method'],
          eng.CravingWinMethod.breathed,
        ),
      );
    case 'air_reading':
      return eng.AirReadingEvent(
        id: id,
        at: at,
        localDate: localDate,
        pm25: (json['pm25'] as num).toDouble(),
        source: _enumByName(
          eng.AirSource.values,
          json['airSource'],
          eng.AirSource.manual,
        ),
        purifier: (json['purifier'] as bool?) ?? false,
        n95: (json['n95'] as bool?) ?? false,
      );
    case 'clean_check_in':
    default:
      return eng.CleanCheckInEvent(
        id: id,
        at: at,
        localDate: localDate,
      );
  }
}

T _enumByName<T extends Enum>(List<T> values, Object? raw, T fallback) {
  if (raw is! String) return fallback;
  for (final value in values) {
    if (value.name == raw) return value;
  }
  return fallback;
}

eng.LocalDate _parseLocalDate(String iso) {
  final dt = DateTime.parse(iso);
  return eng.LocalDate(dt.year, dt.month, dt.day);
}
