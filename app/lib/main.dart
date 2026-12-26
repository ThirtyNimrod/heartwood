import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:heartwood/screens/home_screen.dart';
import 'package:heartwood/screens/onboarding_screen.dart';
import 'package:heartwood/services/reminder_service.dart';
import 'package:heartwood/services/widget_sync_service.dart';
import 'package:heartwood/state/tree_snapshot.dart';
import 'package:heartwood/storage/heartwood_store.dart';
import 'package:heartwood/theme/heartwood_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  HeartwoodStore store;
  try {
    store = await EncryptedSqliteStore.openDefault();
  } catch (e, st) {
    debugPrint('[Heartwood] EncryptedSqliteStore.openDefault failed: $e\n$st');
    store = InMemoryHeartwoodStore();
  }

  final persisted = await store.loadState();
  final hasProfile =
      persisted.onboardingComplete && persisted.profile != null;

  final reminderService = LocalReminderService();
  final widgetSyncService = AndroidWidgetSyncService();

  final controller = hasProfile
      ? HomeController.engine(
          profile: persisted.profile!,
          events: persisted.events,
          settings: persisted.settings,
          hints: persisted.hints,
          store: store,
          reminderService: reminderService,
          widgetSyncService: widgetSyncService,
        )
      : HomeController.live(
          store: store,
          reminderService: reminderService,
          widgetSyncService: widgetSyncService,
        );

  try {
    await reminderService.initialize(
      onLogCleanAction: () {
        controller.logCleanToday();
        unawaited(reminderService.showLoggedConfirmation());
      },
    );
    if (hasProfile) {
      unawaited(reminderService.syncSchedule(
        enabled: controller.settings.reminderEnabled,
        hour: controller.settings.reminderHour,
        minute: controller.settings.reminderMinute,
      ));
    }
  } catch (e, st) {
    debugPrint('[Heartwood] ReminderService init failed: $e\n$st');
  }

  try {
    await widgetSyncService.initialize(
      onWidgetLogClean: () => controller.logCleanToday(),
    );
    if (hasProfile) {
      unawaited(widgetSyncService.syncTree(snapshot: controller.snapshot));
    }
  } catch (e, st) {
    debugPrint('[Heartwood] WidgetSyncService init failed: $e\n$st');
  }

  runApp(
    HeartwoodApp(
      controller: controller,
      showOnboarding: !hasProfile,
    ),
  );
}

/// Root widget for Heartwood.
class HeartwoodApp extends StatelessWidget {
  const HeartwoodApp({
    super.key,
    this.controller,
    this.showOnboarding = false,
    this.clock,
  });

  final HomeController? controller;
  final bool showOnboarding;
  final DateTime Function()? clock;

  @override
  Widget build(BuildContext context) {
    final activeController = controller ?? HomeController.demo();
    return MaterialApp(
      title: 'Heartwood',
      debugShowCheckedModeBanner: false,
      theme: HeartwoodTheme.light(),
      home: _HeartwoodRoot(
        controller: activeController,
        initialShowOnboarding: showOnboarding,
        clock: clock,
      ),
    );
  }
}

class _HeartwoodRoot extends StatefulWidget {
  const _HeartwoodRoot({
    required this.controller,
    required this.initialShowOnboarding,
    this.clock,
  });

  final HomeController controller;
  final bool initialShowOnboarding;
  final DateTime Function()? clock;

  @override
  State<_HeartwoodRoot> createState() => _HeartwoodRootState();
}

class _HeartwoodRootState extends State<_HeartwoodRoot> {
  late bool _showOnboarding;

  @override
  void initState() {
    super.initState();
    _showOnboarding = widget.initialShowOnboarding;
  }

  @override
  Widget build(BuildContext context) {
    if (_showOnboarding) {
      return OnboardingScreen(
        controller: widget.controller,
        clock: widget.clock,
        onComplete: () => setState(() => _showOnboarding = false),
      );
    }
    return HomeScreen(
      controller: widget.controller,
      clock: widget.clock,
    );
  }
}
