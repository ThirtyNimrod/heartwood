import 'package:flutter_test/flutter_test.dart';
import 'package:heartwood/state/slip_models.dart';
import 'package:heartwood/state/tree_snapshot.dart';

void main() {
  group('SlipRecord doses', () {
    test('matches engine spec §5.2 doses across products and amounts', () {
      final dragCig = SlipRecord(
        at: DateTime(2026, 6, 15),
        kind: SlipKind.cigarette,
        amount: SlipAmount.drag,
      );
      expect(dragCig.nicotine, closeTo(0.13, 1e-9));
      expect(dragCig.smoke, closeTo(0.13, 1e-9));
      expect(dragCig.vascularDose, closeTo(0.195, 1e-9));

      final hookahOne = SlipRecord(
        at: DateTime(2026, 6, 15),
        kind: SlipKind.hookah,
        amount: SlipAmount.one,
      );
      expect(hookahOne.nicotine, closeTo(1.5, 1e-9));
      expect(hookahOne.smoke, closeTo(10.0, 1e-9));
      expect(hookahOne.vascularDose, closeTo(10.75, 1e-9));

      final jointOne = SlipRecord(
        at: DateTime(2026, 6, 15),
        kind: SlipKind.joint,
        amount: SlipAmount.one,
      );
      expect(jointOne.nicotine, equals(0.0));
      expect(jointOne.smoke, equals(4.0));
      expect(jointOne.vascularDose, equals(4.0));
    });
  });

  group('HomeController.logSlip', () {
    test('assigns passingShower for a small slip after day 14', () {
      final controller = HomeController(
        snapshot: TreeSnapshot.demo(daysClean: 60, daysSinceQuit: 60),
      );
      final weather = controller.logSlip(
        kind: SlipKind.cigarette,
        amount: SlipAmount.one,
        note: '  stressful call  ',
        at: DateTime(2026, 6, 15, 20, 0),
      );

      expect(weather, equals(TreeWeather.passingShower));
      expect(controller.snapshot.weather, equals(TreeWeather.passingShower));
      expect(controller.snapshot.slips, equals(2));
      expect(controller.snapshot.daysClean, equals(60));
      expect(controller.snapshot.firstCleanAfterWeather, isTrue);
      expect(controller.hints.showPullHint, isFalse);
      expect(controller.loggedSlips.single.note, equals('stressful call'));
    });

    test('assigns downpour for hookah or heavy slip after day 14', () {
      final controller = HomeController(
        snapshot: TreeSnapshot.demo(daysClean: 60, daysSinceQuit: 60),
      );
      final weather = controller.logSlip(
        kind: SlipKind.hookah,
        amount: SlipAmount.one,
      );
      expect(weather, equals(TreeWeather.downpour));
    });

    test('assigns earlyStorm before day 14', () {
      final controller = HomeController(
        snapshot: TreeSnapshot.demo(daysClean: 5, daysSinceQuit: 5),
      );
      final weather = controller.logSlip(
        kind: SlipKind.cigarette,
        amount: SlipAmount.one,
      );
      expect(weather, equals(TreeWeather.earlyStorm));
    });

    test('assigns buildingWind on second slip day within 7 days', () {
      final controller = HomeController(
        snapshot: TreeSnapshot.demo(daysClean: 60, daysSinceQuit: 60),
      );
      controller.logSlip(
        kind: SlipKind.cigarette,
        amount: SlipAmount.one,
        at: DateTime(2026, 6, 15, 19, 0),
      );
      final second = controller.logSlip(
        kind: SlipKind.cigarette,
        amount: SlipAmount.one,
        at: DateTime(2026, 6, 17, 21, 0),
      );
      expect(second, equals(TreeWeather.buildingWind));
      expect(controller.snapshot.mode, equals(RecoveryMode.relapseWatch));
    });

    test('assigns longWinter when already relapsed', () {
      final controller = HomeController(
        snapshot: TreeSnapshot.demo(
          daysClean: 30,
          daysSinceQuit: 60,
          mode: RecoveryMode.relapsed,
        ),
      );
      final weather = controller.logSlip(
        kind: SlipKind.cigarette,
        amount: SlipAmount.one,
      );
      expect(weather, equals(TreeWeather.longWinter));
    });
  });

  group('supportCopyFor', () {
    test('never uses shaming words and formats singular/plural days', () {
      final weathers = [
        TreeWeather.passingShower,
        TreeWeather.downpour,
        TreeWeather.earlyStorm,
        TreeWeather.buildingWind,
        TreeWeather.longWinter,
      ];

      for (final w in weathers) {
        final copy = supportCopyFor(
          weather: w,
          daysClean: 60,
          daysSinceQuit: 61,
        );
        final allText = [
          copy.weatherLabel,
          copy.headline,
          ...copy.body,
          copy.planTitle,
          ...copy.planSteps,
          if (copy.closingNote != null) copy.closingNote!,
        ].join(' ').toLowerCase();

        expect(allText, isNot(contains('failed')), reason: '$w');
        expect(allText, isNot(contains('start over')), reason: '$w');
        expect(allText, isNot(contains('reset')), reason: '$w');
        expect(copy.planSteps, isNotEmpty, reason: '$w');
      }

      final singular = supportCopyFor(
        weather: TreeWeather.passingShower,
        daysClean: 1,
        daysSinceQuit: 15,
      );
      expect(singular.headline, contains('1 smoke-free day'));

      final winter = supportCopyFor(
        weather: TreeWeather.longWinter,
        daysClean: 60,
        daysSinceQuit: 75,
      );
      final winterAll = [
        winter.headline,
        ...winter.body,
        ...winter.planSteps,
        winter.closingNote!,
      ].join(' ');
      expect(winterAll, isNot(contains('60')));
      expect(winterAll, isNot(contains('75')));
    });
  });

  group('formatGapDayLabel', () {
    test('formats dates as Weekday D Mon', () {
      expect(
        formatGapDayLabel(DateTime(2026, 12, 19)),
        equals('Saturday 19 Dec'),
      );
      expect(
        formatGapDayLabel(DateTime(2026, 12, 22)),
        equals('Tuesday 22 Dec'),
      );
    });
  });
}
