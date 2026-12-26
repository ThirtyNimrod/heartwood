import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:heartwood/storage/heartwood_store.dart';
import 'package:heartwood_engine/heartwood_engine.dart' as eng;
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

const int kEveningReminderNotificationId = 1001;
const int kEveningConfirmedNotificationId = 1002;
const String kEveningChannelId = 'heartwood_evening_checkin';
const String kEveningChannelName = 'Evening check-in';
const String kLogCleanActionId = 'log_clean_today';
const String kOpenHeartwoodActionId = 'open_heartwood';

/// Computes the next local [DateTime] for a daily reminder at [hour]:[minute].
///
/// Schedules for today if [now] is strictly before today's target time,
/// otherwise schedules for tomorrow at [hour]:[minute].
DateTime nextDailyReminderDateTime(DateTime now, int hour, int minute) {
  final h = hour.clamp(0, 23);
  final m = minute.clamp(0, 59);
  final candidate = DateTime(now.year, now.month, now.day, h, m);
  if (candidate.isAfter(now)) {
    return candidate;
  }
  return DateTime(now.year, now.month, now.day + 1, h, m);
}

/// Interface for scheduling and handling Heartwood's evening check-in.
abstract class ReminderService {
  Future<void> initialize({void Function()? onLogCleanAction});
  Future<void> syncSchedule({
    required bool enabled,
    required int hour,
    required int minute,
  });
  Future<void> showLoggedConfirmation();
}

/// No-op [ReminderService] for unit/widget tests when notifications are not
/// under test.
class NoopReminderService implements ReminderService {
  @override
  Future<void> initialize({void Function()? onLogCleanAction}) async {}

  @override
  Future<void> syncSchedule({
    required bool enabled,
    required int hour,
    required int minute,
  }) async {}

  @override
  Future<void> showLoggedConfirmation() async {}
}

/// Recording [ReminderService] for verifying schedule syncs in tests.
class RecordingReminderService implements ReminderService {
  final List<({bool enabled, int hour, int minute})> calls = [];
  int confirmationCount = 0;

  @override
  Future<void> initialize({void Function()? onLogCleanAction}) async {}

  @override
  Future<void> syncSchedule({
    required bool enabled,
    required int hour,
    required int minute,
  }) async {
    calls.add((enabled: enabled, hour: hour, minute: minute));
  }

  @override
  Future<void> showLoggedConfirmation() async {
    confirmationCount += 1;
  }
}

/// Top-level background handler for the "Smoke-free today" notification action.
@pragma('vm:entry-point')
Future<void> heartwoodNotificationBackgroundHandler(
  NotificationResponse response,
) async {
  if (response.actionId != kLogCleanActionId) return;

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
            id: 'notif-${now.millisecondsSinceEpoch}',
            at: now,
            localDate: today,
          ),
        );
      }
    } finally {
      await store.close();
    }
  } catch (e, st) {
    debugPrint('[Heartwood] Background reminder log failed: $e\n$st');
  }

  try {
    final plugin = FlutterLocalNotificationsPlugin();
    await plugin.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
    );
    await _showLoggedConfirmationWith(plugin);
  } catch (e, st) {
    debugPrint('[Heartwood] Background confirmation failed: $e\n$st');
  }
}

Future<void> _showLoggedConfirmationWith(
  FlutterLocalNotificationsPlugin plugin,
) {
  return plugin.show(
    kEveningConfirmedNotificationId,
    'Evening check-in',
    'Logged. See you tomorrow. Your tree will glow when you next open it.',
    const NotificationDetails(
      android: AndroidNotificationDetails(
        kEveningChannelId,
        kEveningChannelName,
        channelDescription:
            'Daily gentle check-in to mark today smoke-free.',
        importance: Importance.defaultImportance,
        priority: Priority.defaultPriority,
      ),
    ),
  );
}

/// Android/local implementation of [ReminderService] powered by
/// `flutter_local_notifications`.
class LocalReminderService implements ReminderService {
  LocalReminderService({
    FlutterLocalNotificationsPlugin? plugin,
    DateTime Function()? clock,
  })  : _plugin = plugin ?? FlutterLocalNotificationsPlugin(),
        _clock = clock ?? DateTime.now;

  final FlutterLocalNotificationsPlugin _plugin;
  final DateTime Function() _clock;
  bool _initialized = false;
  bool _tzInitialized = false;
  void Function()? _onLogCleanAction;

  @override
  Future<void> initialize({void Function()? onLogCleanAction}) async {
    _onLogCleanAction = onLogCleanAction;
    if (_initialized) return;

    if (!_tzInitialized) {
      tz_data.initializeTimeZones();
      _tzInitialized = true;
    }

    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    );

    await _plugin.initialize(
      settings,
      onDidReceiveNotificationResponse: (response) {
        if (response.actionId == kLogCleanActionId) {
          _onLogCleanAction?.call();
        }
      },
      onDidReceiveBackgroundNotificationResponse:
          heartwoodNotificationBackgroundHandler,
    );

    final launchDetails = await _plugin.getNotificationAppLaunchDetails();
    final launchResp = launchDetails?.notificationResponse;
    if ((launchDetails?.didNotificationLaunchApp ?? false) &&
        launchResp?.actionId == kLogCleanActionId) {
      _onLogCleanAction?.call();
    }

    _initialized = true;
  }

  @override
  Future<void> syncSchedule({
    required bool enabled,
    required int hour,
    required int minute,
  }) async {
    if (!_initialized) {
      await initialize(onLogCleanAction: _onLogCleanAction);
    }

    if (!enabled) {
      await _plugin.cancel(kEveningReminderNotificationId);
      return;
    }

    final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    await androidPlugin?.requestNotificationsPermission();

    final now = _clock();
    final nextLocal = nextDailyReminderDateTime(now, hour, minute);
    final until = nextLocal.difference(now);
    final scheduledUtc = tz.TZDateTime.now(tz.UTC).add(until);

    await _plugin.zonedSchedule(
      kEveningReminderNotificationId,
      'Evening check-in',
      'Was today smoke-free? One tap logs it.',
      scheduledUtc,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          kEveningChannelId,
          kEveningChannelName,
          channelDescription:
              'Daily gentle check-in to mark today smoke-free.',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
          actions: [
            AndroidNotificationAction(
              kLogCleanActionId,
              'Smoke-free today',
              showsUserInterface: false,
              cancelNotification: true,
            ),
            AndroidNotificationAction(
              kOpenHeartwoodActionId,
              'Open Heartwood',
              showsUserInterface: true,
              cancelNotification: true,
            ),
          ],
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  @override
  Future<void> showLoggedConfirmation() async {
    if (!_initialized) {
      await initialize(onLogCleanAction: _onLogCleanAction);
    }
    await _showLoggedConfirmationWith(_plugin);
  }
}
