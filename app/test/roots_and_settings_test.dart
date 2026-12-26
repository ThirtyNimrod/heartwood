// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heartwood/screens/home_screen.dart';
import 'package:heartwood/screens/roots_screen.dart';
import 'package:heartwood/screens/settings_screen.dart';
import 'package:heartwood/state/roots_models.dart';
import 'package:heartwood/state/tree_snapshot.dart';
import 'package:heartwood/theme/heartwood_theme.dart';

Future<void> _pumpTransition(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 350));
}

void main() {
  group('buildMilestoneLadder', () {
    test('marks reached, now, and later accurately across durations', () {
      final early = buildMilestoneLadder(const Duration(minutes: 30));
      expect(early.first.status, equals(MilestoneStatus.now));
      expect(early[1].status, equals(MilestoneStatus.later));

      final twoDays = buildMilestoneLadder(const Duration(days: 2));
      expect(twoDays[0].status, equals(MilestoneStatus.reached));
      expect(twoDays[1].status, equals(MilestoneStatus.now));
      expect(twoDays[2].status, equals(MilestoneStatus.later));

      final twentyFiveDays = buildMilestoneLadder(const Duration(days: 25));
      expect(twentyFiveDays[3].status, equals(MilestoneStatus.reached));
      expect(twentyFiveDays[4].status, equals(MilestoneStatus.now));
      expect(twentyFiveDays[5].status, equals(MilestoneStatus.later));

      final twoYears = buildMilestoneLadder(const Duration(days: 730));
      expect(twoYears[6].status, equals(MilestoneStatus.now));
      expect(twoYears[7].status, equals(MilestoneStatus.later));
    });
  });

  group('lifeYearsCardForAge', () {
    test('returns confirmed L12 values per age bracket', () {
      expect(lifeYearsCardForAge(26).body, contains('10 years'));
      expect(lifeYearsCardForAge(40).body, contains('9 years'));
      expect(lifeYearsCardForAge(50).body, contains('6 years'));
      expect(lifeYearsCardForAge(60).body, contains('4 years'));
      expect(lifeYearsCardForAge(70).body, isNot(contains('years of life')));
    });
  });

  group('HomeController Roots & Settings', () {
    test('setSpecies preserves growth, slips, and blossoms', () {
      final controller = HomeController.demo();
      controller.setSpecies(TreeSpecies.banyan);
      expect(controller.snapshot.species, equals(TreeSpecies.banyan));
      expect(controller.snapshot.daysClean, equals(60));
      expect(controller.snapshot.slips, equals(1));
      expect(controller.snapshot.blossoms, equals(3));
    });

    test('setCalendarDayStatus toggles a day between slip and smoke-free', () {
      final today = DateTime(2026, 12, 23);
      final day = DateTime(2026, 12, 12);
      final controller = HomeController.demo();

      expect(controller.statusForDay(day, today), equals(DayStatus.cleanConfirmed));
      controller.setCalendarDayStatus(day, isSlip: true, today: today);
      expect(controller.statusForDay(day, today), equals(DayStatus.slip));
      expect(controller.snapshot.slips, equals(2));

      controller.setCalendarDayStatus(day, isSlip: false, today: today);
      expect(controller.statusForDay(day, today), equals(DayStatus.cleanConfirmed));
      expect(controller.snapshot.slips, equals(1));
    });
  });

  testWidgets('RootsScreen displays sections, hides city air by default, and edits calendar',
      (tester) async {
    final controller = HomeController.demo();
    await tester.pumpWidget(
      MaterialApp(
        theme: HeartwoodTheme.light(),
        home: HomeScreen(
          controller: controller,
          clock: () => DateTime(2026, 12, 23, 12, 0),
        ),
      ),
    );

    await tester.tap(find.text('Roots'));
    await _pumpTransition(tester);

    expect(find.byType(RootsScreen), findsOneWidget);
    expect(find.text('Your roots'), findsOneWidget);
    expect(find.text('Your heartwood'), findsOneWidget);
    expect(find.text('How your body is recovering'), findsOneWidget);
    expect(find.text('Carbon monoxide and heart rate'), findsOneWidget);
    expect(find.text('Recovery milestones'), findsOneWidget);
    expect(find.text('Quitting at 26'), findsOneWidget);
    expect(find.textContaining('Estimated city air'), findsNothing);

    // Edit day 12 in December calendar to slip
    await tester.ensureVisible(find.text('12'));
    await tester.tap(find.text('12'));
    await _pumpTransition(tester);

    await tester.tap(find.text('I slipped'));
    await _pumpTransition(tester);

    expect(controller.snapshot.slips, equals(2));
  });

  testWidgets('SettingsScreen updates species, city air, hints, and unlocks Engine lab',
      (tester) async {
    final controller = HomeController.demo();
    await tester.pumpWidget(
      MaterialApp(
        theme: HeartwoodTheme.light(),
        home: HomeScreen(
          controller: controller,
          clock: () => DateTime(2026, 12, 23, 12, 0),
        ),
      ),
    );

    // Navigate Home -> Roots -> Settings
    await tester.tap(find.text('Roots'));
    await _pumpTransition(tester);

    await tester.tap(find.byIcon(Icons.settings_outlined));
    await _pumpTransition(tester);

    expect(find.byType(SettingsScreen), findsOneWidget);

    // Change species to Banyan
    await tester.tap(find.text('Species'));
    await _pumpTransition(tester);
    await tester.tap(find.text('Banyan'));
    await _pumpTransition(tester);
    expect(controller.snapshot.species, equals(TreeSpecies.banyan));

    // Toggle City air on
    await tester.ensureVisible(find.text('Show city air as haze'));
    await tester.tap(find.text('Show city air as haze'));
    await tester.pump();
    expect(controller.settings.cityAirEnabled, isTrue);

    // Restore hints
    await tester.ensureVisible(find.text('Show gesture hints again'));
    await tester.tap(find.text('Show gesture hints again'));
    await tester.pump();
    expect(
      find.text(
        'Done. They will show on your tree until each gesture is used.',
      ),
      findsOneWidget,
    );

    // Tap Version 3 times -> countdown, then 7 times -> Engine lab
    await tester.ensureVisible(find.text('Version'));
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.text('Version'));
      await tester.pump();
    }
    expect(find.text('4 more taps'), findsOneWidget);

    for (var i = 0; i < 4; i++) {
      await tester.tap(find.text('Version'));
      await tester.pump();
    }
    expect(find.text('Engine lab'), findsOneWidget);
    expect(
      find.text('Engine lab is on. It never changes your saved history.'),
      findsOneWidget,
    );

    // Navigate back to Roots and verify Estimated city air is now visible
    await tester.ensureVisible(find.byIcon(Icons.arrow_back_ios_new_rounded));
    await tester.tap(find.byIcon(Icons.arrow_back_ios_new_rounded));
    await _pumpTransition(tester);
    await tester.ensureVisible(find.textContaining('Estimated city air'));
    expect(find.textContaining('Estimated city air'), findsOneWidget);
  });
}
