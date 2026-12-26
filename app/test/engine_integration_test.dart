// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heartwood/screens/engine_lab_screen.dart';
import 'package:heartwood/screens/settings_screen.dart';
import 'package:heartwood/state/slip_models.dart';
import 'package:heartwood/state/tree_snapshot.dart';
import 'package:heartwood/theme/heartwood_theme.dart';
import 'package:heartwood_engine/heartwood_engine.dart' as eng;

void main() {
  group('Engine-backed HomeController', () {
    final quitAt = DateTime(2026, 1, 1, 9, 0);

    HomeController makeController({
      int dayOffset = 60,
      List<eng.EngineEvent> events = const [],
    }) {
      return HomeController.engine(
        clock: () => DateTime(2026, 1, 1, 22, 0).add(Duration(days: dayOffset)),
        profile: eng.UserProfile(
          quitAt: quitAt,
          ageAtQuit: 26,
          cigsPerDay: 3.8,
          yearsSmoked: 3.16,
          pricePerUnit: 18.0,
        ),
        events: events,
      );
    }

    test('logCleanToday records check-in and prevents double counting', () {
      final controller = makeController(dayOffset: 60);
      expect(controller.isEngineBacked, isTrue);
      expect(controller.snapshot.loggedToday, isFalse);

      expect(controller.logCleanToday(), isTrue);
      expect(controller.snapshot.loggedToday, isTrue);
      expect(controller.logCleanToday(), isFalse);
    });

    test('logSlip assigns real engine weather, scars, and recovery clocks', () {
      final controller = makeController(dayOffset: 60);
      final beforeHealth = controller.snapshot.health;

      final weather = controller.logSlip(
        kind: SlipKind.hookah,
        amount: SlipAmount.one,
      );

      expect(weather, equals(TreeWeather.downpour));
      expect(controller.snapshot.slips, equals(1));
      expect(controller.snapshot.health, lessThan(beforeHealth));
      expect(controller.recoveryClocks.first.fraction, lessThan(0.1));
    });

    test('logCravingWin caps blossoms at 3/day without adding clean days', () {
      final controller = makeController(dayOffset: 10);
      final initialClean = controller.snapshot.daysClean;

      for (var i = 0; i < 5; i++) {
        controller.logCravingWin(usedGum: i.isEven);
      }

      expect(controller.snapshot.blossoms, equals(3));
      expect(controller.snapshot.daysClean, equals(initialClean));
    });

    test('confirmGapAllClean resolves pendingGapDays via real replay', () {
      final controller = makeController(dayOffset: 10);
      expect(controller.snapshot.pendingGapDays, isNotEmpty);

      controller.confirmGapAllClean();
      expect(controller.snapshot.pendingGapDays, isEmpty);
    });

    test('setCalendarDayStatus edits a past day and re-runs replay', () {
      final today = DateTime(2026, 3, 2);
      final pastDay = DateTime(2026, 2, 15);
      final controller = makeController(dayOffset: 60);

      controller.setCalendarDayStatus(pastDay, isSlip: true, today: today);
      expect(controller.snapshot.slips, equals(1));

      controller.setCalendarDayStatus(pastDay, isSlip: false, today: today);
      expect(controller.snapshot.slips, equals(0));
    });

    test('updateEngineConstants changes durable live without mutating history',
        () {
      final controller = makeController(dayOffset: 60);
      final beforeDurable = controller.snapshot.durable;

      controller.updateEngineConstants(
        const eng.EngineConstants.defaults().copyWith(durableHalfDays: 45.0),
      );
      expect(controller.snapshot.durable, greaterThan(beforeDurable));

      controller.updateEngineConstants(const eng.EngineConstants.defaults());
      expect(controller.snapshot.durable, closeTo(beforeDurable, 1e-9));
    });
  });

  testWidgets('EngineLabScreen opens from Settings after 7 taps on Version',
      (tester) async {
    final controller = HomeController.live(
      clock: () => DateTime(2026, 6, 15, 22, 0),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: HeartwoodTheme.light(),
        home: SettingsScreen(controller: controller),
      ),
    );

    await tester.ensureVisible(find.text('Version'));
    for (var i = 0; i < 7; i++) {
      await tester.tap(find.text('Version'));
      await tester.pump();
    }

    await tester.ensureVisible(find.text('Engine lab'));
    await tester.tap(find.text('Engine lab'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.byType(EngineLabScreen), findsOneWidget);
    expect(find.text('Engine version: ${eng.engineVersion}'), findsOneWidget);
    expect(find.text('Reset defaults'), findsOneWidget);
  });
}
