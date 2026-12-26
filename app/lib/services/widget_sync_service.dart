import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:heartwood/state/tree_snapshot.dart';
import 'package:heartwood/storage/heartwood_store.dart';
import 'package:heartwood_engine/heartwood_engine.dart' as eng;
import 'package:home_widget/home_widget.dart';

const String kAndroidSmallWidgetProvider = 'HeartwoodWidgetProvider';
const String kAndroidWideWidgetProvider = 'HeartwoodWideWidgetProvider';
const String kWidgetLogCleanHost = 'log_clean';

/// Formats the zero-numbers label shown on Heartwood home-screen widgets
/// (`docs/heartwood-ui-spec.md` §3.6).
String widgetStatusLabel({required bool loggedToday}) =>
    loggedToday ? 'Today is logged' : 'Tap if smoke-free';

/// Syncs Heartwood's tree state to native home-screen widgets (2×2 and 4×2).
abstract class WidgetSyncService {
  Future<void> initialize({void Function()? onWidgetLogClean});
  Future<void> syncTree({required TreeSnapshot snapshot});
}

/// No-op [WidgetSyncService] for unit/widget tests.
class NoopWidgetSyncService implements WidgetSyncService {
  @override
  Future<void> initialize({void Function()? onWidgetLogClean}) async {}

  @override
  Future<void> syncTree({required TreeSnapshot snapshot}) async {}
}

/// Recording [WidgetSyncService] for verifying widget payload updates in tests.
class RecordingWidgetSyncService implements WidgetSyncService {
  final List<({bool loggedToday, String species, String statusLabel})> calls =
      [];

  @override
  Future<void> initialize({void Function()? onWidgetLogClean}) async {}

  @override
  Future<void> syncTree({required TreeSnapshot snapshot}) async {
    calls.add((
      loggedToday: snapshot.loggedToday,
      species: snapshot.species.name,
      statusLabel: widgetStatusLabel(loggedToday: snapshot.loggedToday),
    ));
  }
}

/// Top-level background callback triggered when the user taps the home-screen
/// widget's "Tap if smoke-free" action (`heartwood://log_clean`).
@pragma('vm:entry-point')
Future<void> heartwoodWidgetBackgroundCallback(Uri? uri) async {
  if (uri?.host != kWidgetLogCleanHost) return;

  try {
    final store = await EncryptedSqliteStore.openDefault();
    try {
      final state = await store.loadState();
      final now = DateTime.now();
      final today = eng.LocalDate.fromDateTime(now);
      final alreadyLogged = state.events.any(
        (e) => e is eng.CleanCheckInEvent && e.localDate == today,
      );
      if (!alreadyLogged) {
        await store.appendEvent(
          eng.CleanCheckInEvent(
            id: 'widget-${now.millisecondsSinceEpoch}',
            at: now,
            localDate: today,
          ),
        );
      }
      await HomeWidget.saveWidgetData<bool>('logged_today', true);
      await HomeWidget.saveWidgetData<String>(
        'status_label',
        widgetStatusLabel(loggedToday: true),
      );
      await HomeWidget.updateWidget(
        androidName: kAndroidSmallWidgetProvider,
      );
      await HomeWidget.updateWidget(
        androidName: kAndroidWideWidgetProvider,
      );
    } finally {
      await store.close();
    }
  } catch (e, st) {
    debugPrint('[Heartwood] Widget background log failed: $e\n$st');
  }
}

/// Android implementation of [WidgetSyncService] via `home_widget`.
class AndroidWidgetSyncService implements WidgetSyncService {
  bool _initialized = false;
  void Function()? _onWidgetLogClean;

  @override
  Future<void> initialize({void Function()? onWidgetLogClean}) async {
    _onWidgetLogClean = onWidgetLogClean;
    if (_initialized) return;

    await HomeWidget.registerInteractivityCallback(
      heartwoodWidgetBackgroundCallback,
    );

    final initialUri = await HomeWidget.initiallyLaunchedFromHomeWidget();
    if (initialUri?.host == kWidgetLogCleanHost) {
      _onWidgetLogClean?.call();
    }

    HomeWidget.widgetClicked.listen((uri) {
      if (uri?.host == kWidgetLogCleanHost) {
        _onWidgetLogClean?.call();
      }
    });

    _initialized = true;
  }

  @override
  Future<void> syncTree({required TreeSnapshot snapshot}) async {
    try {
      await HomeWidget.saveWidgetData<bool>(
        'logged_today',
        snapshot.loggedToday,
      );
      await HomeWidget.saveWidgetData<String>(
        'species',
        snapshot.species.name,
      );
      await HomeWidget.saveWidgetData<String>(
        'weather',
        snapshot.weather.name,
      );
      await HomeWidget.saveWidgetData<String>(
        'status_label',
        widgetStatusLabel(loggedToday: snapshot.loggedToday),
      );
      await HomeWidget.updateWidget(
        androidName: kAndroidSmallWidgetProvider,
      );
      await HomeWidget.updateWidget(
        androidName: kAndroidWideWidgetProvider,
      );
    } catch (e, st) {
      debugPrint('[Heartwood] Widget sync failed: $e\n$st');
    }
  }
}
