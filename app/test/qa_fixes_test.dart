// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heartwood/screens/home_screen.dart';
import 'package:heartwood/screens/roots_screen.dart';
import 'package:heartwood/state/roots_models.dart';
import 'package:heartwood/state/slip_models.dart';
import 'package:heartwood/state/tree_snapshot.dart';
import 'package:heartwood/widgets/missing_days_dialog.dart';
import 'package:heartwood_engine/heartwood_engine.dart' as eng;

void main() {
  group('QA fixes', () {
    testWidgets(
        'MissingDaysDialog pins Yes, all smoke-free button with 35 gap days',
        (tester) async {
      final base = DateTime(2026, 11, 1);
      final days = [
        for (var i = 0; i < 35; i++) base.add(Duration(days: i)),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MissingDaysDialog(
              days: days,
              onConfirmAllClean: () {},
              onSaveWithSlips: (_) {},
            ),
          ),
        ),
      );
      await tester.pump();

      final btnFinder = find.text('Yes, all smoke-free');
      expect(btnFinder, findsOneWidget);
      // Button is visible within the 600px viewport without scrolling.
      final rect = tester.getRect(btnFinder);
      expect(rect.bottom, lessThanOrEqualTo(600));
    });

    testWidgets(
        'RootsScreen uses singular 1 craving beaten and non-duplicate Week 4 copy',
        (tester) async {
      final now = DateTime(2026, 12, 25, 12, 0);
      final quitAt = now.subtract(const Duration(days: 35));
      final controller = HomeController.engine(
        clock: () => now,
        profile: eng.UserProfile(
          quitAt: quitAt,
          ageAtQuit: 30,
          cigsPerDay: 10,
          yearsSmoked: 8,
          species: eng.Species.neem,
        ),
        events: [
          eng.CravingWinEvent(
            id: 'w1',
            at: now.subtract(const Duration(days: 1)),
            method: eng.CravingWinMethod.breathed,
          ),
        ],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: RootsScreen(controller: controller, clock: () => now),
        ),
      );
      await tester.pump();

      expect(find.text('craving beaten'), findsOneWidget);
      expect(find.text('cravings beaten'), findsNothing);
      final week4 = buildMilestoneLadder(const Duration(days: 35))
          .firstWhere((r) => r.when == 'Week 4');
      expect(week4.description, isNot(equals(week4.title)));
    });

    testWidgets('HomeScreen semantics label updates after a slip today',
        (tester) async {
      final now = DateTime(2026, 12, 25, 14, 0);
      final controller = HomeController.engine(
        clock: () => now,
        profile: eng.UserProfile(
          quitAt: now.subtract(const Duration(days: 30)),
          ageAtQuit: 30,
          cigsPerDay: 10,
          yearsSmoked: 8,
          species: eng.Species.banyan,
        ),
        events: [
          for (var d = 0; d < 29; d++)
            eng.CleanCheckInEvent(
              id: 'c$d',
              at: now.subtract(Duration(days: 30 - d)),
            ),
        ],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: HomeScreen(controller: controller, clock: () => now),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(
        find.bySemanticsLabel(
          'Smoke-free today. Press and hold to breathe through a craving.',
        ),
        findsOneWidget,
      );

      controller.logSlip(
        kind: SlipKind.cigarette,
        amount: SlipAmount.one,
        at: now,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(
        find.bySemanticsLabel(
          'Logged a slip today. Press and hold to breathe through a craving.',
        ),
        findsOneWidget,
      );
    });
  });
}
